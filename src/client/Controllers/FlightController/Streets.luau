--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Geometry = require(script.Parent.Geometry)
local colors = {
	Color3.fromRGB(215, 167, 73),
	Color3.fromRGB(53, 89, 111),
	Color3.fromRGB(185, 80, 68),
	Color3.fromRGB(201, 205, 196),
	Color3.fromRGB(88, 115, 100),
}
type Actor = { Parts: { Part }, Offset: number, Lane: number, Axis: boolean, Walk: boolean }
type Traffic = { Actors: { Actor }, Parts: { BasePart }, Frames: { CFrame } }
local Streets = {}
local s = Planet.SurfaceScale
local floor = Vector3.yAxis * Planet.RenderHeight

function Streets.Create(parent: Instance): Traffic
	local actors = {}
	local visuals: { BasePart } = {}
	for i = 1, 44 do
		local walk = i > 22
		local parts = {}
		local function piece(name: string, size: Vector3, col: Color3, material: Enum.Material?)
			table.insert(parts, Geometry.Part(parent, name, size * s, col, CFrame.new(0, -300, 0), material))
		end
		local hue = colors[(i % #colors) + 1]
		if walk then
			piece("Pedestrian", Vector3.new(0.55, 0.76, 0.34), hue)
			piece(
				"Head",
				Vector3.one * 0.37,
				Color3.fromRGB(167 + i % 5 * 12, 124 + i % 4 * 14, 99 + i % 5 * 13)
			)
			piece("LeftLeg", Vector3.new(0.2, 0.65, 0.25), colors[2])
			piece("RightLeg", Vector3.new(0.2, 0.65, 0.25), colors[2])
		else
			piece("Vehicle", Vector3.new(2.1, 0.84, 4.8), hue)
			piece("Glass", Vector3.new(1.8, 0.68, 2.55), Color3.fromRGB(44, 66, 76))
			piece(
				"Headlights",
				Vector3.new(1.75, 0.16, 0.16),
				Color3.fromRGB(255, 228, 178),
				Enum.Material.Neon
			)
			piece("Taillights", Vector3.new(1.8, 0.15, 0.13), Color3.fromRGB(239, 83, 74), Enum.Material.Neon)
		end
		table.insert(actors, {
			Parts = parts,
			Offset = Layout.Hash(i, 12, 45),
			Lane = (i % 5) - 2,
			Axis = i % 2 == 0,
			Walk = walk,
		})
	end
	for _, actor in actors do
		for _, piece in actor.Parts do
			table.insert(visuals, piece)
		end
	end
	return { Actors = actors, Parts = visuals, Frames = table.create(#visuals) }
end

function Streets.Update(
	traffic: Traffic,
	east: number,
	south: number,
	city: number,
	now: number,
	panic: boolean
)
	local cell = Planet.Cell
	local transforms = traffic.Frames
	for index, actor in traffic.Actors do
		local axis = actor.Axis
		local cross = if axis then south else east
		local along = if axis then east else south
		local lane = math.floor(cross / cell) + actor.Lane
		local sign = if lane % 2 == 0 then 1 else -1
		local travel = if actor.Walk then 1.45 else 13.5
		local phase = now + actor.Offset * 95
		local movingTime = math.floor(phase / 10) * 7.5 + math.min(phase % 10, 7.5)
		local t = if actor.Walk then phase else movingTime
		local cycle = cell * 5
		local track = along
			+ (t * travel * sign + actor.Offset * cycle - along + cycle / 2) % cycle
			- cycle / 2
		local side = (lane + 0.5) * cell + sign * (if actor.Walk then 10.1 else 3.1)
		local x, z = if axis then track else side, if axis then side else track
		local kind = Layout.Kind(
			math.round(x / cell),
			math.round(z / cell),
			Planet.Cities[city].Seed,
			Planet.CityRadius
		)
		local here = floor + Vector3.new(x, 0, z) * s
		if kind == "Water" or kind == "Wild" then
			here -= Vector3.yAxis * 1000
		end
		local cf = CFrame.new(here)
			* CFrame.Angles(0, if axis then -sign * math.pi / 2 else (if sign > 0 then math.pi else 0), 0)
		local gait = math.sin(phase * 7) * 0.46
		if actor.Walk and panic and (Vector2.new(x - east, z - south)).Magnitude < 40 then
			cf *= CFrame.new(0, 0, -(1 + math.sin(phase * 2)) * 2 * s)
			gait = math.sin(phase * 14) * 0.8
		end
		local base = (index - 1) * 4
		if actor.Walk then
			transforms[base + 1] = cf * CFrame.new(0, 1.34 * s, 0)
			transforms[base + 2] = cf * CFrame.new(0, 1.91 * s, 0)
			transforms[base + 3] = cf * CFrame.new(-0.14 * s, 0.70 * s, 0) * CFrame.Angles(gait, 0, 0)
			transforms[base + 4] = cf * CFrame.new(0.14 * s, 0.70 * s, 0) * CFrame.Angles(-gait, 0, 0)
		else
			transforms[base + 1] = cf * CFrame.new(0, 0.72 * s, 0)
			transforms[base + 2] = cf * CFrame.new(0, 1.40 * s, 0.18 * s)
			transforms[base + 3] = cf * CFrame.new(0, 0.8 * s, -2.43 * s)
			transforms[base + 4] = cf * CFrame.new(0, 0.78 * s, 2.43 * s)
		end
	end
	workspace:BulkMoveTo(traffic.Parts, transforms, Enum.BulkMoveMode.FireCFrameChanged)
end

return Streets
