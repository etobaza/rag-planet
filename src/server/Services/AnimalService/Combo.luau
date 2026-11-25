--!strict

export type Rules = {
	Points: number,
	Window: number,
	Grace: number,
	Burst: number,
	Refill: number,
}

export type Hit = {
	Damage: number,
	Points: number,
}

export type Victim = {
	Points: number,
	At: number,
	Budget: number,
	Refilled: number,
	Up: number,
}

local Combo = {}

function Combo.New(rules: Rules, now: number): Victim
	return { Points = 0, At = -math.huge, Budget = rules.Burst, Refilled = now, Up = -math.huge }
end

function Combo.Hit(victim: Victim, hit: Hit, rules: Rules, now: number): (number, boolean)
	victim.Budget = math.min(rules.Burst, victim.Budget + (now - victim.Refilled) * rules.Refill)
	victim.Refilled = now
	local damage = math.min(hit.Damage, victim.Budget)
	victim.Budget -= damage
	if now - victim.Up < rules.Grace then
		victim.At = now
		return damage, false
	end
	if now - victim.At > rules.Window then
		victim.Points = 0
	end
	victim.At = now
	victim.Points += hit.Points
	if victim.Points >= rules.Points then
		victim.Points = 0
		return damage, true
	end
	return damage, false
end

function Combo.Stood(victim: Victim, now: number)
	victim.Up = now
	victim.Points = 0
end

return Combo
