--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)

type Mark = {
	Dark: Beam,
	Hot: Beam,
	From: Attachment,
	To: Attachment,
	Walls: { Beam },
	Ends: { Attachment },
	Born: number,
	Life: number,
	Hold: number,
	Heat: number,
	Rise: number,
	Settle: number,
	Level: number,
	Glow: number,
	Spray: number,
	Wet: boolean?,
}
export type Pool = {
	Root: BasePart,
	Scars: { Mark },
	Craters: { Mark },
	Next: number,
	NextCrater: number,
	Live: number,
	Tick: number,
}

local Marks = {}
local steps = 12
local levels: { NumberSequence } = {}
local curtains: { NumberSequence } = {}
for level = 0, steps do
	local clear = 1 - level / steps
	levels[level + 1] = NumberSequence.new(clear)
	curtains[level + 1] = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, clear),
		NumberSequenceKeypoint.new(0.8, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
end
local scorch = Color3.fromRGB(30, 25, 22)
local ember = Color3.fromRGB(255, 118, 38)
local foam = Color3.fromRGB(232, 244, 250)
local dust = ColorSequence.new(Color3.fromRGB(196, 186, 170))
local foamy = ColorSequence.new(foam)
local hotSeconds = 1.6
local tick = 0.08

local function beam(parent: BasePart, from: Attachment, to: Attachment, texture: string, length: number): Beam
	local made = Instance.new("Beam")
	made.Attachment0, made.Attachment1 = from, to
	made.FaceCamera = false
	made.Segments = 1
	made.Texture = texture
	made.TextureMode = Enum.TextureMode.Wrap
	made.TextureLength = length
	made.TextureSpeed = 0
	made.Transparency = levels[1]
	made.Enabled = false
	made.Parent = parent
	return made
end

local function wall(root: BasePart, ends: { Attachment }): Beam
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = root, root
	table.insert(ends, from)
	table.insert(ends, to)
	local made = beam(root, from, to, Images.Flight.Vapor, 34)
	made.TextureSpeed = 0.35
	made.LightInfluence = 0.7
	return made
end

local function mark(root: BasePart, texture: string, length: number, walls: boolean): Mark
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = root, root
	local ends: { Attachment } = {}
	local sides: { Beam } = {}
	if walls then
		sides[1], sides[2] = wall(root, ends), wall(root, ends)
	end
	local dark = beam(root, from, to, texture, length)
	dark.Color = ColorSequence.new(scorch)
	dark.LightInfluence = 1
	local hot = beam(root, from, to, texture, length)
	hot.Color = ColorSequence.new(ember)
	hot.LightEmission = 1
	hot.LightInfluence = 0
	hot.Brightness = 3
	return {
		Dark = dark,
		Hot = hot,
		From = from,
		To = to,
		Walls = sides,
		Ends = ends,
		Born = 0,
		Life = 0,
		Hold = 0,
		Heat = 0,
		Rise = 0,
		Settle = 1,
		Level = 0,
		Glow = 0,
		Spray = 0,
	}
end

function Marks.New(root: BasePart, scars: number, craters: number): Pool
	local pool: Pool = { Root = root, Scars = {}, Craters = {}, Next = 1, NextCrater = 1, Live = 0, Tick = 0 }
	for index = 1, scars do
		pool.Scars[index] = mark(root, Images.Flight.Scar, 48, true)
	end
	for index = 1, craters do
		local crater = mark(root, Images.Flight.Crater, 1, false)
		crater.Dark.TextureMode = Enum.TextureMode.Stretch
		crater.Hot.TextureMode = Enum.TextureMode.Stretch
		pool.Craters[index] = crater
	end
	return pool
end

local function wake(item: Mark, wet: boolean)
	if item.Wet == wet then
		return
	end
	item.Wet = wet
	item.Dark.Texture = if wet then Images.Flight.Vapor else Images.Flight.Scar
	item.Dark.Color = ColorSequence.new(if wet then foam else scorch)
	item.Dark.LightInfluence = if wet then 0.6 else 1
	for _, side in item.Walls do
		side.Color = if wet then foamy else dust
	end
end

local function start(pool: Pool, item: Mark, clock: number, life: number, hold: number, heat: number)
	if item.Level == 0 and item.Glow == 0 and item.Spray == 0 then
		pool.Live += 1
	end
	item.Born, item.Life, item.Hold, item.Heat = clock, life, hold, heat
	item.Level, item.Glow, item.Spray = -1, -1, -1
end

local function raise(
	item: Mark,
	from: Vector3,
	to: Vector3,
	axis: Vector3,
	across: Vector3,
	width: number,
	rise: number
)
	item.Rise = rise
	if rise <= 0 then
		for _, side in item.Walls do
			side.Enabled = false
		end
		return
	end
	for index, side in item.Walls do
		local out = if index == 1 then across else -across
		local lean = (Vector3.yAxis + out * 0.35).Unit
		local lift = out * (width * 0.5 + 1) + lean * rise * 0.5
		local back = from - (to - from) * 0.3
		item.Ends[index * 2 - 1].WorldCFrame = CFrame.fromMatrix(back + lift, axis, lean)
		item.Ends[index * 2].WorldCFrame = CFrame.fromMatrix(to + lift, axis, lean)
		side.Width0, side.Width1 = rise, rise
	end
end

function Marks.Scar(
	pool: Pool,
	from: Vector3,
	to: Vector3,
	width: number,
	heat: number,
	wet: boolean,
	rise: number,
	clock: number
)
	local item = pool.Scars[pool.Next]
	pool.Next = pool.Next % #pool.Scars + 1
	local along = to - from
	local side = along:Cross(Vector3.yAxis)
	if side.Magnitude < 0.01 then
		return
	end
	local axis, across = along.Unit, side.Unit
	item.From.WorldCFrame = CFrame.fromMatrix(from, axis, across)
	item.To.WorldCFrame = CFrame.fromMatrix(to, axis, across)
	item.Dark.Width0, item.Dark.Width1 = width, width
	item.Hot.Width0, item.Hot.Width1 = width * 0.7, width * 0.7
	wake(item, wet)
	raise(item, from, to, axis, across, width, rise)
	item.Settle = if wet then 1.8 else 2.6
	start(pool, item, clock, if wet then 2.6 else 7, if wet then 0.4 else 3.5, if wet then 0 else heat)
end

function Marks.Crater(pool: Pool, at: Vector3, radius: number, heat: number, clock: number)
	local item = pool.Craters[pool.NextCrater]
	pool.NextCrater = pool.NextCrater % #pool.Craters + 1
	local turn = math.random() * math.pi * 2
	local axis = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local across = axis:Cross(Vector3.yAxis)
	local lift = at + Vector3.yAxis * 0.25
	item.From.WorldCFrame = CFrame.fromMatrix(lift - axis * radius, axis, across)
	item.To.WorldCFrame = CFrame.fromMatrix(lift + axis * radius, axis, across)
	item.Dark.Width0, item.Dark.Width1 = radius * 2, radius * 2
	item.Hot.Width0, item.Hot.Width1 = radius * 1.6, radius * 1.6
	item.Rise = 0
	start(pool, item, clock, 11, 5, heat)
end

local function fade(pool: Pool, item: Mark, clock: number)
	if item.Level == 0 and item.Glow == 0 and item.Spray == 0 then
		return
	end
	local age = clock - item.Born
	local strength = if age < item.Hold
		then 0.85
		else 0.85 * math.clamp(1 - (age - item.Hold) / (item.Life - item.Hold), 0, 1)
	local level = math.round(strength * steps)
	if level ~= item.Level then
		item.Level = level
		item.Dark.Transparency = levels[level + 1]
		item.Dark.Enabled = level > 0
	end
	local glow = math.round(item.Heat * math.clamp(1 - age / hotSeconds, 0, 1) * steps)
	if glow ~= item.Glow then
		item.Glow = glow
		item.Hot.Transparency = levels[glow + 1]
		item.Hot.Enabled = glow > 0
	end
	local spray = if item.Rise > 0
		then math.round(0.65 * math.clamp(1 - age / item.Settle, 0, 1) ^ 0.6 * steps)
		else 0
	if spray ~= item.Spray then
		for _, side in item.Walls do
			side.Transparency = curtains[spray + 1]
			side.Enabled = spray > 0
		end
		item.Spray = spray
	end
	if level == 0 and glow == 0 and spray == 0 then
		pool.Live -= 1
	end
end

function Marks.Step(pool: Pool, clock: number)
	if pool.Live <= 0 or clock - pool.Tick < tick then
		return
	end
	pool.Tick = clock
	for _, item in pool.Scars do
		fade(pool, item, clock)
	end
	for _, item in pool.Craters do
		fade(pool, item, clock)
	end
end

return table.freeze(Marks)
