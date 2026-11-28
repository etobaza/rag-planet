--!strict

local UserInputService = game:GetService("UserInputService")
local Feel = require(script.Parent.Feel)

export type State = {
	Params: RaycastParams,
	Exclude: { Instance },
	Character: Model?,
	Root: BasePart?,
	Hand: BasePart?,
	Head: BasePart?,
	Muzzle: Attachment?,
	Held: Instance?,
	Centered: boolean,
	Touch: boolean,
	Origin: Vector3,
	Direction: Vector3,
	FocusAt: number,
	FocusDistance: number,
}

local Aim = { FocusRange = 400, FocusEvery = 0.05, FocusAhead = 8 }
local castLimit = 1000

function Aim.New(): State
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	return {
		Params = params,
		Exclude = {},
		Character = nil,
		Root = nil,
		Hand = nil,
		Head = nil,
		Muzzle = nil,
		Held = nil,
		Centered = false,
		Touch = false,
		Origin = Vector3.zero,
		Direction = -Vector3.zAxis,
		FocusAt = 0,
		FocusDistance = 400,
	}
end

function Aim.Bind(state: State, character: Model?)
	state.Character = character
	local function part(name: string): BasePart?
		local found = character and character:FindFirstChild(name)
		return if found and found:IsA("BasePart") then found else nil
	end
	state.Root, state.Hand, state.Head = part("HumanoidRootPart"), part("RightHand"), part("Head")
	Aim.Refresh(state)
end

function Aim.Refresh(state: State)
	local character = state.Character
	local found = character and character:FindFirstChild("Muzzle", true)
	state.Muzzle = if found and found:IsA("Attachment") then found else nil
end

function Aim.Filter(state: State)
	local exclude = state.Exclude
	table.clear(exclude)
	if state.Character then
		table.insert(exclude, state.Character)
	end
	if state.Held then
		table.insert(exclude, state.Held)
	end
	state.Params.FilterDescendantsInstances = exclude
end

function Aim.Ray(state: State): (Vector3, Vector3)
	local camera = workspace.CurrentCamera
	if not camera then
		return state.Origin, state.Direction
	end
	local ray
	if state.Centered then
		local size = camera.ViewportSize
		ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	else
		local mouse = UserInputService:GetMouseLocation()
		ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	end
	state.Origin, state.Direction = ray.Origin, ray.Direction.Unit
	return state.Origin, state.Direction
end

local function dynamic(part: Instance): boolean
	return part:IsA("BasePart") and not part.Anchored
end

local function within(result: RaycastResult?, anchor: Vector3, range: number): RaycastResult?
	if result and (result.Position - anchor).Magnitude <= range + 2 then
		return result
	end
	return nil
end

function Aim.Target(state: State, range: number): RaycastResult?
	local origin, direction = Aim.Ray(state)
	local root = state.Root
	local anchor = if root then root.Position else origin
	local along = math.max(0, (anchor - origin):Dot(direction))
	local length = along + range
	Aim.Filter(state)
	local exact = workspace:Raycast(origin, direction * length, state.Params)
	if exact and dynamic(exact.Instance) then
		return within(exact, anchor, range)
	end
	local reach = if exact then exact.Distance else length
	local radius = Feel.AssistRadius(math.max(0, reach - along), state.Touch)
	local skip = math.max(0, reach - castLimit)
	local assisted =
		workspace:Spherecast(origin + direction * skip, radius, direction * (reach - skip), state.Params)
	if assisted and dynamic(assisted.Instance) then
		return within(assisted, anchor, range)
	end
	return within(exact, anchor, range)
end

function Aim.Point(state: State, range: number): Vector3
	local hit = Aim.Target(state, range)
	if hit then
		return hit.Position
	end
	local root = state.Root
	local origin, direction = state.Origin, state.Direction
	local anchor = if root then root.Position else origin
	local along = math.max(0, (anchor - origin):Dot(direction))
	return origin + direction * (along + math.min(range, 12))
end

function Aim.Focus(state: State, from: Vector3, facing: Vector3, now: number): Vector3
	local origin, direction = Aim.Ray(state)
	if now - state.FocusAt >= Aim.FocusEvery then
		state.FocusAt = now
		Aim.Filter(state)
		local hit = workspace:Raycast(origin, direction * Aim.FocusRange, state.Params)
		state.FocusDistance = if hit then hit.Distance else Aim.FocusRange
	end
	local distance = state.FocusDistance
	local along = direction:Dot(facing)
	if math.abs(along) > 1e-3 then
		local plane = (Aim.FocusAhead - (origin - from):Dot(facing)) / along
		local ahead = if along > 0
			then math.max(distance, math.min(plane, Aim.FocusRange))
			elseif plane > 0 then math.min(distance, plane)
			else distance
		distance += (ahead - distance) * Feel.Smoothstep(math.abs(along) / 0.3)
	end
	local toward = origin + direction * distance - from
	local near = math.clamp((toward.Magnitude - 2) / 3, 0, 1)
	return if near <= 0 then direction else direction:Lerp(toward.Unit, near).Unit
end

function Aim.Muzzle(state: State): Vector3
	local muzzle = state.Muzzle
	if muzzle and muzzle.Parent then
		return muzzle.WorldPosition
	end
	local hand = state.Hand or state.Head or state.Root
	return if hand then hand.Position else state.Origin
end

return Aim
