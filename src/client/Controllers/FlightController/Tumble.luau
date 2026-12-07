--!strict

export type Fall = {
	X: number,
	Y: number,
	Z: number,
	VX: number,
	VY: number,
	VZ: number,
	Floor: number,
	DX: number,
	DZ: number,
	Angle: number,
	Spin: number,
	Rested: number,
}

local Tumble = { Low = 0.65 }
local gravity, bounce, scrape = 60, 0.25, 3.5
local lying = math.pi / 2

function Tumble.New(
	x: number,
	y: number,
	z: number,
	vx: number,
	vy: number,
	vz: number,
	hx: number,
	hz: number
): Fall
	local speed = math.sqrt(vx * vx + vz * vz)
	local swept = if speed > 15 then -1 else 1
	if speed < 0.5 then
		vx, vz, speed = hx, hz, 1
	end
	return {
		X = x,
		Y = y,
		Z = z,
		VX = vx,
		VY = vy,
		VZ = vz,
		Floor = y,
		DX = vx / speed * swept,
		DZ = vz / speed * swept,
		Angle = 0,
		Spin = math.clamp(1 + speed * 0.12, 1, 8),
		Rested = 0,
	}
end

function Tumble.Step(fall: Fall, dt: number)
	fall.VY -= gravity * dt
	fall.X += fall.VX * dt
	fall.Y += fall.VY * dt
	fall.Z += fall.VZ * dt
	if fall.Y > fall.Floor then
		fall.Angle += fall.Spin * dt
		return
	end
	fall.Y = fall.Floor
	fall.VY = if fall.VY < -10 then -fall.VY * bounce else 0
	local drag = math.exp(-scrape * dt)
	fall.VX *= drag
	fall.VZ *= drag
	fall.Spin += 9 * dt
	local goal = (fall.Angle // math.pi) * math.pi + lying
	local turn = goal - fall.Angle
	fall.Angle += math.clamp(turn, -fall.Spin * dt, fall.Spin * dt)
	local still = fall.VX * fall.VX + fall.VZ * fall.VZ < 1 and math.abs(goal - fall.Angle) < 1e-3
	fall.Rested = if still then fall.Rested + dt else 0
end

function Tumble.Airtime(rise: number): number
	return rise * 2 / gravity + 1 / scrape
end

function Tumble.Height(fall: Fall, lift: number): number
	return fall.Y + Tumble.Low + math.abs(math.cos(fall.Angle)) * (lift - Tumble.Low)
end

return Tumble
