--!strict

local Seeded = require("./Seeded")

local Fracture = {}

Fracture.Spacing = 2.6
Fracture.Most = 30

local inset = 0.46
local tries = 8

function Fracture.Seed(key: string, index: number, at: Vector3): number
	local text = string.format(
		"%s|%d|%d|%d|%d",
		key,
		index,
		math.round(at.X * 100),
		math.round(at.Y * 100),
		math.round(at.Z * 100)
	)
	local value = 7
	for position = 1, #text do
		value = (value * 31 + string.byte(text, position)) % 2147483647
	end
	return value
end

function Fracture.Count(size: Vector3, least: number): number
	local face = math.max(size.X * size.Y, size.X * size.Z, size.Y * size.Z)
	return math.clamp(math.floor(face / (Fracture.Spacing * Fracture.Spacing)), least, Fracture.Most)
end

local function flatAxis(size: Vector3): string?
	local least = math.min(size.X, size.Y, size.Z)
	if least * 4 > math.max(size.X, size.Y, size.Z) then
		return nil
	end
	return if least == size.X then "X" elseif least == size.Y then "Y" else "Z"
end

local function flatten(value: Vector3, axis: string?): Vector3
	if not axis then
		return value
	end
	return Vector3.new(
		if axis == "X" then 0 else value.X,
		if axis == "Y" then 0 else value.Y,
		if axis == "Z" then 0 else value.Z
	)
end

function Fracture.Sites(seed: number, size: Vector3, hit: Vector3, count: number): ({ Vector3 }, { number })
	local half = size * inset
	local axis = flatAxis(size)
	local first = flatten(hit:Max(-half):Min(half), axis)
	local sites = { first }
	local distances = { 0 }
	local reach = size.Magnitude
	local spacing = (size.X * size.Y * size.Z / math.max(count, 1)) ^ (1 / 3) * 0.2
	local draw = 0
	local function roll(): number
		draw += 1
		return Seeded.Unit(seed, draw, 0)
	end
	for step = 1, count - 1 do
		for _ = 1, tries do
			local direction = flatten(Vector3.new(roll() - 0.5, roll() - 0.5, roll() - 0.5), axis)
			local distance = reach * ((step + roll() * 0.6) / count) ^ 1.7
			if direction.Magnitude > 0.001 then
				local candidate = (first + direction.Unit * distance):Max(-half):Min(half)
				local clear = true
				for _, site in sites do
					if (site - candidate).Magnitude < spacing then
						clear = false
						break
					end
				end
				if clear then
					table.insert(sites, candidate)
					table.insert(distances, (candidate - first).Magnitude)
					break
				end
			end
		end
	end
	return sites, distances
end

return table.freeze(Fracture)
