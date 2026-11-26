--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local GoreRules = require(script.Parent.GoreRules)
local Recipes = require(script.Parent.Recipes)
local Types = require(script.Parent.Types)

type Bank = Types.Bank
type Recipe = Types.Recipe
type Slot = Types.Slot
type Context = Types.Context

local Emitters = {}
local white = Color3.new(1, 1, 1)
local window = 80
local tick = 0.1
local budget = 450
local streamLimit = 4
local defaultFar = 420
local sheets: { [string]: { [string]: string } } = {
	Effects = Images.Effects :: any,
	Goo = Images.Goo :: any,
}

local function curve(points: { number }, scale: number, vary: number): NumberSequence
	local keys: { NumberSequenceKeypoint } = {}
	for at = 1, #points, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(points[at], points[at + 1] * scale, vary * scale))
	end
	return NumberSequence.new(keys)
end

local function key(color: Color3): number
	return math.round(color.R * 31) * 1024 + math.round(color.G * 31) * 32 + math.round(color.B * 31)
end

local function sequence(bank: Bank, color: Color3): ColorSequence
	local index = key(color)
	local cached = bank.Colors[index]
	if not cached then
		cached = ColorSequence.new(color)
		bank.Colors[index] = cached
	end
	return cached
end

local function default(bank: Bank, recipe: Recipe): ColorSequence
	if recipe.Tint == "Goo" then
		return bank.Goo
	elseif recipe.Tint == "Fluid" then
		return bank.Fluid
	end
	return sequence(bank, recipe.Color or white)
end

local function forge(bank: Bank, name: string, recipe: Recipe, scale: number, parent: Instance): Slot
	local nozzle = Instance.new("Attachment")
	nozzle.Name = "Fx"
	nozzle.Parent = parent
	local emitter = Instance.new("ParticleEmitter")
	local play = recipe.Play or 0
	local spin, roll = recipe.Spin or 0, recipe.Roll or 0
	emitter.Enabled = false
	emitter.Texture = sheets[recipe.Sheet][recipe.Image]
	if recipe.Grid > 1 then
		emitter.FlipbookLayout = if recipe.Grid == 2
			then Enum.ParticleFlipbookLayout.Grid2x2
			else Enum.ParticleFlipbookLayout.Grid4x4
		emitter.FlipbookMode = if play < 0
			then Enum.ParticleFlipbookMode.OneShot
			else Enum.ParticleFlipbookMode.Loop
		emitter.FlipbookFramerate = NumberRange.new(math.max(play, 0))
		emitter.FlipbookStartRandom = play >= 0
	end
	emitter.Lifetime = NumberRange.new(recipe.Life[1], recipe.Life[2])
	emitter.Speed = NumberRange.new(recipe.Speed[1] * scale, recipe.Speed[2] * scale)
	emitter.SpreadAngle = Vector2.new(recipe.Spread, recipe.Spread)
	emitter.Drag = recipe.Drag or 0
	emitter.Acceleration = recipe.Force or Vector3.zero
	emitter.Size = curve(recipe.Size, scale, recipe.Vary or 0)
	emitter.Transparency = curve(recipe.Fade, 1, 0)
	emitter.RotSpeed = NumberRange.new(-spin, spin)
	emitter.Rotation = NumberRange.new(-roll, roll)
	emitter.LightEmission = recipe.Glow or 0
	emitter.LightInfluence = if recipe.Glow then 0 else recipe.Lit or 0.4
	emitter.Brightness = recipe.Bright or 1
	emitter.Color = default(bank, recipe)
	emitter.Orientation = recipe.Facing or Enum.ParticleOrientation.FacingCamera
	emitter.ZOffset = recipe.Near or 0
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Rate = recipe.Rate or 0
	emitter.Parent = nozzle
	if recipe.Tint then
		bank.Tinted[emitter] = recipe.Tint
	end
	return { Emitter = emitter, Nozzle = nozzle, Recipe = recipe, Name = name, Custom = false, Held = 0 }
end

function Emitters.New(goo: Color3, fluid: Color3): Bank
	local expiry = table.create(window, 0)
	local bank: Bank = {
		Sets = {},
		Streams = {},
		Tinted = setmetatable({}, { __mode = "k" }) :: any,
		Expiry = expiry,
		Cursor = 1,
		Clock = 0,
		Live = 0,
		Held = 0,
		Budget = budget,
		Low = false,
		Goo = ColorSequence.new(goo),
		Fluid = ColorSequence.new(fluid),
		Colors = {},
	}
	return bank
end

function Emitters.Preload()
	task.spawn(function()
		local list: { string } = {}
		for _, sheet in sheets do
			for _, id in sheet do
				table.insert(list, id)
			end
		end
		ContentProvider:PreloadAsync(list)
	end)
end

function Emitters.SetLow(bank: Bank, low: boolean)
	bank.Low = low
	bank.Budget = if low then budget / 2 else budget
end

function Emitters.SetColors(bank: Bank, goo: Color3, fluid: Color3)
	bank.Goo = ColorSequence.new(goo)
	bank.Fluid = ColorSequence.new(fluid)
	for emitter, tint in bank.Tinted do
		emitter.Color = if tint == "Goo" then bank.Goo else bank.Fluid
	end
end

local function take(bank: Bank, name: string, recipe: Recipe, bucket: number): Slot
	local byScale = bank.Sets[name]
	if not byScale then
		byScale = {}
		bank.Sets[name] = byScale
	end
	local set = byScale[bucket]
	if not set then
		local scale = bucket / 4
		set = {
			Slots = {
				forge(bank, name, recipe, scale, workspace.Terrain),
				forge(bank, name, recipe, scale, workspace.Terrain),
			},
			Next = 1,
		}
		byScale[bucket] = set
	end
	local slot = set.Slots[set.Next]
	set.Next = set.Next % #set.Slots + 1
	return slot
end

local function paint(bank: Bank, slot: Slot, color: Color3?)
	if color then
		slot.Emitter.Color = sequence(bank, color)
		slot.Custom = true
	elseif slot.Custom then
		slot.Emitter.Color = default(bank, slot.Recipe)
		slot.Custom = false
	end
end

function Emitters.Burst(
	context: Context,
	name: string,
	frame: CFrame,
	count: number,
	scale: number?,
	color: Color3?
): number
	local bank = context.Bank
	local recipe = Recipes[name]
	if (frame.Position - context.Eye).Magnitude > (recipe.Far or defaultFar) then
		return 0
	end
	local wanted = count
	if not recipe.Exact then
		wanted = math.min(if bank.Low then count * 0.5 else count, bank.Budget - bank.Live - bank.Held)
	end
	wanted = math.round(wanted)
	if wanted < 1 then
		return 0
	end
	local slot = take(bank, name, recipe, GoreRules.Quantise(scale or 1))
	paint(bank, slot, color)
	slot.Nozzle.WorldCFrame = frame
	slot.Emitter:Emit(wanted)
	local ahead = math.min(math.ceil(recipe.Life[2] / tick), window - 1)
	local index = (bank.Cursor + ahead - 1) % window + 1
	bank.Expiry[index] += wanted
	bank.Live += wanted
	return wanted
end

function Emitters.Hold(context: Context, name: string, host: Instance, offset: CFrame?, rate: number?): Slot
	local bank = context.Bank
	local recipe = Recipes[name]
	local idle = bank.Streams[name]
	local slot = idle and table.remove(idle)
	if not slot then
		slot = forge(bank, name, recipe, 1, workspace.Terrain)
	end
	local held = slot :: Slot
	local emitter, nozzle = held.Emitter, held.Nozzle
	if host:IsA("Attachment") then
		emitter.Parent = host
	else
		nozzle.Parent = host
		nozzle.CFrame = offset or CFrame.identity
	end
	local wanted = (rate or recipe.Rate or 1) * (if bank.Low then 0.5 else 1)
	emitter.Rate = wanted
	emitter.Enabled = true
	held.Held = wanted * recipe.Life[2]
	bank.Held += held.Held
	return held
end

function Emitters.Free(context: Context, slot: Slot)
	local bank = context.Bank
	bank.Held -= slot.Held
	slot.Held = 0
	local emitter, nozzle = slot.Emitter, slot.Nozzle
	local list = bank.Streams[slot.Name]
	if not list then
		list = {}
		bank.Streams[slot.Name] = list
	end
	if nozzle.Parent == nil or emitter.Parent == nil or #list >= streamLimit then
		bank.Tinted[emitter] = nil
		if nozzle.Parent ~= nil then
			nozzle:Destroy()
		end
		if emitter.Parent ~= nil then
			emitter:Destroy()
		end
		return
	end
	emitter.Enabled = false
	if emitter.Parent ~= nozzle then
		emitter.Parent = nozzle
	end
	if nozzle.Parent ~= workspace.Terrain then
		nozzle.Parent = workspace.Terrain
	end
	table.insert(list, slot)
end

function Emitters.Step(bank: Bank, dt: number)
	bank.Clock += dt
	while bank.Clock >= tick do
		bank.Clock -= tick
		bank.Cursor = bank.Cursor % window + 1
		bank.Live -= bank.Expiry[bank.Cursor]
		bank.Expiry[bank.Cursor] = 0
	end
end

function Emitters.Reset(bank: Bank)
	for _, byScale in bank.Sets do
		for _, set in byScale do
			for _, slot in set.Slots do
				slot.Emitter:Clear()
			end
		end
	end
	for _, list in bank.Streams do
		for _, slot in list do
			slot.Emitter:Clear()
		end
	end
	for i = 1, #bank.Expiry do
		bank.Expiry[i] = 0
	end
	bank.Live = 0
end

return table.freeze(Emitters)
