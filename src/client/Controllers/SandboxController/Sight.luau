--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Feel = require(script.Parent.Feel)
local Orbit = require(script.Parent.Orbit)

export type State = {
	On: boolean,
	Sense: number,
	Weight: number,
	Goal: Vector3?,
	GoalUntil: number,
	Turned: number,
	Yaw: number?,
	Pitch: number,
}

local Sight = {
	Slow = 0.72,
	Least = 0.2,
	Rate = 14,
	Reset = math.rad(25),
	SwingSeconds = 0.3,
	SwingRate = 16,
	SwingYield = math.rad(5),
	SwingAhead = 15,
	PitchLimit = math.rad(75),
}

function Sight.New(): State
	return {
		On = false,
		Sense = 1,
		Weight = 0,
		Goal = nil,
		GoalUntil = 0,
		Turned = 0,
		Yaw = nil,
		Pitch = 0,
	}
end

function Sight.Fits(tool: Tools.Tool?): boolean
	if not tool then
		return false
	end
	return tool.Family == "Gun"
		or tool.Family == "Launcher"
		or (tool.Family == "Throw" and tool.Key ~= "Bottle")
end

function Sight.Raise(state: State, tool: Tools.Tool, goal: Vector3?, now: number)
	state.On = true
	state.Sense = math.clamp(Sight.Slow / tool.Zoom, Sight.Least, 1)
	state.Goal, state.GoalUntil, state.Turned = goal, now + Sight.SwingSeconds, 0
end

function Sight.Lower(state: State)
	state.On, state.Goal = false, nil
end

local function swing(
	state: State,
	base: CFrame,
	offset: Vector3,
	yaw: number,
	pitch: number,
	dt: number,
	now: number
): (number, number)
	local goal = state.Goal
	if not goal then
		return 0, 0
	end
	local toward = goal - base:PointToWorldSpace(offset)
	if now >= state.GoalUntil or state.Turned > Sight.SwingYield or toward.Magnitude < 2 then
		state.Goal = nil
		return 0, 0
	end
	local goalYaw, goalPitch = Orbit.Angles(toward.Unit)
	local share = 1 - math.exp(-Sight.SwingRate * dt)
	return Orbit.Wrap(goalYaw - yaw) * share,
		(math.clamp(goalPitch, -Sight.PitchLimit, Sight.PitchLimit) - pitch) * share
end

function Sight.Step(state: State, camera: Camera, offset: Vector3, dt: number, now: number)
	state.Weight = Feel.Ease(state.Weight, if state.On then 1 else 0, Sight.Rate, dt)
	if not state.On and state.Weight < 0.01 then
		state.Weight, state.Yaw = 0, nil
		return
	end
	local base = camera.CFrame
	local yaw, pitch = Orbit.Angles(base.LookVector)
	local before = state.Yaw
	local turnedYaw = if before then Orbit.Wrap(yaw - before) else 0
	local turnedPitch = if before then pitch - state.Pitch else 0
	local turned = math.sqrt((turnedYaw * math.cos(pitch)) ^ 2 + turnedPitch ^ 2)
	local slow = if turned > Sight.Reset then 0 else (1 - state.Sense) * state.Weight
	state.Turned += if turned > Sight.Reset then 0 else turned
	local addYaw, addPitch = -turnedYaw * slow, -turnedPitch * slow
	local swingYaw, swingPitch = swing(state, base, offset, yaw + addYaw, pitch + addPitch, dt, now)
	addYaw += swingYaw
	addPitch += swingPitch
	if math.abs(addYaw) + math.abs(addPitch) > 1e-5 then
		Orbit.Turn(camera, base, addYaw, addPitch)
	end
end

function Sight.Mark(state: State, camera: Camera)
	if state.On or state.Weight > 0 then
		state.Yaw, state.Pitch = Orbit.Angles(camera.CFrame.LookVector)
	end
end

return Sight
