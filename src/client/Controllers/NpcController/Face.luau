--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Progress = require(ReplicatedStorage.Config.Progress)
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
	Line = "",
	Pain = 0,
	Blood = 100,
	Oxygen = 100,
	Hit = false,
	RightHit = false,
	Restrained = false,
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
		PickAt = 0,
		Next = 0,
		Last = 0,
		BlinkAt = 0,
		BlinkUntil = 0,
		TalkUntil = 0,
		LineExpression = "",
		LineUntil = 0,
		Rest = "Calm",
	}
end

function Face.Bind(npc: Npc)
	local head = npc.Head
	local controls = head and head:FindFirstChildOfClass("FaceControls")
	local style = npc.Model:GetAttribute("Face")
	local name = if type(style) == "number" then Progress.DummyFaces[style] else nil
	npc.Face.Controls = controls
	npc.Face.BlinkAt = os.clock() + random:NextNumber(0.5, 5)
	npc.Face.Rest = name and Faces.Rests[name] or "Calm"
end

function Face.Talk(npc: Npc, tone: string, seconds: number, now: number, mood: string, text: string)
	local face = npc.Face
	local letters = utf8.len(text) or #text
	face.TalkUntil = now + math.min(seconds, letters / NpcLook.FaceLettersPerSecond)
	face.LineExpression, face.LineUntil = Faces.Line(mood, tone), now + seconds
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
	info.Pose = if npc.ActionName ~= ""
		then npc.ActionName
		elseif npc.PoseName ~= "" then npc.PoseName
		else npc.Gait
	info.Line = if now < face.LineUntil then face.LineExpression else ""
	info.Pain = number(model, "Pain", 0)
	info.Blood = npc.Blood
	info.Oxygen = number(model, "Oxygen", 100)
	info.Hit = now - npc.HitAt < NpcLook.FaceWince
	local part = if info.Hit then model:GetAttribute("HitPart") else nil
	info.RightHit = type(part) == "string" and string.sub(part, 1, 5) == "Right"
	info.Restrained = model:GetAttribute("Cuffed") == true
		or model:GetAttribute("Chained") == true
		or model:GetAttribute("Pinned") == true
	info.Zombie = status.Zombie == true
	info.Frozen = status.Frozen == true
	info.Burning = status.Burning == true
	info.Shocked = status.Shocked == true
	info.Poison = status.Poison > 0
	local name = Faces.Pick(info)
	return if name == "Calm" then face.Rest else name
end

local function write(controls: FaceControls, channel: string, value: number)
	local current = (controls :: any)[channel]
	if current == value or (value ~= 0 and math.abs(current - value) < 0.012) then
		return
	end
	(controls :: any)[channel] = value
end

local function snap(face: Types.Face, controls: FaceControls)
	local pose = Faces.Presets[face.Name].Pose
	for channel in face.Values do
		if pose[channel] == nil then
			face.Values[channel] = nil
			write(controls, channel, 0)
		end
	end
	for channel, weight in pose do
		face.Values[channel] = weight
		write(controls, channel, weight)
	end
end

local function eyes(npc: Npc, wander: number, now: number)
	local across, upward = 0, 0
	local look = npc.Look
	local head = npc.Head
	local target = look.Target or (if now < look.Until then look.Glance else nil)
	local point = if target and target.Parent
		then target.Position
		elseif now < look.Until then look.Point
		else nil
	if point and head then
		local offset = head.CFrame:PointToObjectSpace(point)
		if offset.Z > -0.5 then
			return
		end
		across = math.clamp(math.atan2(offset.X, -offset.Z) / math.rad(35), -1, 1)
		upward = math.clamp(math.atan2(offset.Y, -offset.Z) / math.rad(30), -1, 1)
	elseif wander > 0 then
		across = math.sin(now * 0.9 + npc.Id) * 0.6 * wander
		upward = math.cos(now * 0.6 + npc.Id * 1.7) * 0.35 * wander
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

local function mouth(npc: Npc, now: number)
	local face = npc.Face
	local sound = npc.Voice.Sound
	local open = 0
	if now < face.LineUntil and sound and sound.IsPlaying and sound:IsDescendantOf(npc.Model) then
		open = math.clamp(sound.PlaybackLoudness / NpcLook.FaceVoicePeak, 0, 1)
	elseif now < face.TalkUntil then
		local beat = math.sin(now * 21 + npc.Id) * 0.5 + 0.5
		open = beat * (0.6 + 0.4 * math.sin(now * 4.1 + npc.Id))
	end
	if open > 0 then
		targets.JawDrop = math.max(targets.JawDrop or 0, open * 0.48)
		targets.Funneler = math.max(targets.Funneler or 0, open * (0.11 + 0.1 * math.sin(now * 12)))
		targets.LipsTogether = (targets.LipsTogether or 0) * (1 - open)
	end
end

local breaths: { [string]: { number } } = {
	Effort = { 1.3, 0.12 },
	Terror = { 1.8, 0.14 },
	Gasp = { 0.55, 0.3 },
	Laugh = { 4.5, 0.2 },
}

local function aim(npc: Npc, preset: Faces.Preset, now: number, full: boolean)
	local face = npc.Face
	table.clear(targets)
	for channel, weight in preset.Pose do
		targets[channel] = weight
	end
	if not npc.Alive or not npc.Awake or npc.Status.Frozen then
		return
	end
	local blink = preset.Blink
	if blink then
		if now >= face.BlinkAt then
			face.BlinkUntil = now + NpcLook.FaceBlink
			face.BlinkAt = now + random:NextNumber(blink[1], blink[2])
		end
		if now < face.BlinkUntil then
			local closure = if full
				then math.min(1, (face.BlinkUntil - now) / (NpcLook.FaceBlink * 0.5))
				else 1
			targets.LeftEyeClosed = math.max(closure, targets.LeftEyeClosed or 0)
			targets.RightEyeClosed = math.max(closure, targets.RightEyeClosed or 0)
			targets.LeftEyeUpperLidRaiser = (targets.LeftEyeUpperLidRaiser or 0) * (1 - closure)
			targets.RightEyeUpperLidRaiser = (targets.RightEyeUpperLidRaiser or 0) * (1 - closure)
		end
	end
	local breath = breaths[face.Name]
	if breath then
		targets.JawDrop = math.clamp(
			(targets.JawDrop or 0) + math.sin(now * 2 * math.pi * breath[1] + npc.Id) * breath[2],
			0,
			1
		)
	end
	mouth(npc, now)
	if preset.Tremble > 0 then
		local shake = math.noise(now * 9, npc.Id * 0.37) * preset.Tremble
		targets.JawDrop = math.clamp((targets.JawDrop or 0) + shake, 0, 1)
		targets.ChinRaiser = math.clamp((targets.ChinRaiser or 0) + math.abs(shake), 0, 1)
	end
	if full then
		eyes(npc, preset.Wander, now)
	end
end

local lids = {
	LeftEyeClosed = true,
	RightEyeClosed = true,
	LeftEyeUpperLidRaiser = true,
	RightEyeUpperLidRaiser = true,
}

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
		if face.Dirty or face.Last > 0 then
			face.Dirty = false
			face.Last = 0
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
	local blinking = preset.Blink ~= nil and now < face.BlinkUntil + NpcLook.FaceBlink
	local values = face.Values
	for channel, current in values do
		if targets[channel] == nil then
			local value = current * (1 - (if blinking and lids[channel] then quick else rate))
			if value < 0.015 then
				values[channel] = nil
				write(controls, channel, 0)
			else
				values[channel] = value
				write(controls, channel, value)
			end
		end
	end
	for channel, target in targets do
		local current = values[channel] or 0
		local lid = blinking and lids[channel]
		local value = current + (target - current) * (if lid then quick else rate)
		values[channel] = value
		write(controls, channel, value)
	end
end

return Face
