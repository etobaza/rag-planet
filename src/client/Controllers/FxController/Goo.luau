--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Cues = require(script.Parent.Cues)
local Emitters = require(script.Parent.Emitters)
local GoreRules = require(script.Parent.GoreRules)
local Marks = require(script.Parent.Marks)
local Pieces = require(script.Parent.Pieces)
local Pools = require(script.Parent.Pools)
local Splats = require(script.Parent.Splats)
local Stuck = require(script.Parent.Stuck)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Goo = {}
local random = Random.new()
local burstReach = 8

function Goo.Token(context: Context): boolean
	if context.Tokens < 1 then
		return false
	end
	context.Tokens -= 1
	return true
end

local function aim(position: Vector3, direction: Vector3): CFrame
	local facing = if direction.Magnitude > 0.05 then direction.Unit else Vector3.yAxis
	return CFrame.lookAt(position, position + facing)
end

function Goo.Bleed(context: Context, position: Vector3, bleed: number)
	Emitters.Burst(context, "GooDrip", CFrame.lookAt(position, position - Vector3.yAxis), 2)
	Pools.Bleed(context, position, bleed)
end

function Goo.Hit(context: Context, position: Vector3, direction: Vector3, amount: number)
	if direction.Y < -0.9 then
		Goo.Bleed(context, position, amount / 2)
		return
	end
	if not Goo.Token(context) then
		return
	end
	local power = amount * 5
	local scale = GoreRules.SprayScale(power)
	local facing = if direction.Magnitude > 0.05 then direction.Unit else Vector3.yAxis
	local frame = aim(position, facing)
	Emitters.Burst(context, "GooSpray", frame, 1, scale)
	Emitters.Burst(context, "GooDrops", frame, 4, scale)
	Emitters.Burst(context, "GooMist", frame, 1, scale)
	Emitters.Burst(context, "GooDrops", aim(position, -facing), 3, scale * 0.8)
	if random:NextNumber() < 0.7 then
		Splats.Behind(context, position - facing * 0.4, -facing, 0.45 + 0.05 * math.min(amount, 6))
	end
	if random:NextNumber() < 0.5 then
		Splats.Below(context, position, 0.3 * scale, 1.5)
	end
	context.Audio:Play(Cues.Flesh, position)
	context.Audio:Play(if amount > 6 then Cues.BigSplat else Cues.Splat, position, 0.8)
end

function Goo.Gush(context: Context, position: Vector3, direction: Vector3, amount: number)
	local scale = if amount >= 6 then 1.6 else 1.1
	local frame = aim(position, direction)
	Emitters.Burst(context, "GooGush", frame, 2, scale)
	Emitters.Burst(context, "GooDrops", frame, 8, scale)
	Emitters.Burst(context, "GooMist", frame, 2, scale)
	Splats.Below(context, position, 0.6, 1.2)
	Splats.Below(context, position, 0.45, 2.5)
	context.Audio:Play(Cues.Sever, position)
	context.Audio:Play(Cues.Gush, position, 0.7)
end

function Goo.Gibs(context: Context, position: Vector3, direction: Vector3, amount: number)
	local frame = aim(position, Vector3.yAxis)
	if not context.Settings.Gore then
		Emitters.Burst(context, "Pop", frame, 8, 1.4)
		context.Audio:Play(Cues.Pop, position)
		return
	end
	local scale = math.clamp(amount / 12, 1, 2)
	Emitters.Burst(context, "GooGush", frame, 3, 1.6 * scale)
	Emitters.Burst(context, "GooDrops", frame, 20, 1.3 * scale)
	Emitters.Burst(context, "GooChunks", frame, 10, scale)
	Emitters.Burst(context, "GooMist", frame, 3, 1.6 * scale)
	local up = (Vector3.yAxis + direction * 0.3).Unit
	Pieces.Burst(context, "Gib", position, up, 6, 26, 0.9)
	Pieces.Burst(context, "Bone", position, up, 3, 22, 1)
	for _ = 1, 4 do
		Splats.Below(context, position, random:NextNumber(0.6, 1), 4)
	end
	local result = workspace:Raycast(position, Vector3.new(0, -10, 0), context.Params)
	if result then
		Pools.Drop(context, result, 1)
	end
	local distance = (position - context.Eye).Magnitude
	if distance < 40 then
		context.Jolt(0.3 * (1 - distance / 40), 1.2)
	end
	context.Audio:Play(Cues.Burst, position)
	context.Audio:Play(Cues.CrackLarge, position, 0.8)
end

local function burstHead(context: Context, position: Vector3): BasePart?
	local best: BasePart? = nil
	local gap = burstReach
	for _, body in context.Status.Bodies do
		local head = body.Head
		if head and head:GetAttribute("Burst") then
			local distance = (head.Position - position).Magnitude
			if distance < gap then
				best, gap = head, distance
			end
		end
	end
	return best
end

function Goo.Shards(context: Context, position: Vector3, direction: Vector3, amount: number)
	local best = burstHead(context, position)
	local frame = if best then best.CFrame else CFrame.new(position)
	local size = if best then best.Size else Vector3.new(1.2, 1.2, 1.2)
	local color = if best then best.Color else Sandbox.SkinColor
	if best then
		Marks.Drop(context, best)
		Stuck.Drop(context, best)
	end
	local push = if direction.Magnitude > 0.05
		then direction.Unit * math.clamp(amount, 2, 30)
		else Vector3.zero
	if context.Settings.Gore then
		Pieces.Shatter(context, frame, size, color, push)
		Pieces.Burst(context, "Bone", position, Vector3.yAxis, 4, 20, 1)
	end
	context.Audio:Play(Cues.CrackLarge, position)
end

function Goo.Splat(context: Context, position: Vector3, direction: Vector3, amount: number)
	local radius = math.clamp(amount / 10, 0.2, 3)
	local reach = if direction.Magnitude > 0.05 then direction.Unit * 6 else Vector3.new(0, -6, 0)
	local result = workspace:Raycast(position, reach, context.Params)
	if result and Splats.Hit(context, result, radius, direction) then
		context.Audio:Play(if radius > 1 then Cues.BigSplat else Cues.Splat, result.Position, 0.7)
	end
end

function Goo.Wipe(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local radius = math.clamp(amount / 10, 0.5, 12)
	local wiped = Pools.Wipe(context, position, radius) + Splats.Wipe(context, position, radius)
	if wiped > 0 then
		Emitters.Burst(context, "GooDrops", CFrame.lookAt(position, position + Vector3.yAxis), 3, 0.8)
		context.Audio:Play(Cues.Mop, position)
	end
end

return table.freeze(Goo)
