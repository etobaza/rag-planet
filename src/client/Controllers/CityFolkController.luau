--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Toss = require(ReplicatedStorage.Sandbox.Toss)

type Flight = {
	Motion: Toss.Motion,
	Parts: { BasePart },
	Offsets: { CFrame },
	Groups: { number },
	Pivots: { Vector3 },
	Swings: { CFrame },
	Phase: number,
}
type Limb = { Socket: string, Holder: string, Axis: Vector3, Sign: number }

local CityFolkController = { Name = "CityFolkController" }
local connections: { RBXScriptConnection } = {}
local watched: { [Model]: RBXScriptConnection } = {}
local flights: { [Model]: Flight } = {}
local moved: { BasePart } = {}
local frames: { CFrame } = {}
local alive = false
local limbs: { Limb } = {
	{ Socket = "RagdollLeftShoulder1", Holder = "LeftUpperArm", Axis = Vector3.zAxis, Sign = 1 },
	{ Socket = "RagdollRightShoulder1", Holder = "RightUpperArm", Axis = Vector3.zAxis, Sign = -1 },
	{ Socket = "RagdollLeftHip1", Holder = "LeftUpperLeg", Axis = Vector3.xAxis, Sign = 1 },
	{ Socket = "RagdollRightHip1", Holder = "RightUpperLeg", Axis = Vector3.xAxis, Sign = -1 },
}
local members: { [string]: number } = {
	LeftUpperArm = 1,
	LeftLowerArm = 1,
	LeftHand = 1,
	RightUpperArm = 2,
	RightLowerArm = 2,
	RightHand = 2,
	LeftUpperLeg = 3,
	LeftLowerLeg = 3,
	LeftFoot = 3,
	RightUpperLeg = 4,
	RightLowerLeg = 4,
	RightFoot = 4,
}

local function capture(model: Model, motion: Toss.Motion): Flight?
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
	if not torso or not torso:IsA("BasePart") then
		return nil
	end
	local base = torso.CFrame
	local flight: Flight = {
		Motion = motion,
		Parts = {},
		Offsets = {},
		Groups = {},
		Pivots = table.create(#limbs, Vector3.zero),
		Swings = table.create(#limbs, CFrame.identity),
		Phase = (model:GetAttribute("Npc") :: number? or 0) * 1.7,
	}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(flight.Parts, item)
			table.insert(flight.Offsets, base:ToObjectSpace(item.CFrame))
			table.insert(flight.Groups, if item.Parent == model then members[item.Name] or 0 else 0)
		end
	end
	for index, limb in limbs do
		local holder = model:FindFirstChild(limb.Holder)
		local socket = holder and holder:FindFirstChild(limb.Socket)
		if socket and socket:IsA("Attachment") then
			flight.Pivots[index] = base:PointToObjectSpace(socket.WorldPosition)
		elseif holder and holder:IsA("BasePart") then
			flight.Pivots[index] =
				base:PointToObjectSpace((holder.CFrame * CFrame.new(0, holder.Size.Y / 2, 0)).Position)
		end
	end
	return flight
end

local function refresh(model: Model)
	local motion = Toss.Read(model)
	local flight = if motion then capture(model, motion) else nil
	if flight then
		flights[model] = flight
	else
		flights[model] = nil
	end
end

local function track(child: Instance)
	if not child:IsA("Model") or watched[child] then
		return
	end
	watched[child] = child:GetAttributeChangedSignal("ArcTime"):Connect(function()
		refresh(child)
	end)
	refresh(child)
end

local function untrack(child: Instance)
	if not child:IsA("Model") then
		return
	end
	local connection = watched[child]
	if connection then
		connection:Disconnect()
		watched[child] = nil
	end
	flights[child] = nil
end

local function step()
	if not next(flights) then
		return
	end
	debug.profilebegin("Sandbox CityFolk arcs")
	local now = workspace:GetServerTimeNow()
	table.clear(moved)
	table.clear(frames)
	for _, flight in flights do
		local motion = flight.Motion
		local t = math.max(0, now - motion.Start)
		local base = Toss.Frame(motion, t)
		local flailing = motion.Fall > 0
		if flailing then
			for index, limb in limbs do
				local pivot = flight.Pivots[index]
				local swing = math.sin(t * 9 + flight.Phase + index * 1.3) * 0.85 * limb.Sign
				flight.Swings[index] = CFrame.new(pivot)
					* CFrame.fromAxisAngle(limb.Axis, swing)
					* CFrame.new(-pivot)
			end
		end
		for index, part in flight.Parts do
			local group = flight.Groups[index]
			table.insert(moved, part)
			table.insert(
				frames,
				if flailing and group > 0
					then base * flight.Swings[group] * flight.Offsets[index]
					else base * flight.Offsets[index]
			)
		end
	end
	workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	debug.profileend()
end

function CityFolkController.Init(_self: any, _registry: { [string]: any }) end

function CityFolkController.Start(_self: any)
	alive = true
	table.insert(connections, RunService.PreRender:Connect(step))
	task.spawn(function()
		local root = workspace:WaitForChild("Sandbox", 60)
		local folder = root and root:WaitForChild("Npcs", 60)
		if not folder or not alive then
			return
		end
		table.insert(connections, folder.ChildAdded:Connect(track))
		table.insert(connections, folder.ChildRemoved:Connect(untrack))
		for _, child in folder:GetChildren() do
			track(child)
		end
	end)
end

function CityFolkController.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, connection in watched do
		connection:Disconnect()
	end
	table.clear(watched)
	table.clear(flights)
end

return CityFolkController
