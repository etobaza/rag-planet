--!strict

export type Material = {
	Health: number,
	Shards: number,
	Brittle: boolean,
	Burns: boolean,
	Code: number,
}

export type Bucket = {
	Tokens: number,
	Rate: number,
	Burst: number,
	Last: number,
}

local Materials = {}

Materials.Kinds = table.freeze({
	Blunt = 1,
	Sharp = 2,
	Bullet = 3,
	Blast = 4,
	Fire = 5,
	Cold = 6,
	Shock = 7,
	Crush = 8,
	Poison = 9,
	Fall = 10,
	Shred = 11,
	Tear = 12,
	Scald = 13,
	Acid = 14,
	Gas = 15,
	Drown = 16,
	Infect = 17,
	Water = 18,
})

local kinds = Materials.Kinds

local function material(
	health: number,
	shards: number,
	brittle: boolean,
	burns: boolean,
	code: number
): Material
	return table.freeze({ Health = health, Shards = shards, Brittle = brittle, Burns = burns, Code = code })
end

Materials.List = table.freeze({
	Wood = material(30, 3, false, true, 1),
	Brick = material(55, 4, false, false, 2),
	Metal = material(60, 0, false, false, 3),
	Ice = material(35, 8, true, false, 4),
	Glass = material(6, 9, true, false, 5),
	Concrete = material(70, 3, false, false, 6),
	Stone = material(75, 3, false, false, 7),
	Plastic = material(60, 0, false, false, 8),
	Rubber = material(60, 0, false, false, 9),
	Leaves = material(1, 0, true, true, 1),
} :: { [string]: Material })

local inert =
	{ [kinds.Poison] = 0, [kinds.Gas] = 0, [kinds.Drown] = 0, [kinds.Infect] = 0, [kinds.Water] = 0 }

local function row(values: { [number]: number }): { [number]: number }
	for kind, value in inert do
		if values[kind] == nil then
			values[kind] = value
		end
	end
	return table.freeze(values)
end

local multipliers: { [string]: { [number]: number } } = {
	Wood = row({
		[kinds.Sharp] = 1.6,
		[kinds.Shred] = 2,
		[kinds.Tear] = 1.4,
		[kinds.Fire] = 1.5,
		[kinds.Blast] = 1.2,
		[kinds.Bullet] = 0.6,
		[kinds.Cold] = 0.5,
		[kinds.Shock] = 0.3,
		[kinds.Scald] = 0.4,
		[kinds.Acid] = 0.8,
	}),
	Brick = row({
		[kinds.Crush] = 1.4,
		[kinds.Blast] = 1.3,
		[kinds.Bullet] = 0.4,
		[kinds.Sharp] = 0.2,
		[kinds.Fire] = 0.1,
		[kinds.Cold] = 0.2,
		[kinds.Shock] = 0,
		[kinds.Acid] = 0.6,
		[kinds.Scald] = 0.1,
	}),
	Metal = row({
		[kinds.Blunt] = 0.6,
		[kinds.Bullet] = 0.5,
		[kinds.Sharp] = 0.3,
		[kinds.Fire] = 0.2,
		[kinds.Cold] = 0.3,
		[kinds.Shock] = 0.2,
		[kinds.Acid] = 1.5,
		[kinds.Scald] = 0.1,
	}),
	Ice = row({
		[kinds.Fire] = 2,
		[kinds.Scald] = 2.5,
		[kinds.Blunt] = 1.3,
		[kinds.Blast] = 1.4,
		[kinds.Cold] = 0,
		[kinds.Shock] = 0.3,
		[kinds.Acid] = 0.6,
		[kinds.Water] = 0.5,
	}),
	Glass = row({
		[kinds.Scald] = 1.5,
		[kinds.Blunt] = 1.4,
		[kinds.Bullet] = 1.2,
		[kinds.Blast] = 1.5,
		[kinds.Sharp] = 0.8,
		[kinds.Fire] = 0.4,
		[kinds.Shock] = 0.2,
		[kinds.Acid] = 0.3,
	}),
	Concrete = row({
		[kinds.Blunt] = 0.9,
		[kinds.Crush] = 1.3,
		[kinds.Blast] = 1.2,
		[kinds.Bullet] = 0.35,
		[kinds.Sharp] = 0.15,
		[kinds.Fire] = 0.05,
		[kinds.Cold] = 0.1,
		[kinds.Shock] = 0,
		[kinds.Acid] = 0.7,
		[kinds.Scald] = 0.05,
	}),
	Stone = row({
		[kinds.Blunt] = 0.9,
		[kinds.Crush] = 1.2,
		[kinds.Blast] = 1.1,
		[kinds.Bullet] = 0.3,
		[kinds.Sharp] = 0.1,
		[kinds.Fire] = 0.05,
		[kinds.Cold] = 0.1,
		[kinds.Shock] = 0,
		[kinds.Acid] = 0.5,
		[kinds.Scald] = 0.05,
	}),
	Plastic = row({
		[kinds.Bullet] = 0.1,
		[kinds.Blunt] = 0.7,
		[kinds.Sharp] = 0.8,
		[kinds.Fire] = 1.4,
		[kinds.Scald] = 1.2,
		[kinds.Acid] = 1.2,
		[kinds.Shock] = 0.5,
	}),
	Rubber = row({
		[kinds.Bullet] = 0.2,
		[kinds.Blunt] = 0.3,
		[kinds.Blast] = 0.8,
		[kinds.Fire] = 1.2,
		[kinds.Shock] = 0,
	}),
	Leaves = row({
		[kinds.Fire] = 3,
	}),
}

local enums: { [string]: string } = {
	Wood = "Wood",
	WoodPlanks = "Wood",
	Cardboard = "Wood",
	Brick = "Brick",
	Metal = "Metal",
	DiamondPlate = "Metal",
	CorrodedMetal = "Metal",
	Foil = "Metal",
	Ice = "Ice",
	Glacier = "Ice",
	Glass = "Glass",
	ForceField = "Glass",
	Concrete = "Concrete",
	Pavement = "Concrete",
	Asphalt = "Concrete",
	Plaster = "Concrete",
	Slate = "Stone",
	Rock = "Stone",
	Granite = "Stone",
	Cobblestone = "Stone",
	Marble = "Stone",
	Basalt = "Stone",
	Limestone = "Stone",
	Sandstone = "Stone",
	Pebble = "Stone",
	Plastic = "Plastic",
	SmoothPlastic = "Plastic",
	Neon = "Plastic",
	Rubber = "Rubber",
	Fabric = "Rubber",
	Leather = "Rubber",
	Grass = "Leaves",
	LeafyGrass = "Leaves",
}

function Materials.Get(name: string): Material
	return Materials.List[name] or Materials.List.Plastic
end

function Materials.FromEnum(name: string): string
	return enums[name] or "Plastic"
end

function Materials.Multiplier(name: string, kind: number?): number
	if not kind then
		return 1
	end
	local values = multipliers[name]
	local value = values and values[kind]
	return if value then value else 1
end

function Materials.Damage(name: string, kind: number?, amount: number): number
	return math.max(0, amount * Materials.Multiplier(name, kind))
end

function Materials.PieceHealth(name: string, volume: number): number
	return Materials.Get(name).Health * math.clamp(math.sqrt(math.max(volume, 0) / 60), 1, 4)
end

function Materials.Impact(speed: number, mass: number): number
	if speed < 24 then
		return 0
	end
	return (speed - 12) * math.clamp(mass / 14, 0.25, 4) * 0.9
end

function Materials.Break(name: string, extra: number?): number
	local entry = Materials.Get(name)
	return entry.Code + 16 * math.clamp(entry.Shards + (extra or 0), 0, 15)
end

function Materials.Bucket(rate: number, burst: number, now: number): Bucket
	return { Tokens = burst, Rate = rate, Burst = burst, Last = now }
end

function Materials.Take(bucket: Bucket, now: number, want: number): number
	bucket.Tokens = math.min(bucket.Burst, bucket.Tokens + (now - bucket.Last) * bucket.Rate)
	bucket.Last = now
	local granted = math.clamp(math.floor(bucket.Tokens), 0, want)
	bucket.Tokens -= granted
	return granted
end

return table.freeze(Materials)
