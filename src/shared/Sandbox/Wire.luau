--!strict

export type Effect = {
	Kind: number,
	Position: Vector3,
	Direction: Vector3,
	Amount: number,
}

local Wire = {
	Goo = 1,
	Gush = 2,
	Gibs = 3,
	Blast = 4,
	Spark = 5,
	Dust = 6,
	Fire = 7,
	Shatter = 8,
	Zap = 9,
	Splash = 10,
	Heal = 11,
	Revive = 12,
	Thud = 13,
	Smoke = 14,
	Pop = 15,
	Shot = 16,
	Wipe = 17,
	Steam = 18,
	Gas = 19,
	Acid = 20,
	Lava = 21,
	Ash = 22,
	Nuke = 23,
	Frost = 24,
	Break = 25,
	Swirl = 26,
	Honey = 27,
	Dig = 28,
	Splat = 29,
	Confetti = 30,
	Bolt = 31,
	Shake = 32,
	Shards = 33,
	Reset = 34,
	Cannon = 35,
	Wreckage = 36,
	Cue = 37,
	Size = 17,
	Stump = 1,
	Wound = 2,
	Bandage = 3,
	Slash = 4,
	Exit = 5,
	Bruise = 6,
	Burn = 7,
	Chill = 8,
	Poison = 9,
	Fumes = 10,
	Scald = 11,
	Corrode = 12,
	Infect = 13,
	Splint = 14,
	Clean = 15,
	Unstick = 16,
	Debris = table.freeze({
		Wood = 1,
		Brick = 2,
		Metal = 3,
		Ice = 4,
		Glass = 5,
		Concrete = 6,
		Stone = 7,
		Plastic = 8,
		Rubber = 9,
	}),
	Cues = table.freeze({
		Reload = 1,
		Pin = 2,
		Arm = 3,
		Detonate = 4,
		Rev = 5,
		Lasso = 6,
		Blink = 7,
		Shout = 8,
		Clatter = 9,
	}),
}

local function axis(value: number): number
	return math.clamp(math.round(value * 127), -127, 127)
end

function Wire.Encode(effects: { Effect }): buffer
	local bytes = buffer.create(#effects * Wire.Size)
	for index, effect in effects do
		local at = (index - 1) * Wire.Size
		local direction = effect.Direction
		buffer.writeu8(bytes, at, effect.Kind)
		buffer.writef32(bytes, at + 1, effect.Position.X)
		buffer.writef32(bytes, at + 5, effect.Position.Y)
		buffer.writef32(bytes, at + 9, effect.Position.Z)
		buffer.writei8(bytes, at + 13, axis(direction.X))
		buffer.writei8(bytes, at + 14, axis(direction.Y))
		buffer.writei8(bytes, at + 15, axis(direction.Z))
		buffer.writeu8(bytes, at + 16, math.clamp(math.round(effect.Amount), 0, 255))
	end
	return bytes
end

function Wire.Decode(
	bytes: buffer,
	visit: (kind: number, position: Vector3, direction: Vector3, amount: number) -> ()
)
	local count = buffer.len(bytes) // Wire.Size
	for index = 0, count - 1 do
		local at = index * Wire.Size
		local position = Vector3.new(
			buffer.readf32(bytes, at + 1),
			buffer.readf32(bytes, at + 5),
			buffer.readf32(bytes, at + 9)
		)
		local direction = Vector3.new(
			buffer.readi8(bytes, at + 13) / 127,
			buffer.readi8(bytes, at + 14) / 127,
			buffer.readi8(bytes, at + 15) / 127
		)
		visit(buffer.readu8(bytes, at), position, direction, buffer.readu8(bytes, at + 16))
	end
end

return table.freeze(Wire)
