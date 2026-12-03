--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Mannequin = require(script.Parent.Mannequin)

type Standin = {
	Name: string,
	Parts: { BasePart },
	Scale: number,
	From: CFrame,
	To: CFrame,
	At: number,
	Real: number,
	Gone: number,
	Placed: boolean,
	Stamp: number,
}
export type State = {
	Parent: Folder,
	Body: Mannequin.Body?,
	Npcs: Instance?,
	Live: { [number]: Standin },
	Idle: { Standin },
	Stamp: number,
	Parts: { BasePart },
	Frames: { CFrame },
}

local Standins = {}
local hidden = CFrame.new(0, -300, 0)
local stride, interval, linger, lower = 18, 0.1, 1, 3

function Standins.Create(parent: Instance): State
	local folder = Instance.new("Folder")
	folder.Name = "SandboxStandins"
	folder.Parent = parent
	return {
		Parent = folder,
		Body = nil,
		Npcs = nil,
		Live = {},
		Idle = {},
		Stamp = 0,
		Parts = {},
		Frames = {},
	}
end

local function template(state: State): Mannequin.Body?
	if not state.Body then
		local rigs = ReplicatedStorage:FindFirstChild("Rigs")
		local rig = rigs and rigs:FindFirstChild("Dummy")
		state.Body = if rig and rig:IsA("Model") then Mannequin.Build(rig) else nil
	end
	return state.Body
end

local function sized(body: Mannequin.Body, standin: Standin, scale: number)
	if standin.Scale == scale then
		return
	end
	standin.Scale = scale
	for index, part in standin.Parts do
		local source = body.Parts[index]
		part.Size = source.Size * scale
		local mesh, like =
			part:FindFirstChildOfClass("SpecialMesh"), source:FindFirstChildOfClass("SpecialMesh")
		if mesh and like then
			mesh.Scale = like.Scale * scale
		end
	end
end

local function fresh(state: State, body: Mannequin.Body): Standin
	local parts: { BasePart } = {}
	for _, source in body.Parts do
		local copy = source:Clone()
		copy.CFrame = hidden
		copy.Parent = state.Parent
		table.insert(parts, copy)
	end
	return {
		Name = "",
		Parts = parts,
		Scale = 1,
		From = hidden,
		To = hidden,
		At = 0,
		Real = 0,
		Gone = 0,
		Placed = false,
		Stamp = 0,
	}
end

local function take(state: State, body: Mannequin.Body, id: number, root: CFrame): Standin
	local standin: Standin = table.remove(state.Idle) or fresh(state, body)
	standin.Name, standin.Real, standin.Gone, standin.Placed = `Npc{id}`, 0, 0, false
	standin.From, standin.To = root, root
	state.Live[id] = standin
	return standin
end

local function park(state: State, standin: Standin)
	if standin.Placed then
		standin.Placed = false
		for _, part in standin.Parts do
			table.insert(state.Parts, part)
			table.insert(state.Frames, hidden)
		end
	end
end

function Standins.Receive(state: State, bytes: buffer)
	local body = template(state)
	if not body then
		return
	end
	local now = os.clock()
	state.Stamp += 1
	for offset = 0, buffer.len(bytes) - stride, stride do
		local id = buffer.readu16(bytes, offset)
		local scale = buffer.readu8(bytes, offset + 17) / 64
		local torso = CFrame.new(
			buffer.readf32(bytes, offset + 2),
			buffer.readf32(bytes, offset + 6),
			buffer.readf32(bytes, offset + 10)
		) * CFrame.fromEulerAnglesYXZ(
			buffer.readi8(bytes, offset + 14) / 127 * math.pi,
			buffer.readi8(bytes, offset + 15) / 127 * math.pi,
			buffer.readi8(bytes, offset + 16) / 127 * math.pi
		)
		local seat = body.Offsets[lower]
		local root = torso * (CFrame.new(seat.Position * scale) * seat.Rotation):Inverse()
		local standin: Standin = state.Live[id] or take(state, body, id, root)
		standin.From = standin.From:Lerp(standin.To, math.clamp((now - standin.At) / interval, 0, 1))
		sized(body, standin, scale)
		standin.To, standin.At, standin.Stamp, standin.Gone = root, now, state.Stamp, 0
	end
	for _, standin in state.Live do
		if standin.Stamp ~= state.Stamp and standin.Gone == 0 then
			standin.Gone = now
		end
	end
end

function Standins.Step(state: State)
	local body = state.Body
	if not body then
		return
	end
	local npcs = state.Npcs
	if not npcs or not npcs.Parent then
		local sandbox = workspace:FindFirstChild("Sandbox")
		npcs = sandbox and sandbox:FindFirstChild("Npcs")
		state.Npcs = npcs
	end
	local now = os.clock()
	local parts, frames = state.Parts, state.Frames
	for id, standin in state.Live do
		local done = standin.Gone > 0 and now - standin.Gone > linger
		if npcs and npcs:FindFirstChild(standin.Name) then
			if standin.Real == 0 then
				standin.Real = now
			end
			done = done or now - standin.Real > NpcLook.FadeSeconds
		else
			standin.Real = 0
		end
		if done then
			park(state, standin)
			if standin.Gone > 0 then
				state.Live[id] = nil
				table.insert(state.Idle, standin)
			end
			continue
		end
		local alpha = math.clamp((now - standin.At) / interval, 0, 1)
		if alpha >= 1 and standin.Placed then
			continue
		end
		standin.Placed = true
		local root = standin.From:Lerp(standin.To, alpha)
		local scale = standin.Scale
		for index, part in standin.Parts do
			local offset = body.Offsets[index]
			table.insert(parts, part)
			table.insert(frames, root * CFrame.new(offset.Position * scale) * offset.Rotation)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
end

return Standins
