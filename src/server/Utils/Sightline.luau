--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Towers = require(ReplicatedStorage.Law.Towers)

export type Car = { Frame: CFrame, Size: Vector3, Speed: number }

local Sightline = {}
local tune = Config.Tactics.Sight
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true
local cars = RaycastParams.new()
cars.FilterType = Enum.RaycastFilterType.Include
cars.IgnoreWater = true
local hidden = { "Npcs", "Law", "Vehicles", "Charges", "Zones", "Gadgets", "Animals" }
local filteredAt = 0
local garage: Instance? = nil
local parked: { Car } = {}
local standing: Towers.Standing? = nil

local function refresh(now: number)
	if now < filteredAt then
		return
	end
	filteredAt = now + 1
	local list: { Instance } = {}
	local sandbox = workspace:FindFirstChild("Sandbox")
	if sandbox then
		for _, name in hidden do
			local folder = sandbox:FindFirstChild(name)
			if folder then
				table.insert(list, folder)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	params.FilterDescendantsInstances = list
	local folder = sandbox and sandbox:FindFirstChild("Vehicles")
	garage = folder
	cars.FilterDescendantsInstances = if folder then { folder } else {}
	table.clear(parked)
	if folder then
		for _, model in folder:GetChildren() do
			local chassis = if model:IsA("Model") then model.PrimaryPart else nil
			if chassis then
				table.insert(parked, {
					Frame = chassis.CFrame,
					Size = chassis.Size,
					Speed = chassis.AssemblyLinearVelocity.Magnitude,
				})
			end
		end
	end
end

local function holds(part: Instance, point: Vector3): boolean
	local model = part
	local parent = model.Parent
	while parent and parent ~= garage do
		model, parent = parent, parent.Parent
	end
	local chassis = if parent and model:IsA("Model") then model.PrimaryPart else nil
	if not chassis then
		return false
	end
	local at = chassis.CFrame:PointToObjectSpace(point)
	local half = chassis.Size / 2
	return math.abs(at.X) <= half.X + tune.Cabin
		and math.abs(at.Z) <= half.Z + tune.Cabin
		and at.Y > -3
		and at.Y < 9
end

local function vehicle(from: Vector3, to: Vector3): Vector3?
	local span = to - from
	local length = span.Magnitude
	if length <= tune.Hood then
		return nil
	end
	local direction = span / length
	local start = from + direction * tune.Hood
	for _ = 1, 4 do
		local hit = workspace:Raycast(start, to - start, cars)
		if not hit then
			return nil
		end
		local part = hit.Instance
		if part.Transparency < tune.Ghost then
			return if holds(part, to) then nil else hit.Position
		end
		start = hit.Position + direction * 0.1
		if (to - start):Dot(direction) <= 0 then
			return nil
		end
	end
	return nil
end

function Sightline.Bind(ruined: (x: number, z: number) -> any)
	standing = function(x: number, z: number): boolean
		return ruined(x, z) == nil
	end
end

function Sightline.Shot(from: Vector3, to: Vector3, now: number): (boolean, Vector3)
	debug.profilebegin("Law Sightline")
	refresh(now)
	local span = to - from
	local share = 1
	local hit = workspace:Raycast(from, span, params)
	if hit then
		share = (hit.Position - from).Magnitude / math.max(span.Magnitude, 0.01)
	end
	local body = vehicle(from, to)
	if body then
		share = math.min(share, (body - from).Magnitude / math.max(span.Magnitude, 0.01))
	end
	local tower = Towers.Hit(from, to, standing)
	if tower then
		share = math.min(share, tower)
	end
	debug.profileend()
	if share >= 1 then
		return true, to
	end
	return false, from + span * share
end

function Sightline.Clear(from: Vector3, goal: Vector3, now: number): boolean
	local top = goal + Vector3.yAxis * 1.5
	local clear, stop = Sightline.Shot(from, top, now)
	return clear or (stop - top).Magnitude < tune.Slack
end

function Sightline.Fits(from: Vector3, to: Vector3, radius: number, now: number): (boolean, boolean)
	refresh(now)
	if workspace:Spherecast(from, radius, to - from, params) then
		return false, false
	end
	if workspace:Spherecast(from, radius, to - from, cars) then
		return false, true
	end
	return true, false
end

function Sightline.Ground(point: Vector3, depth: number, now: number): Vector3?
	refresh(now)
	local hit = workspace:Raycast(point, Vector3.yAxis * -depth, params)
	return if hit then hit.Position else nil
end

function Sightline.Cars(now: number): { Car }
	refresh(now)
	return parked
end

function Sightline.Towers(at: Vector3, reach: number, into: { { number } })
	Towers.Near(at, reach, standing, into)
end

function Sightline.Inside(point: Vector3): boolean
	return Towers.Inside(point, standing)
end

return Sightline
