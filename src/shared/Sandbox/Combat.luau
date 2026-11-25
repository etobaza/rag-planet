--!strict

export type Haptic = "Light" | "Medium" | "Heavy" | "KO"

export type Swinging = {
	Key: string,
	Impulse: number,
	Lift: number,
}

export type Weighted = {
	Weight: number,
	Auto: boolean,
	Pellets: number,
	Cooldown: number,
	Charge: number,
	Knock: number,
}

local Combat = {
	Shares = table.freeze({
		Head = 1.2,
		UpperTorso = 1,
		LowerTorso = 1,
		HumanoidRootPart = 1,
		LeftUpperLeg = 1.15,
		RightUpperLeg = 1.15,
		LeftUpperArm = 0.85,
		RightUpperArm = 0.85,
		LeftLowerLeg = 0.9,
		RightLowerLeg = 0.9,
		LeftLowerArm = 0.42,
		RightLowerArm = 0.42,
		LeftHand = 0.45,
		RightHand = 0.45,
		LeftFoot = 0.7,
		RightFoot = 0.7,
	}),
	KickShares = table.freeze({
		Head = 0.8,
		UpperTorso = 1,
		LowerTorso = 1,
		HumanoidRootPart = 1,
		LeftUpperLeg = 0.8,
		RightUpperLeg = 0.8,
		LeftLowerLeg = 0.65,
		RightLowerLeg = 0.65,
		LeftFoot = 0.4,
		RightFoot = 0.4,
	}),
	Materials = table.freeze({
		Glass = 3,
		Fabric = 3,
		Wood = 7,
		WoodPlanks = 7,
		Plastic = 8,
		SmoothPlastic = 8,
		Brick = 22,
		Concrete = 34,
		Cobblestone = 34,
		Pavement = 34,
		Metal = 38,
		DiamondPlate = 45,
		CorrodedMetal = 38,
		Marble = 40,
		Slate = 40,
		Rock = 45,
		Granite = 45,
	}),
	WallLimit = 4,
	BodyCost = 12,
	ChargeLimit = 4,
	DecisiveWindow = 0.35,
}

local scale = 1024 * 1024

function Combat.Pack(power: number, extra: number, alt: boolean): number
	local p = math.round(math.clamp(power, 0, 1) * 1023)
	local e = math.round(math.clamp(extra, 0, 1) * 511)
	return (p * 1024 + e * 2 + (if alt then 1 else 0)) / scale
end

function Combat.Unpack(value: number): (number, number, boolean)
	local code = math.round(math.clamp(value, 0, 1) * scale)
	return (code // 1024) / 1023, ((code // 2) % 512) / 511, code % 2 == 1
end

function Combat.Curve(held: number, hold: number): number
	if hold <= 0 then
		return 0
	end
	local t = math.clamp(held / hold, 0, 1)
	return t * t
end

function Combat.Scale(tool: Weighted, fraction: number): (number, number)
	return 1 + (tool.Charge - 1) * fraction, 1 + (tool.Knock - 1) * fraction
end

function Combat.HitStop(tool: Weighted, melee: boolean): number
	if melee then
		return 0.02 + 0.011 * tool.Weight
	end
	if tool.Weight >= 5 and not tool.Auto and tool.Pellets == 1 then
		return 0.0065 * tool.Weight
	end
	return 0
end

function Combat.Trauma(tool: Weighted, melee: boolean): number
	local base = math.clamp(tool.Weight / 10, 0, 1) * (if melee then 0.7 else 0.4)
	if tool.Auto and not melee then
		base *= math.min(1, 3 * tool.Cooldown)
	end
	return base
end

function Combat.FovPunch(tool: Weighted, melee: boolean, decisive: boolean): number
	if tool.Weight < 7 or (tool.Auto and not melee) then
		return 0
	end
	return tool.Weight * (if decisive then 0.5 else 0.3)
end

function Combat.Haptic(tool: Weighted, decisive: boolean): Haptic
	if decisive then
		return "KO"
	elseif tool.Weight >= 7 then
		return "Heavy"
	elseif tool.Weight >= 4 then
		return "Medium"
	end
	return "Light"
end

function Combat.Trail(tool: Weighted): number
	return math.max(0.05, 0.22 - 0.008 * tool.Weight)
end

function Combat.Falloff(distance: number, radius: number): number
	if radius <= 0 then
		return 0
	end
	return (1 - math.clamp(distance / radius, 0, 1)) ^ 2.2
end

function Combat.BlastDamage(power: number, distance: number, radius: number, blocked: boolean): number
	return power * Combat.Falloff(distance, radius) * 1.75 * (if blocked then 0.3 else 1)
end

function Combat.BlastSpeed(speed: number, distance: number, radius: number, cap: number): number
	return math.min(speed * Combat.Falloff(distance, radius), cap)
end

function Combat.Bodies(tool: Weighted): number
	return if tool.Weight >= 4 then 2 else 1
end

function Combat.Pierced(pierce: number): number
	return math.clamp(1 + pierce // 30, 1, 4)
end

function Combat.Pattern(index: number, count: number, spin: number): (number, number)
	if count <= 1 or index == 1 then
		return 0, 0
	end
	local ring = if index <= 5 then 0.45 else 0.95
	local angle = spin + (index - 2) * math.pi / 2 + (if index > 5 then math.pi / 4 else 0)
	return math.cos(angle) * ring, math.sin(angle) * ring
end

function Combat.Beep(remaining: number): number
	return math.clamp(remaining * 0.28, 0.09, 0.6)
end

function Combat.Flight(distance: number, speed: number, lob: number, range: number): number
	if speed <= 0 then
		return 0
	end
	local longest = math.max(lob, range / speed)
	return math.clamp(distance / speed, math.max(lob, 0.05), longest)
end

function Combat.LaunchLimit(speed: number, lob: number, range: number, gravity: number): number
	if speed <= 0 then
		return 0
	end
	return speed + 0.5 * gravity * math.max(lob, range / speed) + 10
end

function Combat.Loop(distance: number, range: number): (number, number)
	local width = 3 + 8 * math.clamp(distance / math.max(range, 1), 0, 1)
	return width, 2.6 * distance
end

function Combat.Swing(
	tool: Swinging,
	part: string,
	direction: Vector3,
	knock: number,
	run: Vector3,
	downed: boolean
): (Vector3, number)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zero
	local boost = if downed then 1.25 else 1
	if tool.Key == "Kick" then
		local speed = 26 * (Combat.KickShares[part] or 0.7) * knock
		local carry = Vector3.new(run.X, 0, run.Z) * 0.4
		if carry.Magnitude > 26 then
			carry = carry.Unit * 26
		end
		local velocity = flat * speed + Vector3.new(0, speed * tool.Lift, 0) + carry
		return velocity.Unit, velocity.Magnitude * 40 * boost
	elseif tool.Key == "Slam" then
		return Vector3.new(0, -1, 0), tool.Impulse
	end
	local aim = flat + Vector3.new(0, tool.Lift, 0)
	local share = Combat.Shares[part] or 1
	return if aim.Magnitude > 0.01 then aim.Unit else direction, tool.Impulse * knock * share * boost
end

function Combat.Heading(direction: Vector3): (Vector3, Vector3)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local forward = (flat + Vector3.new(0, math.clamp(direction.Y, -0.3, 0.5), 0)).Unit
	return forward, forward:Cross(Vector3.new(0, 1, 0)).Unit
end

function Combat.Boomerang(
	origin: Vector3,
	forward: Vector3,
	right: Vector3,
	distance: number,
	width: number,
	t: number,
	home: Vector3
): Vector3
	local s = math.sin(math.pi * t)
	local out = forward * distance * s + right * width * (1 - math.cos(2 * math.pi * t)) * 0.5
	return origin:Lerp(home, t * t) + out + Vector3.yAxis * 0.8 * s
end

return table.freeze(Combat)
