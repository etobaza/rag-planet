--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Faces = require(script.Parent.Faces)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Face = {}
local random = Random.new()
local targets: { [string]: number } = {}
local info: Faces.Info = {
	Alive = true,
	Awake = true,
	Mode = "Idle",
	State = "",
	Pose = "",
	Tone = "",
	Pain = 0,
	Blood = 100,
	Oxygen = 100,
	Hit = false,
	Zombie = false,
	Frozen = false,
	Burning = false,
	Shocked = false,
	Poison = false,
}

function Face.Blank(): Types.Face
	return {
		Controls = nil,
		Name = "Calm",
		Dirty = true,
		Values = {},
		Written = {},
		PickAt = 0,
		Next = 0,
		Last = 0,
		BlinkAt = 0,
		BlinkUntil = 0,
		TalkUntil = 0,
		Tone = "",
		ToneUntil = 0,
	}
end

function Face.Bind(npc: Npc)
	local head = npc.Head
	local controls = head and head:FindFirstChildOfClass("FaceControls")
	npc.Face.Controls = controls
	npc.Face.BlinkAt = os.clock() + random:NextNumber(0.5, 5)
end

function Face.Talk(npc: Npc, tone: string, seconds: number, now: number)
	local face = npc.Face
	face.TalkUntil = now + seconds * NpcLook.FaceTalk
	face.Tone, face.ToneUntil = tone, now + seconds
	face.PickAt = 0
end

local function number(model: Model, name: string, default: number): number
	local value = model:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function pick(npc: Npc, now: number): string
	local model = npc.Model
	local face = npc.Face
	local status = npc.Status
	local state = model:GetAttribute("State")
	info.Alive, info.Awake = npc.Alive, npc.Awake
	info.Mode = npc.Mode
	info.State = if type(state) == "string" then state else ""
	info.Pose = if npc.ActionName ~= "" then npc.ActionName else npc.PoseName
	info.Tone = if now < face.ToneUntil then face.Tone else ""
	info.Pain = number(model, "Pain", 0)
	info.Blood = npc.Blood
	info.Oxygen = number(model, "Oxygen", 100)
	info.Hit = now - npc.HitAt < NpcLook.FaceWince
	info.Zombie = status.Zombie == true
	info.Frozen = status.Frozen == true
	info.Burning = status.Burning == true
	info.Shocked = status.Shocked == true
	info.Poison = model:GetAttribute("Poison") ~= nil
	return Faces.Pick(info)
end

local function write(face: Types.Face, controls: FaceControls, channel: string, value: number)
	if math.abs((face.Written[channel] or 0) - value) < 0.012 and value ~= 0 then
		return
	end
	if value == 0 then
		face.Written[channel] = nil
	else
		face.Written[channel] = value
	end
	(controls :: any)[channel] = value
end

local function snap(face: Types.Face, controls: FaceControls)
	local pose = Faces.Presets[face.Name].Pose
	for channel in face.Values do
		if pose[channel] == nil then
			face.Values[channel] = nil
			write(face, controls, channel, 0)
		end
	end
	for channel, weight in pose do
		face.Values[channel] = weight
		write(face, controls, channel, weight)
	end
end

local function eyes(npc: Npc, wander: number, now: number)
	local across, upward = 0, 0
	if wander > 0 then
		across = math.sin(now * 0.9 + npc.Id) * 0.6 * wander
		upward = math.cos(now * 0.6 + npc.Id * 1.7) * 0.35 * wander
	else
		local look = npc.Look
		local head = npc.Head
		local target = look.Target or look.Glance
		local point = if target and target.Parent then target.Position else look.Point
		if not point or not head then
			return
		end
		local offset = head.CFrame:PointToObjectSpace(point)
		if offset.Z > -0.5 then
			return
		end
		across = math.clamp(math.atan2(offset.X, -offset.Z) / math.rad(35), -1, 1)
		upward = math.clamp(math.atan2(offset.Y, -offset.Z) / math.rad(30), -1, 1)
	end
	if across > 0.05 then
		targets.EyesLookRight = across
	elseif across < -0.05 then
		targets.EyesLookLeft = -across
	end
	if upward > 0.05 then
		targets.EyesLookUp = upward
	elseif upward < -0.05 then
		targets.EyesLookDown = -upward
	end
end

local function aim(npc: Npc, preset: Faces.Preset, now: number, full: boolean)
	local face = npc.Face
	table.clear(targets)
	for channel, weight in preset.Pose do
		targets[channel] = weight
	end
	local blink = preset.Blink
	if blink then
		if now >= face.BlinkAt then
			face.BlinkUntil = now + NpcLook.FaceBlink
			face.BlinkAt = now + random:NextNumber(blink[1], blink[2])
		end
		if now < face.BlinkUntil then
			targets.LeftEyeClosed, targets.RightEyeClosed = 1, 1
		end
	end
	if now < face.TalkUntil and npc.Alive and npc.Awake then
		local beat = math.abs(math.sin(now * 13 + npc.Id))
		local phrase = 0.6 + 0.4 * math.sin(now * 3.1 + npc.Id * 2)
		targets.JawDrop = math.max(targets.JawDrop or 0, 0.1 + 0.32 * beat * phrase)
		targets.LipsTogether = 0
	end
	if preset.Tremble > 0 then
		local shake = math.noise(now * 9, npc.Id * 0.37) * preset.Tremble
		targets.JawDrop = math.clamp((targets.JawDrop or 0) + shake, 0, 1)
		targets.ChinRaiser = math.clamp((targets.ChinRaiser or 0) + math.abs(shake), 0, 1)
	end
	if full then
		eyes(npc, preset.Wander, now)
	end
end

function Face.Step(npc: Npc, now: number, dt: number)
	local face = npc.Face
	local controls = face.Controls
	if not controls or not controls.Parent then
		return
	end
	if now >= face.PickAt then
		face.PickAt = now + NpcLook.FacePick
		local name = pick(npc, now)
		if name ~= face.Name then
			face.Name, face.Dirty = name, true
		end
	end
	local distance = npc.Distance
	if distance > NpcLook.FaceReduced then
		if face.Dirty then
			face.Dirty = false
			snap(face, controls)
		end
		return
	end
	local full = distance <= NpcLook.FaceFull
	if not full and now < face.Next then
		return
	end
	local elapsed = if full then dt else math.min(now - face.Last, 0.5)
	face.Last, face.Next, face.Dirty = now, now + NpcLook.FaceInterval, false
	local preset = Faces.Presets[face.Name]
	aim(npc, preset, now, full)
	local rate = 1 - math.exp(-preset.Speed * elapsed)
	local quick = 1 - math.exp(-NpcLook.FaceBlinkRate * elapsed)
	local blinking = now < face.BlinkUntil
	local values = face.Values
	for channel, current in values do
		if targets[channel] == nil then
			local value = current * (1 - rate)
			if value < 0.015 then
				values[channel] = nil
				write(face, controls, channel, 0)
			else
				values[channel] = value
				write(face, controls, channel, value)
			end
		end
	end
	for channel, target in targets do
		local current = values[channel] or 0
		local lid = blinking and (channel == "LeftEyeClosed" or channel == "RightEyeClosed")
		local value = current + (target - current) * (if lid then quick else rate)
		values[channel] = value
		write(face, controls, channel, value)
	end
end

return Face
