--!strict

export type Body = {
	Name: string,
	Kind: string,
	Latitude: number,
	Longitude: number,
	Distance: number,
	Radius: number,
	Hue: number,
	Seed: number,
}
local Universe = {}

function Universe.Generate(seed: number): { Body }
	local bodies: { Body } = {}
	local sequence = seed
	local function sample(): number
		sequence = sequence * 48271 % 2147483647
		return sequence / 2147483647
	end
	local function body(
		name: string,
		kind: string,
		lat: number,
		lon: number,
		distance: number,
		radius: number,
		hue: number
	)
		table.insert(
			bodies,
			table.freeze({
				Name = name,
				Kind = kind,
				Latitude = lat,
				Longitude = lon,
				Distance = distance,
				Radius = radius,
				Hue = hue,
				Seed = math.floor(sample() * 100000),
			})
		)
	end
	body("Luna", "Moon", 0.67, -1.39, 384400000, 1737400, 0.60)
	body("Mars", "Rock", 0.42, -1.70, 7.8e10, 3389500, 0.055)
	body("Saturn", "Rings", -0.21, -1.90, 1.36e12, 58232000, 0.105)
	for index, name in { "Caldera", "Nacre", "Vesper", "Meridian" } do
		local lat, lon = math.asin(sample() * 1.7 - 0.85), sample() * math.pi * 2 - math.pi
		local distance = (index + sample() * 0.4) * 6e14
		body(name .. " Galaxy", "Galaxy", lat, lon, distance, 1.4e13, 0.48 + sample() * 0.45)
		body(
			name .. " Prime",
			if index % 2 == 0 then "Rings" else "Rock",
			lat + 0.013,
			lon + 0.011,
			distance * 1.012,
			2e7 + sample() * 5e7,
			sample()
		)
		body(
			name .. " Minor",
			"Moon",
			lat + 0.0130007,
			lon + 0.0110004,
			distance * 1.012 + 4e8,
			4e6 + sample() * 5e6,
			sample()
		)
	end
	return table.freeze(bodies)
end

return table.freeze(Universe)
