--!strict

export type Spring = { Position: number, Velocity: number }
export type Bucket = { Tokens: number, Capacity: number, Rate: number, At: number }

local Feel = {
	KickStiffness = 190,
	KickDamping = 17,
	PunchStiffness = 260,
	PunchDamping = 26,
	TraumaDecay = 1.7,
	ShakeDegrees = 2.6,
	ShakeHz = 21,
	KickLimit = 170,
	RollLimit = 36,
	RollCap = 2.5,
	PunchCap = 10,
	GrabReach = 60,
	HoldMax = 40,
	HoldMin = 4,
	HoldStep = 2.5,
	HoldRate = 22,
	TurnRate = math.rad(165),
	ThrowBoost = 46,
	ThrowCap = 190,
	ShoveReach = 12,
	ShoveSpeed = 24,
	ShoveLift = 0.28,
	ShoveCooldown = 0.4,
	ShoveArms = 0.28,
	TearSpeed = 170,
	TearDecay = 0.7,
	TearScale = 28,
	HoldSpeed = 170,
	HoldResponse = 22,
	HoldAccel = 420,
	DummyMass = 14,
}

local tearCosts: { [string]: number } = { LeftArm = 1, RightArm = 1, LeftLeg = 1.4, RightLeg = 1.4, Head = 2 }

function Feel.Spring(): Spring
	return { Position = 0, Velocity = 0 }
end

function Feel.Step(spring: Spring, stiffness: number, damping: number, dt: number)
	local steps = math.max(1, math.ceil(dt * 240))
	local h = dt / steps
	local position, velocity = spring.Position, spring.Velocity
	for _ = 1, steps do
		velocity += (-stiffness * position - damping * velocity) * h
		position += velocity * h
	end
	spring.Position, spring.Velocity = position, velocity
end

function Feel.Settled(spring: Spring): boolean
	return math.abs(spring.Position) < 0.002 and math.abs(spring.Velocity) < 0.02
end

function Feel.Kick(spring: Spring, degrees: number, limit: number)
	spring.Velocity = math.clamp(spring.Velocity + degrees * 28, -limit, limit)
end

function Feel.Punch(spring: Spring, degrees: number)
	spring.Velocity += math.clamp(degrees, -Feel.PunchCap, Feel.PunchCap) * 38
end

function Feel.Decay(trauma: number, dt: number): number
	return math.max(0, trauma - Feel.TraumaDecay * dt)
end

function Feel.Amplitude(trauma: number): number
	return trauma * trauma * Feel.ShakeDegrees
end

function Feel.Ease(current: number, goal: number, rate: number, dt: number): number
	return current + (goal - current) * (1 - math.exp(-rate * dt))
end

function Feel.Smoothstep(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

function Feel.Lightness(mass: number): number
	return math.min(1.4, 2 * Feel.DummyMass / (Feel.DummyMass + math.max(mass, 0)))
end

function Feel.HoldFloor(size: number): number
	return math.clamp(size * 0.75 + 3, Feel.HoldMin, 9)
end

function Feel.HoldDistance(initial: number, size: number): number
	return math.clamp(initial, Feel.HoldFloor(size), Feel.HoldMax)
end

function Feel.AssistRadius(distance: number, touch: boolean): number
	return math.min(2.5, (if touch then 1.1 else 0.5) + 0.006 * math.max(distance, 0))
end

function Feel.ShoveImpulse(mass: number): number
	return Feel.ShoveSpeed * math.min(mass, Feel.DummyMass)
end

function Feel.TearCost(limb: string): number?
	return tearCosts[limb]
end

function Feel.Tear(meter: number, speed: number, dt: number): number
	local gain = math.max(0, speed - Feel.TearSpeed) * 0.1
	return math.max(0, meter + (gain - meter * Feel.TearDecay) * dt)
end

function Feel.LandingTrauma(speed: number): number
	return math.clamp((speed - 18) / 260, 0, 0.35)
end

function Feel.LandingKick(speed: number): number
	return 0.35 + 1.25 * math.clamp((speed - 30) / 50, 0, 1)
end

function Feel.HurtKick(damage: number): number
	return math.min(1.6, damage * 0.08 + 0.3)
end

function Feel.HurtTrauma(damage: number): number
	return math.min(0.25, damage / 80)
end

function Feel.Bucket(capacity: number, rate: number, now: number): Bucket
	return { Tokens = capacity, Capacity = capacity, Rate = rate, At = now }
end

function Feel.Take(bucket: Bucket, now: number): boolean
	bucket.Tokens = math.min(bucket.Capacity, bucket.Tokens + (now - bucket.At) * bucket.Rate)
	bucket.At = now
	if bucket.Tokens < 1 then
		return false
	end
	bucket.Tokens -= 1
	return true
end

return table.freeze(Feel)
