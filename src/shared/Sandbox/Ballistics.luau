--!strict

local Ballistics = {
	Gravity = 60,
}

local floaty: { [string]: number } = {
	Rocket = 0,
	Fireworks = 0.15,
	Crossbow = 0.25,
	Bow = 0.45,
	Harpoon = 0.4,
	Slingshot = 0.7,
	PoisonDart = 0.2,
	SleepDart = 0.2,
	ZombieDart = 0.2,
}

function Ballistics.Fall(key: string): number
	return Ballistics.Gravity * (floaty[key] or 1)
end

function Ballistics.Step(position: Vector3, velocity: Vector3, dt: number, key: string): (Vector3, Vector3)
	local gravity = Vector3.yAxis * -Ballistics.Fall(key)
	local nextVelocity = velocity + gravity * dt
	return position + (velocity + nextVelocity) * 0.5 * dt, nextVelocity
end

function Ballistics.At(origin: Vector3, velocity: Vector3, t: number, key: string): Vector3
	return origin + velocity * t + Vector3.yAxis * (-0.5 * Ballistics.Fall(key) * t * t)
end

return table.freeze(Ballistics)
