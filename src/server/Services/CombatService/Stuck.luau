--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Types = require(script.Parent.Types)

type Entry = { Tool: Tools.Tool, Part: BasePart, Model: Model, Offset: Vector3, Pin: BallSocketConstraint? }

local Stuck = {}
local entries: { Entry } = {}
local perBody = 8
local limit = 60
local watched: { [Model]: RBXScriptConnection } = {}
local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Exclude

local function drop(index: number)
	local entry = table.remove(entries, index)
	if entry and entry.Pin then
		entry.Pin:Destroy()
	end
end

local function unpin(model: Model)
	for _, entry in entries do
		if entry.Model == model and entry.Pin then
			entry.Pin:Destroy()
			entry.Pin = nil
		end
	end
	local connection = watched[model]
	if connection then
		connection:Disconnect()
		watched[model] = nil
	end
	model:SetAttribute("Pinned", nil)
end

local function filter()
	local list: { Instance } = {}
	local sandbox = workspace:FindFirstChild("Sandbox")
	local npcs = sandbox and sandbox:FindFirstChild("Npcs")
	if npcs then
		table.insert(list, npcs)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	walls.FilterDescendantsInstances = list
end

local function pin(
	context: Types.Context,
	entry: Entry,
	point: Vector3,
	direction: Vector3,
	reach: number
): boolean
	filter()
	local hit = workspace:Raycast(point, direction * reach, walls)
	local wall = hit and hit.Instance
	if not hit or not wall or not wall.Anchored or hit.Distance < 0.05 then
		return false
	end
	context.Services.NpcService:Ragdoll(entry.Model)
	local limb = Instance.new("Attachment")
	limb.Name = "PinLimb"
	limb.Position = entry.Offset
	limb.Parent = entry.Part
	local anchor = Instance.new("Attachment")
	anchor.Name = "PinWall"
	anchor.WorldPosition = hit.Position
	anchor.Parent = wall
	local socket = Instance.new("BallSocketConstraint")
	socket.Name = "StuckPin"
	socket.Attachment0, socket.Attachment1 = limb, anchor
	socket.Parent = entry.Part
	socket.Destroying:Once(function()
		limb:Destroy()
		anchor:Destroy()
	end)
	CollectionService:AddTag(socket, "StuckPin")
	entry.Pin = socket
	local model = entry.Model
	model:SetAttribute("Pinned", true)
	if not watched[model] then
		watched[model] = model:GetAttributeChangedSignal("GetUp"):Connect(function()
			unpin(model)
		end)
	end
	return true
end

function Stuck.Lodge(
	context: Types.Context,
	tool: Tools.Tool,
	part: BasePart,
	point: Vector3,
	direction: Vector3,
	power: number
): boolean
	local model = context.Services.NpcService:Find(part)
	if not model then
		return false
	end
	local count = 0
	for index = #entries, 1, -1 do
		local entry = entries[index]
		if entry.Model.Parent == nil then
			drop(index)
		elseif entry.Model == model then
			count += 1
			if count >= perBody then
				drop(index)
			end
		end
	end
	while #entries >= limit do
		drop(1)
	end
	local entry: Entry = {
		Tool = tool,
		Part = part,
		Model = model,
		Offset = part.CFrame:PointToObjectSpace(point),
		Pin = nil,
	}
	table.insert(entries, entry)
	if tool.Pins > 0 and (power >= 0.6 or tool.Key ~= "Bow") then
		return pin(context, entry, point, direction, tool.Pins)
	end
	return false
end

function Stuck.Pry(context: Types.Context, model: Model, by: Player?): boolean
	for index = #entries, 1, -1 do
		local entry = entries[index]
		if entry.Model == model then
			local part = entry.Part
			local at = part.CFrame:PointToWorldSpace(entry.Offset)
			drop(index)
			if part.Parent then
				context.Services.NpcService:Hit(part, Body.Sharp, 4, at, Vector3.zero, by, false)
				context.Services.FxService:Emit(Wire.Gush, at, (at - part.Position).Unit, 3, nil)
				context.Services.FxService:Mark(part, Wire.Unstick, entry.Offset)
			end
			if model:GetAttribute("Pinned") then
				local still = false
				for _, other in entries do
					still = still or (other.Model == model and other.Pin ~= nil)
				end
				if not still then
					unpin(model)
				end
			end
			return true
		end
	end
	return false
end

function Stuck.Clear()
	for index = #entries, 1, -1 do
		drop(index)
	end
	for model in table.clone(watched) do
		unpin(model)
	end
end

return Stuck
