--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Feel = require(script.Parent.Feel)

type Pick = { Part: BasePart, Model: Instance, Score: number }

export type State = {
	Strength: number,
	Live: boolean,
	Touch: boolean,
	Range: number,
	Part: BasePart?,
	Model: Instance?,
	Wide: number,
	ScanAt: number,
	FoldersAt: number,
	Npcs: Instance?,
	Law: Instance?,
	Yaw: number?,
	Pitch: number,
	Weight: number,
	FreeUntil: number,
	TurnAt: number,
	SnapUntil: number,
	Params: RaycastParams,
	Exclude: { Instance },
	Picks: { Pick },
}

local Assist = {
	Levels = table.freeze({ 0, 0.6, 1, 1.45 }),
	Cone = math.rad(10),
	Keep = math.rad(15),
	Friction = 0.42,
	FrictionTouch = 0.34,
	FrictionMost = 0.65,
	Pull = 3.2,
	PullTouch = 4.2,
	Firing = 1.5,
	Strafe = 0.45,
	Yield = math.rad(3),
	Speed = math.rad(38),
	Dead = math.rad(0.5),
	Rise = 9,
	SnapSeconds = 0.22,
	SnapGain = 4,
	Free = math.rad(70),
	FreeSeconds = 0.35,
	Recent = 0.5,
	Reset = math.rad(25),
	Magnet = math.rad(1.8),
	MagnetTouch = math.rad(2.6),
	Body = 1.6,
	Hull = 9,
	On = 0.6,
	ScanEvery = 0.1,
	Tries = 3,
	PitchLimit = math.rad(80),
	MeleePad = 8,
	Spans = table.freeze(
		{ Gun = 220, Beam = 160, Launcher = 130, Throw = 110, Gadget = 120 } :: { [string]: number }
	),
}

local marks = table.freeze({ "UpperTorso", "Head" })

function Assist.New(): State
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return {
		Strength = 1,
		Live = false,
		Touch = false,
		Range = 0,
		Part = nil,
		Model = nil,
		Wide = Assist.Body,
		ScanAt = 0,
		FoldersAt = 0,
		Npcs = nil,
		Law = nil,
		Yaw = nil,
		Pitch = 0,
		Weight = 0,
		FreeUntil = 0,
		TurnAt = 0,
		SnapUntil = 0,
		Params = params,
		Exclude = {},
		Picks = {},
	}
end

function Assist.Span(tool: Tools.Tool?): number
	if not tool then
		return 0
	elseif tool.Family == "Melee" then
		return tool.Range + Assist.MeleePad
	end
	local span = Assist.Spans[tool.Family]
	return if span then math.min(span, tool.Range) else 0
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function angles(direction: Vector3): (number, number)
	return math.atan2(-direction.X, -direction.Z), math.asin(math.clamp(direction.Y, -1, 1))
end

local function drop(state: State)
	state.Part, state.Model, state.Weight = nil, nil, 0
end

local function folders(state: State, now: number)
	if now < state.FoldersAt then
		return
	end
	state.FoldersAt = now + 2
	local sandbox = workspace:FindFirstChild("Sandbox")
	state.Npcs = sandbox and sandbox:FindFirstChild("Npcs")
	state.Law = sandbox and sandbox:FindFirstChild("Law")
end

local function weigh(
	state: State,
	part: BasePart,
	model: Instance,
	wide: number,
	origin: Vector3,
	look: Vector3
)
	local offset = part.Position - origin
	local distance = offset.Magnitude
	local along = offset:Dot(look)
	if along < 1 or distance > state.Range then
		return
	end
	local angle = math.acos(math.clamp(along / distance, -1, 1))
	local held = model == state.Model
	local limit = (if held then Assist.Keep else Assist.Cone) + math.atan2(wide, distance)
	if angle <= limit then
		table.insert(
			state.Picks,
			{ Part = part, Model = model, Score = angle / limit * (if held then 0.6 else 1) }
		)
	end
end

local function gather(state: State, origin: Vector3, look: Vector3)
	table.clear(state.Picks)
	local npcs, law = state.Npcs, state.Law
	if npcs then
		for _, model in npcs:GetChildren() do
			if model:GetAttribute("Alive") == false then
				continue
			end
			for _, name in marks do
				local part = model:FindFirstChild(name)
				if part and part:IsA("BasePart") then
					weigh(state, part, model, Assist.Body, origin, look)
				end
			end
		end
	end
	if law then
		for _, box in law:GetChildren() do
			if
				box:IsA("BasePart")
				and box:GetAttribute("Air") == true
				and box:GetAttribute("State") ~= "Crash"
			then
				weigh(state, box, box, Assist.Hull, origin, look)
			end
		end
	end
	table.sort(state.Picks, function(a: Pick, b: Pick): boolean
		return a.Score < b.Score
	end)
end

local function open(state: State, pick: Pick, origin: Vector3, character: Model?): boolean
	local exclude = state.Exclude
	table.clear(exclude)
	if character then
		table.insert(exclude, character)
	end
	state.Params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(origin, pick.Part.Position - origin, state.Params)
	return hit == nil or hit.Instance == pick.Model or hit.Instance:IsDescendantOf(pick.Model)
end

local function scan(state: State, origin: Vector3, look: Vector3, character: Model?, now: number)
	state.ScanAt = now + Assist.ScanEvery
	folders(state, now)
	gather(state, origin, look)
	for index = 1, math.min(Assist.Tries, #state.Picks) do
		local pick = state.Picks[index]
		if open(state, pick, origin, character) then
			if pick.Model ~= state.Model then
				state.Weight = 0
			end
			state.Part, state.Model = pick.Part, pick.Model
			state.Wide = if pick.Part == pick.Model then Assist.Hull else Assist.Body
			return
		end
	end
	drop(state)
end

function Assist.Snap(state: State, now: number)
	state.SnapUntil = now + Assist.SnapSeconds
end

function Assist.Idle(state: State)
	state.Live, state.Yaw = false, nil
	drop(state)
end

local function turn(camera: Camera, base: CFrame, yaw: number, pitch: number)
	local focus = camera.Focus.Position
	local around = CFrame.Angles(0, yaw, 0)
	local right = around:VectorToWorldSpace(base.RightVector)
	camera.CFrame = CFrame.new(focus)
		* CFrame.fromAxisAngle(right, pitch)
		* around
		* CFrame.new(-focus)
		* base
end

function Assist.Step(
	state: State,
	camera: Camera,
	offset: Vector3,
	character: Model?,
	engaged: boolean,
	moving: boolean,
	dt: number,
	now: number
)
	local base = camera.CFrame
	local look = base.LookVector
	local origin = base:PointToWorldSpace(offset)
	local yaw, pitch = angles(look)
	local before = state.Yaw
	local turnedYaw = if before then wrap(yaw - before) else 0
	local turnedPitch = if before then pitch - state.Pitch else 0
	state.Yaw, state.Pitch = yaw, pitch
	if now >= state.ScanAt then
		scan(state, origin, look, character, now)
	end
	local part = state.Part
	if not part or not part.Parent or state.Strength <= 0 then
		drop(state)
		return
	end
	local level = math.cos(pitch)
	local turned = math.sqrt((turnedYaw * level) ^ 2 + turnedPitch ^ 2)
	if turned > Assist.Reset then
		turnedYaw, turnedPitch, turned = 0, 0, 0
	end
	local toward = part.Position - origin
	local distance = toward.Magnitude
	if distance < 2 then
		return
	end
	local goalYaw, goalPitch = angles(toward / distance)
	local offYaw, offPitch = wrap(goalYaw - yaw), goalPitch - pitch
	local off = math.sqrt((offYaw * level) ^ 2 + offPitch ^ 2)
	local size = math.atan2(state.Wide, distance)
	local cone, keep = Assist.Cone + size, Assist.Keep + size
	if off > keep then
		drop(state)
		return
	end
	local strength = state.Strength
	local near = Feel.Smoothstep(1 - off / cone)
	local slow = math.min(
		Assist.FrictionMost,
		(if state.Touch then Assist.FrictionTouch else Assist.Friction) * strength * near
	)
	local away = if off > 1e-4 and dt > 0
		then -(turnedYaw * level * offYaw * level + turnedPitch * offPitch) / off / dt
		else 0
	if away > Assist.Free then
		state.FreeUntil, state.Weight = now + Assist.FreeSeconds, 0
	elseif turned > 2e-4 and away <= 0 then
		state.TurnAt = now
	end
	local closing = now - state.TurnAt < Assist.Recent
	local wanted = (engaged or moving or closing) and now >= state.FreeUntil and off > Assist.Dead
	state.Weight = if wanted then Feel.Ease(state.Weight, 1, Assist.Rise, dt) else 0
	local snap = if now < state.SnapUntil and off <= cone then Assist.SnapGain else 1
	local rate = (if state.Touch then Assist.PullTouch else Assist.Pull)
		* strength
		* snap
		* (if engaged then Assist.Firing elseif closing then 1 else Assist.Strafe)
	local reach = 1 - Feel.Smoothstep((off - cone) / (keep - cone))
	local yield = 1 - math.clamp(away / Assist.Yield, 0, 1)
	local share = (1 - math.exp(-rate * dt)) * state.Weight * reach * yield
	local most = Assist.Speed * strength * snap * dt
	if off * share > most then
		share = most / off
	end
	local addYaw = offYaw * share - turnedYaw * slow
	local addPitch = offPitch * share - turnedPitch * slow
	addPitch = math.clamp(pitch + addPitch, -Assist.PitchLimit, Assist.PitchLimit) - pitch
	if math.abs(addYaw) + math.abs(addPitch) < 1e-5 then
		return
	end
	turn(camera, base, addYaw, addPitch)
	state.Yaw, state.Pitch = yaw + addYaw, pitch + addPitch
end

function Assist.Bend(state: State, origin: Vector3, direction: Vector3): Vector3
	local part = state.Part
	if not state.Live or state.Strength <= 0 or not part or not part.Parent then
		return direction
	end
	local toward = part.Position - origin
	local distance = toward.Magnitude
	if distance < 2 then
		return direction
	end
	local unit = toward / distance
	local angle = math.acos(math.clamp(direction:Dot(unit), -1, 1))
	local on = math.atan2(Assist.On, distance)
	local reach = on + (if state.Touch then Assist.MagnetTouch else Assist.Magnet) * state.Strength
	return if angle > on and angle <= reach then unit else direction
end

return Assist
