--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)

export type State = {
	Part: Part?,
	Mode: number,
	Slow: number,
	Rise: number,
	Fast: boolean,
	Settled: boolean,
	Pin: Vector3,
	Here: Vector3,
	Center: Vector3,
}

local Focus = { Radius = 1024 }
local follow, held, leaving, crossing, joining = 0, 1, 2, 3, 4
local cruise, settle, dwell = 110, 70, 0.35
local ceiling = Planet.RenderHeight + 1600
local near = 2000
local climb, glide, cross = 1600, 400, 6000
local drift, own, lag = 16, 400, 0.5

function Focus.New(): State
	return {
		Part = nil,
		Mode = follow,
		Slow = 0,
		Rise = 0,
		Fast = false,
		Settled = false,
		Pin = Vector3.zero,
		Here = Vector3.zero,
		Center = Vector3.zero,
	}
end

local function anchor(state: State): Part
	local part = state.Part
	if part then
		return part
	end
	local made = Instance.new("Part")
	made.Name = "PilotFocus"
	made.Size = Vector3.one
	made.Transparency = 1
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Parent = workspace
	state.Part = made
	return made
end

local function wanted(state: State, position: Vector3, content: { Vector3 }): boolean
	for _, point in content do
		if
			(point - position).Magnitude < Focus.Radius
			and (point - state.Center).Magnitude > Focus.Radius
		then
			return true
		end
	end
	return false
end

local function trail(player: Player, state: State, position: Vector3, speed: number, walking: boolean)
	local character = player.Character
	local root = character and character.PrimaryPart
	if walking and root then
		local close = math.max(own, speed * Planet.SurfaceScale * lag)
		state.Settled = state.Settled or (root.Position - position).Magnitude < close
		if state.Settled then
			if player.ReplicationFocus then
				player.ReplicationFocus = nil
			end
			return
		end
	end
	local part = anchor(state)
	if (part.Position - position).Magnitude > drift then
		part.CFrame = CFrame.new(position)
	end
	if player.ReplicationFocus ~= part then
		player.ReplicationFocus = part
	end
end

function Focus.Follow(player: Player, state: State)
	if state.Mode ~= follow then
		state.Mode, state.Rise = follow, 0
		player.ReplicationFocus = nil
	end
end

function Focus.Step(
	player: Player,
	state: State,
	position: Vector3,
	velocity: Vector3,
	walking: boolean,
	aloft: boolean,
	dt: number,
	content: { Vector3 },
	pending: boolean
)
	local speed = velocity.Magnitude
	local fast = speed > cruise and not walking
	state.Here, state.Fast = position, fast
	if not walking and not aloft then
		state.Settled = false
	end
	if aloft or (not walking and position.Y >= ceiling) then
		state.Center, state.Mode, state.Rise = position, follow, 0
		trail(player, state, position, speed, aloft)
		return
	end
	if state.Mode == follow then
		state.Center = position
		if fast then
			state.Mode, state.Slow, state.Pin, state.Rise = held, 0, position, 0
			anchor(state).CFrame = CFrame.new(position)
			player.ReplicationFocus = state.Part
		else
			trail(player, state, position, speed, walking)
		end
		return
	end
	if fast then
		state.Mode, state.Slow = held, 0
		return
	end
	if state.Mode == held then
		state.Slow = if walking or speed < settle then state.Slow + dt else 0
		if not walking and state.Slow < dwell then
			return
		end
		local away = position - state.Pin
		if away.X ^ 2 + away.Z ^ 2 < near ^ 2 then
			state.Mode = joining
		elseif walking or wanted(state, position, content) then
			state.Mode = leaving
		else
			return
		end
	end
	if state.Mode == leaving then
		local top = math.max(ceiling - state.Pin.Y, 0)
		state.Rise = math.min(top, state.Rise + climb * dt)
		if state.Rise >= top then
			state.Mode = crossing
		end
	elseif state.Mode == crossing then
		local high = Vector3.new(position.X, math.max(ceiling, position.Y), position.Z)
		local offset = high - (state.Pin + Vector3.yAxis * state.Rise)
		local reach = cross * dt
		if offset.Magnitude <= reach then
			state.Mode, state.Pin, state.Rise = joining, position, high.Y - position.Y
		else
			state.Pin += offset.Unit * reach
		end
	else
		if walking or not pending then
			local offset = position - state.Pin
			local reach = glide * dt
			state.Pin = if offset.Magnitude <= reach then position else state.Pin + offset.Unit * reach
			state.Rise = math.max(0, state.Rise - climb * dt)
		end
		if state.Rise <= 0 and (position - state.Pin).Magnitude < 1 then
			state.Center, state.Mode, state.Rise = position, follow, 0
			trail(player, state, position, speed, walking)
			return
		end
	end
	state.Center = state.Pin + Vector3.yAxis * state.Rise
	anchor(state).CFrame = CFrame.new(state.Center)
end

function Focus.Release(player: Player, state: State)
	if player.Parent then
		player.ReplicationFocus = nil
	end
	if state.Part then
		state.Part:Destroy()
		state.Part = nil
	end
	state.Mode, state.Rise = follow, 0
end

return Focus
