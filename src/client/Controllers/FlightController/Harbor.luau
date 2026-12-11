--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Geometry = require(script.Parent.Geometry)
local Moorings = require(script.Parent.Moorings)

type Vessel = {
	First: number,
	Count: number,
	Route: (clock: number) -> (number, number, number, number),
	Reach: number,
	Dodge: number,
}
local Harbor = {}
local s = Planet.SurfaceScale
local cell, seed, radius = Planet.Cell, Planet.Cities[1].Seed, Planet.CityRadius
local white = Color3.fromRGB(226, 226, 220)
local dodge = 34
local hulls = {
	Tug = {
		{ 0, 1.2, 0, 6, 2.6, 16, 150, 44, 36 },
		{ 0, 3.6, -1, 4.4, 2.4, 6, 226, 226, 220 },
		{ 0, 5.6, 0.5, 1, 2, 1, 38, 40, 46 },
		{ 0, 1, 26, 9, 2.2, 30, 58, 62, 70 },
	},
	Ferry = {
		{ 0, 1.6, 0, 11, 3.4, 44, 222, 140, 40 },
		{ 0, 4.8, 0, 9.6, 3, 36, 226, 226, 220 },
		{ 0, 7.2, 0, 6, 2, 12, 226, 226, 220 },
		{ 0, 9, 3, 1.4, 2.2, 1.4, 38, 40, 46 },
	},
	Sail = {
		{ 0, 0.6, 0, 3, 1.4, 10, 226, 226, 220 },
		{ 0, 7.4, -0.6, 0.16, 12, 0.16, 120, 110, 96 },
		{ 0, 6.6, 1.6, 0.1, 9, 4.2, 236, 232, 222 },
	},
	Freighter = {
		{ 0, 3, 0, 30, 8, 190, 40, 44, 52 },
		{ 0, 9, -74, 26, 14, 24, 226, 226, 220 },
		{ 0, 19, -74, 6, 8, 6, 176, 40, 36 },
		{ 0, 9.5, 10, 24, 5, 130, 150, 62, 44 },
		{ 0, 13.5, 30, 24, 3, 60, 40, 84, 140 },
	},
}

local function strait(z: number): number
	local _, east = Layout.Banks(z / cell, seed, radius)
	return (east + Layout.Strait / 2 + 0.5) * cell + 16
end

local function shuttle(clock: number, low: number, high: number, speed: number): (number, number)
	local length = high - low
	local travel = (clock * speed) % (length * 2)
	return if travel < length then low + travel else high - (travel - length),
		if travel < length then 1 else -1
end

function Harbor.Create(parent: Instance, cleanup: typeof(Trove.new()))
	local folder = Instance.new("Folder")
	folder.Name = "Harbor"
	cleanup:Add(folder)
	local parts: { BasePart }, offsets: { CFrame }, frames: { CFrame } = {}, {}, {}
	local fleet: { Vessel } = {}
	local function launch(kind: string, route: (clock: number) -> (number, number, number, number))
		local first = #parts + 1
		for _, piece in hulls[kind] do
			local part = Geometry.Part(
				folder,
				kind,
				Vector3.new(piece[4], piece[5], piece[6]) * s,
				Color3.fromRGB(piece[7], piece[8], piece[9]),
				CFrame.identity
			)
			table.insert(parts, part)
			table.insert(offsets, CFrame.new(piece[1] * s, piece[2] * s, piece[3] * s))
		end
		local wake = Geometry.Part(
			folder,
			"Wake",
			Vector3.new(hulls[kind][1][4] * 1.5, 0.1, hulls[kind][1][6] * 1.6) * s,
			white,
			CFrame.identity
		)
		wake.Transparency = 0.72
		table.insert(parts, wake)
		table.insert(offsets, CFrame.new(0, 0.12, -hulls[kind][1][6] * 0.9 * s))
		table.insert(fleet, {
			First = first,
			Count = #parts - first + 1,
			Route = route,
			Reach = hulls[kind][1][6] * s / 2 + 40,
			Dodge = 0,
		})
	end
	for index = 0, 2 do
		launch("Tug", function(clock)
			local z, way = shuttle(clock + index * 700, -34 * cell, 28 * cell, 6)
			local ahead = strait(z + way * 20)
			return strait(z), z, ahead - strait(z), way * 20
		end)
	end
	for index = 0, 1 do
		local row = (18 + index * 6 + 0.5) * cell
		local _, east = Layout.Banks(row / cell, seed, radius)
		local low, high = (east + 1.1) * cell, (east + Layout.Strait + 0.1) * cell
		launch("Ferry", function(clock)
			local lap = (clock + index * 37) % 110
			local out = math.clamp(lap / 40, 0, 1) - math.clamp((lap - 55) / 40, 0, 1)
			local way = if lap < 55 then 1 else -1
			return low + (high - low) * out, row, way, 0
		end)
	end
	for index = 0, 2 do
		local row = (-12 + index * 17) * cell
		local west = Layout.Banks(row / cell, seed, radius)
		local middle, reach = (west - 6) * cell, 140 + index * 50
		launch("Sail", function(clock)
			local turn = clock * 3 / reach + index * 2
			return middle + math.cos(turn) * reach,
				row + math.sin(turn) * reach,
				-math.sin(turn),
				math.cos(turn)
		end)
	end
	launch("Freighter", function(clock)
		local z, way = shuttle(clock, -40 * cell, 40 * cell, 5)
		return -41 * cell, z, 0, way
	end)
	for _, part in parts do
		table.insert(frames, part.CFrame)
	end
	local level = Planet.RenderHeight + Planet.SeaLevel * s
	local moorings = Moorings.Create(parent, cleanup)
	local stepped = os.clock()
	return function(alt: number, eye: Vector3)
		moorings(eye)
		local shown = alt < 6000
		if (folder.Parent ~= nil) ~= shown then
			folder.Parent = if shown then parent else nil
		end
		if not shown then
			return
		end
		local clock = workspace:GetServerTimeNow()
		local ease = math.min(1, (os.clock() - stepped) * 0.8)
		stepped = os.clock()
		local character = Players.LocalPlayer.Character
		local body = character and character.PrimaryPart
		for index, vessel in fleet do
			local x, z, dx, dz = vessel.Route(clock)
			local bob = math.sin(clock * 0.9 + index) * 0.18 * s
			local at = Vector3.new(x * s, level + bob, z * s)
			local heading = Vector3.new(dx, 0, dz)
			local want = 0
			if body and heading.Magnitude > 1e-3 then
				local away = (body.Position - at) * Vector3.new(1, 0, 1)
				local across = Vector3.new(-heading.Z, 0, heading.X).Unit
				if away.Magnitude < vessel.Reach and away:Dot(heading) > -20 then
					want = if away:Dot(across) > 0 then -dodge else dodge
				end
				vessel.Dodge += (want - vessel.Dodge) * ease
				at += across * vessel.Dodge
			end
			local root = if dx * dx + dz * dz > 1e-6
				then CFrame.lookAt(at, at - Vector3.new(dx, 0, dz))
				else CFrame.new(at)
			for slot = vessel.First, vessel.First + vessel.Count - 1 do
				frames[slot] = root * offsets[slot]
			end
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Harbor
