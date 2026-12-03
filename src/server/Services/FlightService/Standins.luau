--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)
local Focus = require(script.Parent.Focus)
local Types = require(script.Parent.Types)

local Standins = { Content = {} :: { Vector3 } }
local interval, reach, lead, slack, drop, stride = 0.1, 3000, 200, 100, 0.25, 18
local streamed = { "Vehicles", "Animals", "Gadgets", "Graves", "StreetProps" }
local persistent = Enum.ModelStreamingMode.PersistentPerPlayer
local clock = 0
local sent: { [Player]: boolean } = {}
local held: { [Player]: { [Model]: boolean } } = {}
local pending: { [Player]: boolean } = {}
local dropped: { [Player]: number } = {}
local models: { Model } = {}
local spots: { Vector3 } = {}
local ids: { number } = {}
local frames: { CFrame } = {}
local scales: { number } = {}

local function gather()
	local content = Standins.Content
	table.clear(models)
	table.clear(spots)
	table.clear(ids)
	table.clear(frames)
	table.clear(scales)
	table.clear(content)
	local sandbox = workspace:FindFirstChild("Sandbox")
	if not sandbox then
		return
	end
	local npcs = sandbox:FindFirstChild("Npcs")
	for _, model in if npcs then npcs:GetChildren() else {} do
		local id = model:GetAttribute("Npc")
		local torso = model:FindFirstChild("LowerTorso")
		if typeof(id) == "number" and model:IsA("Model") and torso and torso:IsA("BasePart") then
			model.ModelStreamingMode = persistent
			table.insert(models, model)
			table.insert(spots, torso.Position)
			table.insert(ids, id)
			table.insert(frames, torso.CFrame)
			table.insert(scales, model:GetScale())
			table.insert(content, torso.Position)
		end
	end
	for _, name in streamed do
		local folder = sandbox:FindFirstChild(name)
		for _, item in if folder then folder:GetChildren() else {} do
			if item:IsA("PVInstance") then
				local at = item:GetPivot().Position
				table.insert(content, at)
				if item:IsA("Model") and name == "Vehicles" then
					item.ModelStreamingMode = persistent
					table.insert(models, item)
					table.insert(spots, at)
				end
			end
		end
	end
end

local function hold(player: Player, focus: Focus.State, now: number): { [Model]: boolean }
	local own = held[player]
	if not own then
		own = {}
		held[player] = own
	end
	for model in own do
		if not model.Parent then
			own[model] = nil
		end
	end
	local range = Focus.Radius + lead
	local nearest: Model?, farthest: Model?
	local nearestAt, farthestAt, waiting = range, range + slack, 0
	for index, model in models do
		local at = spots[index]
		local inner, outer = (at - focus.Center).Magnitude, (at - focus.Here).Magnitude
		if own[model] then
			local span = math.min(inner, outer)
			if not focus.Fast and span > farthestAt then
				farthest, farthestAt = model, span
			end
		elseif inner < Focus.Radius then
			own[model] = true
			model:AddPersistentPlayer(player)
		else
			local span = if focus.Fast then inner else math.min(inner, outer)
			if span < range then
				waiting += 1
				if span < nearestAt then
					nearest, nearestAt = model, span
				end
			end
		end
	end
	if nearest then
		own[nearest] = true
		nearest:AddPersistentPlayer(player)
	elseif farthest and now - (dropped[player] or 0) >= drop then
		dropped[player] = now
		own[farthest] = nil
		farthest:RemovePersistentPlayer(player)
	end
	pending[player] = waiting > 1
	return own
end

local function angle(value: number): number
	return math.clamp(math.round(value / math.pi * 127), -127, 127)
end

function Standins.Step(dt: number, pilots: { [Player]: Types.Pilot })
	clock += dt
	if clock < interval then
		return
	end
	clock %= interval
	gather()
	local now = os.clock()
	for player, pilot in pilots do
		if not pilot.Ready then
			continue
		end
		local focus = pilot.Focus
		local own = hold(player, focus, now)
		local packed = buffer.create(#ids * stride)
		local count = 0
		for index, id in ids do
			local frame = frames[index]
			local at = frame.Position
			if not own[models[index]] and (at - focus.Here).Magnitude < reach then
				local offset = count * stride
				local pitch, yaw, roll = frame:ToEulerAnglesYXZ()
				buffer.writeu16(packed, offset, id)
				buffer.writef32(packed, offset + 2, at.X)
				buffer.writef32(packed, offset + 6, at.Y)
				buffer.writef32(packed, offset + 10, at.Z)
				buffer.writei8(packed, offset + 14, angle(pitch))
				buffer.writei8(packed, offset + 15, angle(yaw))
				buffer.writei8(packed, offset + 16, angle(roll))
				buffer.writeu8(packed, offset + 17, math.clamp(math.round(scales[index] * 64), 1, 255))
				count += 1
			end
		end
		if count > 0 or sent[player] then
			local trimmed = buffer.create(count * stride)
			buffer.copy(trimmed, 0, packed, 0, count * stride)
			Packets.SandboxStandins:FireClient(player, trimmed)
			sent[player] = count > 0
		end
	end
end

function Standins.Pending(player: Player): boolean
	return pending[player] == true
end

function Standins.Forget(player: Player)
	sent[player] = nil
	held[player] = nil
	pending[player] = nil
	dropped[player] = nil
end

return Standins
