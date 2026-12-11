--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Gear = require(script.Parent.Gear)
local Motor = require(script.Parent.Motor)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Block = {
	Owner: Player,
	At: Vector3,
	Along: Vector3,
	Across: Vector3,
	Inner: number,
	Outer: number,
	Until: number,
	Props: { Model },
	Last: { [Player]: Vector3 },
	Popped: { [Model]: boolean },
}

local Blocks = {}
local rule = Config.Hunt.Block
local flat = Vector3.new(1, 0, 1)
local blocks: { Block } = {}
local readyAt: { [Player]: number } = {}

local function lift(index: number)
	local block = table.remove(blocks, index)
	if block then
		for _, prop in block.Props do
			prop:Destroy()
		end
	end
end

local function solid(prop: Model)
	for _, part in prop:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery = true, true
		end
	end
end

function Blocks.Try(context: Context, wanted: Types.Wanted, now: number)
	local player, at = wanted.Player, wanted.At
	local drift = wanted.Velocity * flat
	if
		not at
		or wanted.Mode ~= 1
		or wanted.Sea
		or wanted.Heat.Stars < rule.Stars
		or drift.Magnitude < rule.Speed
		or now < (readyAt[player] or 0)
		or #context.Cars + 2 > Config.CarLimit
	then
		return
	end
	for _, block in blocks do
		if block.Owner == player then
			return
		end
	end
	readyAt[player] = now + rule.Retry
	local centre, along, half = Motor.Ahead(at, drift.Unit, rule.Near, rule.Far)
	local wave = Config.Waves[wanted.Heat.Stars]
	if not centre or not along or not half or not wave then
		return
	end
	local name = wave.Fleet[context.Random:NextInteger(1, #wave.Fleet)]
	local length = Gear.Size(Config.Fleet[name].Model).Z
	local across = Vector3.new(-along.Z, 0, along.X)
	local parked = 0
	for side = -1, 1, 2 do
		local spot = centre + across * side * (length / 2 + 0.5)
		parked += if Motor.Block(context, name, player, spot, across * -side, now + rule.Seconds)
			then 1
			else 0
	end
	if parked == 0 then
		return
	end
	readyAt[player] = now + rule.Gap
	local width = Gear.Size("SpikeStrip").X
	local inner = length + 1
	local count = math.clamp(math.floor((half - inner) / width), 0, rule.Strips)
	local line = centre - along * rule.Lead
	local props: { Model } = {}
	for side = -1, 1, 2 do
		for index = 1, count do
			local spot = line + across * side * (inner + (index - 0.5) * width)
			local prop = Gear.Prop("SpikeStrip", CFrame.lookAlong(spot, along), context.Folder)
			if prop then
				solid(prop)
				table.insert(props, prop)
			end
		end
	end
	table.insert(blocks, {
		Owner = player,
		At = line,
		Along = along,
		Across = across,
		Inner = inner,
		Outer = inner + count * width,
		Until = now + rule.Seconds,
		Props = props,
		Last = {},
		Popped = {},
	})
end

local function cross(context: Context, block: Block, player: Player): boolean
	local vehicles = context.Services.VehicleService
	local model = vehicles:Occupied(player)
	local before = block.Last[player]
	local at = if model then model:GetPivot().Position else nil
	block.Last[player] = at
	if not model or not at or not before then
		return false
	end
	local a, b = (before - block.At):Dot(block.Along), (at - block.At):Dot(block.Along)
	if (a < 0) == (b < 0) then
		return false
	end
	local side = math.abs((before:Lerp(at, a / (a - b)) - block.At):Dot(block.Across))
	if side > block.Inner - rule.Slack and side < block.Outer + rule.Slack and not block.Popped[model] then
		block.Popped[model] = true
		vehicles:Puncture(model, rule.Tyres)
	end
	return true
end

function Blocks.Step(context: Context, now: number)
	for index = #blocks, 1, -1 do
		local block = blocks[index]
		local wanted = context.Wanted[block.Owner]
		local at = wanted and wanted.At
		if not wanted or not at or wanted.Heat.Stars == 0 or now >= block.Until then
			lift(index)
			continue
		end
		for _, player in Players:GetPlayers() do
			if cross(context, block, player) and player == block.Owner then
				block.Until = math.min(block.Until, now + rule.Linger)
			end
		end
	end
end

function Blocks.Clear()
	for index = #blocks, 1, -1 do
		lift(index)
	end
	table.clear(readyAt)
end

function Blocks.Forget(player: Player)
	readyAt[player] = nil
end

return Blocks
