--!strict

local Cues = require(script.Parent.Cues)
local Emitters = require(script.Parent.Emitters)
local GoreRules = require(script.Parent.GoreRules)
local Pieces = require(script.Parent.Pieces)
local Shots = require(script.Parent.Shots)
local Splats = require(script.Parent.Splats)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Area = Types.Area

local Blasts = {}
local up = CFrame.Angles(math.pi / 2, 0, 0)
local fireSeconds = 6
local confetti = {
	Color3.fromRGB(150, 90, 230),
	Color3.fromRGB(250, 210, 90),
	Color3.fromRGB(120, 230, 170),
	Color3.fromRGB(240, 120, 200),
}
local mint = Color3.fromRGB(150, 240, 180)

function Blasts.New(): Types.Areas
	return { List = {}, Anchors = {} }
end

local function rising(position: Vector3): CFrame
	return CFrame.new(position) * up
end

local function ground(context: Context, position: Vector3, depth: number): RaycastResult?
	local result = workspace:Raycast(position + Vector3.yAxis, Vector3.new(0, -depth, 0), context.Params)
	return if result and result.Instance.Anchored then result else nil
end

local function ring(context: Context, position: Vector3, scale: number)
	for index = 0, 7 do
		local angle = index * math.pi / 4
		local out = Vector3.new(math.cos(angle), 0.08, math.sin(angle))
		Emitters.Burst(context, "BlastDust", CFrame.lookAt(position, position + out), 1, scale)
	end
	Emitters.Burst(context, "BlastRing", rising(position + Vector3.yAxis * 0.2), 1, scale)
end

local function jolt(context: Context, position: Vector3, radius: number, flash: number)
	local distance = (position - context.Eye).Magnitude
	local trauma, fov = GoreRules.Jolt(distance, radius)
	if trauma > 0 then
		context.Jolt(trauma, fov)
		context.Flash(flash * trauma)
	end
end

local function area(context: Context, position: Vector3, seconds: number): Area?
	local areas = context.Areas
	if #areas.List >= (if context.Settings.Low then 3 else 6) then
		return nil
	end
	local anchor = table.remove(areas.Anchors)
	if not anchor then
		local made = Instance.new("Attachment")
		made.Name = "FxArea"
		made.Parent = workspace.Terrain
		anchor = made
	end
	local held = anchor :: Attachment
	held.WorldCFrame = rising(position)
	local entry: Area = { Slots = {}, Stop = function() end, Until = context.Now + seconds, Anchor = held }
	table.insert(areas.List, entry)
	return entry
end

function Blasts.Blast(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local radius = math.max(amount, 4)
	local scale = radius / 18
	local center = CFrame.new(position)
	Emitters.Burst(context, "BlastFlash", center, 1, scale)
	Emitters.Burst(context, "Fireball", center, 3, scale)
	Emitters.Burst(context, "Drifters", rising(position), 3, scale)
	Emitters.Burst(context, "BlastSparks", center, 16, scale)
	Emitters.Burst(context, "BlastSmoke", rising(position), 5, scale)
	Emitters.Burst(context, "BlastChunks", rising(position), 8, scale)
	local floor = ground(context, position, radius * 0.8 + 2)
	if floor then
		ring(context, floor.Position, scale)
		Splats.Scar(context, floor, math.max(radius * 0.22, 1.2), false)
	end
	Pieces.Burst(context, "Metal", position, Vector3.yAxis, 5, 34 * scale, 1)
	Shots.Flash(context, position, radius * 2.5, 4)
	jolt(context, position, radius, 0.35)
	context.Audio:Play(if radius >= 25 then Cues.ExplosionLarge else Cues.Explosion, position)
	context.Audio:Play(Cues.Debris, position, 0.7)
end

function Blasts.Cannon(context: Context, position: Vector3, direction: Vector3, _amount: number)
	local mouth = CFrame.lookAlong(position, direction)
	Emitters.Burst(context, "BlastFlash", mouth, 1, 0.6)
	Emitters.Burst(context, "Fireball", mouth, 2, 0.4)
	Emitters.Burst(context, "GunSmoke", mouth, 6, 1.5)
	Emitters.Burst(context, "BlastSmoke", rising(position + direction * 2), 3, 0.45)
	Shots.Flash(context, position, 19, 3)
end

function Blasts.Fire(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local frame = rising(position)
	if amount < 6 then
		Emitters.Burst(context, "Flames", frame, 3, 0.8)
		Emitters.Burst(context, "Embers", frame, 3)
		context.Audio:Play(Cues.Ignite, position, 0.8)
		return
	end
	local scale = math.clamp(amount / 10, 0.8, 2.5)
	Emitters.Burst(context, "Fireball", CFrame.new(position), 2, scale * 0.6)
	Emitters.Burst(context, "Embers", frame, 10, scale)
	local floor = ground(context, position, amount + 2)
	local spot = if floor then floor.Position else position
	if floor then
		Splats.Scar(context, floor, scale, false)
	end
	local entry = area(context, spot, fireSeconds)
	if entry then
		table.insert(entry.Slots, Emitters.Hold(context, "Flames", entry.Anchor, nil, 14 * scale))
		table.insert(entry.Slots, Emitters.Hold(context, "Embers", entry.Anchor, nil, 4 * scale))
		table.insert(entry.Slots, Emitters.Hold(context, "Smoke", entry.Anchor, nil, 2 * scale))
		entry.Stop = context.Audio:Loop(Cues.FireLoop, spot)
	end
	context.Audio:Play(Cues.Ignite, position)
end

function Blasts.Shatter(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local center = CFrame.new(position)
	if amount < 8 then
		Emitters.Burst(context, "FrostMist", center, 2, 0.7)
		Emitters.Burst(context, "Glints", center, 2)
		context.Audio:Play(Cues.Freeze, position, 0.6)
		return
	end
	local scale = math.clamp(amount / 10, 1, 2)
	Emitters.Burst(context, "IceBurst", center, 14, scale)
	Emitters.Burst(context, "Glints", center, 6, scale)
	Emitters.Burst(context, "FrostMist", center, 4, scale)
	Pieces.Burst(context, "Ice", position, Vector3.yAxis, 6, 20, 1)
	context.Audio:Play(Cues.Shatter, position)
end

function Blasts.Frost(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local scale = math.clamp(amount / 4, 0.5, 3)
	local center = CFrame.new(position)
	Emitters.Burst(context, "FrostMist", center, 3, scale)
	Emitters.Burst(context, "Glints", center, 3, scale)
	context.Audio:Play(Cues.Freeze, position, 0.5)
end

function Blasts.Zap(context: Context, position: Vector3, direction: Vector3, amount: number)
	local frame =
		CFrame.lookAt(position, position + (if direction.Magnitude > 0.05 then direction else Vector3.yAxis))
	Emitters.Burst(context, "Arc", frame, 2, 1 + amount / 10)
	Emitters.Burst(context, "ArcSparks", frame, 8)
	if amount >= 8 then
		Shots.Flash(context, position, 12, 2.5)
	end
	context.Audio:Play(Cues.Zap, position)
end

function Blasts.Bolt(context: Context, position: Vector3, direction: Vector3, amount: number)
	local from = position
		+ (if direction.Magnitude > 0.05 then direction.Unit else Vector3.yAxis) * amount * 4
	Shots.Bolt(context, from, position)
	jolt(context, position, 6, 0.25)
end

function Blasts.Smoke(context: Context, position: Vector3, _direction: Vector3, amount: number)
	Emitters.Burst(context, "Smoke", rising(position), 4, math.clamp(amount / 4, 0.5, 4))
end

function Blasts.Heal(context: Context, position: Vector3, _direction: Vector3, _amount: number)
	Emitters.Burst(context, "Heal", rising(position), 8)
	Emitters.Burst(context, "HealRing", rising(position), 1)
	context.Audio:Play(Cues.Heal, position)
end

function Blasts.Revive(context: Context, position: Vector3, _direction: Vector3, _amount: number)
	Emitters.Burst(context, "Revive", rising(position), 14)
	Emitters.Burst(context, "HealRing", rising(position), 1, 1.6)
	Emitters.Burst(context, "BlastFlash", CFrame.new(position), 1, 0.25, mint)
	context.Audio:Play(Cues.Revive, position)
end

function Blasts.Pop(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local scale = math.clamp(amount, 1, 3)
	Emitters.Burst(context, "Pop", CFrame.new(position), 8, scale)
	Emitters.Burst(context, "Glints", CFrame.new(position), 3, scale)
	context.Audio:Play(Cues.Pop, position)
end

function Blasts.Splash(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local scale = math.clamp(amount / 4, 0.5, 3)
	Emitters.Burst(context, "Spray", rising(position), 6, scale)
	Emitters.Burst(context, "Droplets", rising(position), 12, scale)
	Emitters.Burst(context, "HitRing", rising(position + Vector3.yAxis * 0.1), 1, scale * 2)
	context.Audio:Play(Cues.Splash, position)
end

function Blasts.Steam(context: Context, position: Vector3, _direction: Vector3, amount: number)
	Emitters.Burst(context, "Steam", rising(position), 6, math.clamp(amount / 4, 0.5, 3))
	context.Audio:Play(Cues.Steam, position)
end

function Blasts.Gas(context: Context, position: Vector3, _direction: Vector3, amount: number)
	Emitters.Burst(context, "Gas", CFrame.new(position), 5, math.clamp(amount / 8, 0.5, 4))
	context.Audio:Play(Cues.Gas, position)
end

function Blasts.Acid(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local scale = math.clamp(amount / 4, 0.5, 3)
	Emitters.Burst(context, "Fizz", rising(position), 8, scale)
	Emitters.Burst(context, "Fumes", rising(position), 3, scale)
	context.Audio:Play(Cues.Acid, position)
end

function Blasts.Lava(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local scale = math.clamp(amount / 4, 0.5, 3)
	Emitters.Burst(context, "Lava", rising(position), 8, scale)
	Emitters.Burst(context, "Embers", rising(position), 6, scale)
	Emitters.Burst(context, "Smoke", rising(position), 2, scale)
	context.Audio:Play(Cues.Lava, position)
end

function Blasts.Ash(context: Context, position: Vector3, _direction: Vector3, amount: number)
	Emitters.Burst(context, "Ash", rising(position), 16, math.clamp(amount / 8, 0.5, 4))
end

function Blasts.Nuke(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local radius = math.max(amount * 4, 40)
	local scale = radius / 18
	Emitters.Burst(context, "BlastFlash", CFrame.new(position), 1, math.min(scale, 4))
	Emitters.Burst(context, "NukeColumn", rising(position), 6, math.min(scale / 4, 4))
	Emitters.Burst(context, "NukeCap", rising(position), 8, math.min(scale / 4, 4))
	Emitters.Burst(context, "NukeRing", rising(position + Vector3.yAxis), 1, math.min(scale / 4, 4))
	ring(context, position, math.min(scale, 4))
	Shots.Flash(context, position, 60, 6)
	jolt(context, position, radius, 1)
	context.Audio:Play(Cues.Nuke, position)
end

function Blasts.Swirl(context: Context, position: Vector3, _direction: Vector3, amount: number)
	Emitters.Burst(context, "Swirl", rising(position), 10, math.clamp(amount / 8, 0.5, 4))
	context.Audio:Play(Cues.Wind, position)
end

function Blasts.Honey(context: Context, position: Vector3, _direction: Vector3, amount: number)
	Emitters.Burst(context, "Honey", CFrame.new(position), 5, math.clamp(amount / 4, 0.5, 3))
	context.Audio:Play(Cues.Honey, position)
end

function Blasts.Confetti(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local scale = math.clamp(amount, 1, 3)
	for _, color in confetti do
		Emitters.Burst(context, "Confetti", rising(position), 8, scale, color)
	end
	context.Audio:Play(Cues.Confetti, position)
end

function Blasts.Step(context: Context)
	local areas = context.Areas
	local list = areas.List
	for index = #list, 1, -1 do
		local entry = list[index]
		if context.Now < entry.Until then
			continue
		end
		for _, slot in entry.Slots do
			Emitters.Free(context, slot)
		end
		entry.Stop()
		list[index] = list[#list]
		list[#list] = nil
		table.insert(areas.Anchors, entry.Anchor)
	end
end

function Blasts.Clear(context: Context)
	local areas = context.Areas
	for _, entry in areas.List do
		for _, slot in entry.Slots do
			Emitters.Free(context, slot)
		end
		entry.Stop()
		entry.Anchor:Destroy()
	end
	for _, anchor in areas.Anchors do
		anchor:Destroy()
	end
	table.clear(areas.List)
	table.clear(areas.Anchors)
end

return table.freeze(Blasts)
