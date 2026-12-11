--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Packets = require(ReplicatedStorage.Packets)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Wire = require(ReplicatedStorage.Sandbox.Wire)

type Pending = { Effect: Wire.Effect, Except: Player? }

local FxService = { Name = "FxService" }
local pending: { Pending } = {}
local taps: { (kind: number, position: Vector3, amount: number) -> () } = {}
local heartbeat: RBXScriptConnection? = nil
local range = Sandbox.FxRange
local reset =
	Wire.Encode({ { Kind = Wire.Reset, Position = Vector3.zero, Direction = Vector3.zero, Amount = 0 } })

local function focus(player: Player): Vector3?
	local character = player.Character
	local root = character and character.PrimaryPart
	return if root then root.Position else nil
end

local function flush()
	if #pending == 0 then
		return
	end
	local batch = pending
	pending = {}
	for _, player in Players:GetPlayers() do
		local at = focus(player)
		if not at then
			continue
		end
		local mine: { Wire.Effect } = {}
		for _, item in batch do
			if item.Except ~= player and (item.Effect.Position - at).Magnitude <= range then
				table.insert(mine, item.Effect)
			end
		end
		if #mine > 0 then
			Packets.SandboxFx:FireClient(player, Wire.Encode(mine))
		end
	end
end

function FxService.Emit(
	_self: any,
	kind: number,
	position: Vector3,
	direction: Vector3,
	amount: number,
	except: Player?
)
	if #pending >= 400 then
		return
	end
	table.insert(pending, {
		Effect = { Kind = kind, Position = position, Direction = direction, Amount = amount },
		Except = except,
	})
	for _, tap in taps do
		tap(kind, position, amount)
	end
end

function FxService.Tap(
	_self: any,
	callback: (kind: number, position: Vector3, amount: number) -> ()
): () -> ()
	table.insert(taps, callback)
	return function()
		local index = table.find(taps, callback)
		if index then
			table.remove(taps, index)
		end
	end
end

function FxService.Mark(_self: any, part: BasePart, kind: number, offset: Vector3)
	local at = part.Position
	for _, player in Players:GetPlayers() do
		local seen = focus(player)
		if seen and (seen - at).Magnitude <= range then
			Packets.SandboxMark:FireClient(player, part, kind, offset)
		end
	end
end

function FxService.Reset(_self: any)
	table.clear(pending)
	for _, player in Players:GetPlayers() do
		Packets.SandboxFx:FireClient(player, reset)
	end
end

function FxService.Init(_self: any, _registry: { [string]: any }) end

function FxService.Start(_self: any)
	heartbeat = RunService.Heartbeat:Connect(flush)
end

function FxService.Destroy(_self: any)
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	table.clear(pending)
end

return FxService
