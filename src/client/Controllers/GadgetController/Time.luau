--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Types = require(script.Parent.Types)

type State = Types.State

local Time = {}
local lab = Config.Lab
local reason = "Time controls work only while you are alone in the park"

function Time.New(): Types.Time
	return {
		Slow = false,
		Frozen = false,
		Scale = 1,
		Target = 1,
		Setting = lab.SlowDefault,
		Gravity = Sandbox.Gravity,
		Wanted = Sandbox.Gravity,
		Applied = 1,
		Owned = {},
		Held = {},
		Scanned = 0,
		Checked = 0,
	}
end

function Time.Alone(state: State): boolean
	local player = state.Player
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or player:GetAttribute("Walking") ~= true then
		return false
	end
	for _, other in Players:GetPlayers() do
		local theirs = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		local present = other ~= player and other:GetAttribute("Walking") == true
		if present and theirs and theirs:IsA("BasePart") then
			if (theirs.Position - root.Position).Magnitude < lab.Alone then
				return false
			end
		end
	end
	return true
end

local function changed(time: Types.Time): boolean
	return time.Slow or time.Frozen or time.Gravity ~= Sandbox.Gravity
end

local function active(time: Types.Time): boolean
	return changed(time) or time.Wanted ~= Sandbox.Gravity or time.Scale < 0.999
end

function Time.Effective(time: Types.Time): number
	return if time.Frozen then 0 else time.Scale
end

local function scan(state: State)
	local time = state.Time
	local sandbox = workspace:FindFirstChild("Sandbox")
	local npcs = sandbox and sandbox:FindFirstChild("Npcs")
	if not npcs then
		return
	end
	for part in time.Owned do
		if not part.Parent or part.ReceiveAge ~= 0 then
			time.Owned[part] = nil
		end
	end
	for _, model in npcs:GetChildren() do
		for _, item in model:GetChildren() do
			if
				item:IsA("BasePart")
				and not time.Owned[item]
				and not item.Anchored
				and item.ReceiveAge == 0
			then
				time.Owned[item] = 1
			end
		end
	end
end

local function freeze(time: Types.Time)
	for part in time.Owned do
		if not time.Held[part] and part.Parent then
			time.Held[part] = { part.AssemblyLinearVelocity, part.AssemblyAngularVelocity }
			part.Anchored = true
		end
	end
end

local function thaw(time: Types.Time)
	for part, saved in time.Held do
		if part.Parent then
			part.Anchored = false
			part.AssemblyLinearVelocity = saved[1]
			part.AssemblyAngularVelocity = saved[2]
		end
	end
	table.clear(time.Held)
end

local function apply(state: State)
	local time = state.Time
	local effective = Time.Effective(time)
	if time.Frozen then
		freeze(time)
	elseif next(time.Held) then
		thaw(time)
	end
	if effective > 0 then
		for part, recorded in time.Owned do
			if math.abs(recorded - effective) > 1e-3 and part.Parent and not part.Anchored then
				local ratio = effective / recorded
				part.AssemblyLinearVelocity *= ratio
				part.AssemblyAngularVelocity *= ratio
				time.Owned[part] = effective
			end
		end
	end
	local gravity = time.Gravity * math.max(effective, 0.05) ^ 2
	if math.abs(workspace.Gravity - gravity) > 0.01 then
		workspace.Gravity = gravity
	end
	if time.Applied ~= effective then
		time.Applied = effective
		workspace:SetAttribute("TimeScale", effective)
		state.Controllers.AudioController:SetTimeScale(math.max(effective, 0.05))
	end
end

function Time.Reset(state: State)
	local time = state.Time
	time.Slow, time.Frozen, time.Target, time.Scale, time.Gravity = false, false, 1, 1, Sandbox.Gravity
	thaw(time)
	apply(state)
	table.clear(time.Owned)
end

function Time.SetSlow(state: State, on: boolean, scale: number?): string?
	local time = state.Time
	if scale then
		time.Setting = Fields.Snap(scale, lab.SlowMin, lab.SlowMax, lab.SlowStep)
	end
	if on and not Time.Alone(state) then
		return reason
	end
	time.Slow = on
	time.Target = if on then time.Setting else 1
	return nil
end

function Time.SetFreeze(state: State, on: boolean): string?
	if on and not Time.Alone(state) then
		return reason
	end
	state.Time.Frozen = on
	return nil
end

function Time.Want(state: State, value: any): number
	local snapped = Fields.Snap(
		if type(value) == "number" then value else Sandbox.Gravity,
		lab.GravityMin,
		lab.GravityMax,
		lab.GravityStep
	)
	state.Time.Wanted = snapped
	return snapped
end

function Time.SetGravity(state: State, value: number): string?
	local snapped = Time.Want(state, value)
	if snapped ~= Sandbox.Gravity and not Time.Alone(state) then
		return reason
	end
	state.Time.Gravity = snapped
	return nil
end

function Time.Step(state: State, dt: number): string?
	local time = state.Time
	if not active(time) and time.Applied == 1 then
		return nil
	end
	debug.profilebegin("Sandbox Gadget Time")
	local lost: string? = nil
	if state.Now - time.Checked >= 1 then
		time.Checked = state.Now
		if Time.Alone(state) then
			time.Gravity = time.Wanted
		elseif changed(time) then
			Time.Reset(state)
			lost = reason
		end
	end
	if not lost then
		if state.Now - time.Scanned >= 0.5 then
			time.Scanned = state.Now
			scan(state)
		end
		local step = dt / lab.Ease * math.abs(lab.SlowDefault - 1)
		local gap = time.Target - time.Scale
		time.Scale = if math.abs(gap) <= step then time.Target else time.Scale + math.sign(gap) * step
		apply(state)
	end
	debug.profileend()
	return lost
end

return Time
