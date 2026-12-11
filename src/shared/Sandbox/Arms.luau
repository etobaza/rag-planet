--!strict

local Ballistics = require("./Ballistics")
local Body = require("./Body")
local Tactics = require("../Law/Tactics")

export type Use =
	"Bare"
	| "Swing"
	| "Shoot"
	| "Throw"
	| "Launch"
	| "Place"
	| "Beam"
	| "Freeze"
	| "Resize"
	| "Float"
	| "Lasso"
	| "Blink"
	| "Push"
	| "Sign"
	| "Dart"
	| "Treat"
	| "Shout"
	| "Show"
	| "Club"
	| "Fumble"

export type Row = {
	Key: string,
	Use: Use,
	Near: number,
	Far: number,
	Aim: number,
	Burst: { number },
	Gap: number,
	Rest: { number },
	Accuracy: number,
	Mag: number,
	Reload: number,
	Safe: number,
	Cook: number,
	Combo: { number },
	Charged: number,
	Move: string,
	Heal: string,
	Hostile: boolean,
}

export type Choice = { Kind: "Clubs" | "Any" | "Family" | "Tool", Family: string, Tool: number }

local Arms = {
	Families = table.freeze({ "Melee", "Gun", "Throw", "Launcher", "Explosive", "Beam", "Gadget", "Medic" }),
	FamilyIcons = table.freeze({
		"Bat",
		"Pistol",
		"Brick",
		"Bow",
		"TNT",
		"FreezeRay",
		"GravityGun",
		"Medkit",
	}),
	FamilyNames = table.freeze({
		"Melee",
		"Guns",
		"Throwables",
		"Launchers",
		"Explosives",
		"Beams",
		"Gadgets",
		"Medic",
	}),
	ToolOffset = 9,
	Heavy = table.freeze({ "Sledgehammer", "FireAxe", "Shovel" }),
	Order = table.freeze({
		"Adrenaline",
		"Bandage",
		"BloodBag",
		"Antidote",
		"BurnGel",
		"Splint",
		"StitchKit",
	}),
}

local rows: { [string]: Row } = {}

local function row(key: string, use: Use, fields: { [string]: any }?): Row
	local extra: { [string]: any } = fields or {}
	local made: Row = {
		Key = key,
		Use = use,
		Near = extra.Near or 0,
		Far = extra.Far or 6,
		Aim = extra.Aim or 0.3,
		Burst = extra.Burst or { 1, 1 },
		Gap = extra.Gap or 0,
		Rest = extra.Rest or { 0.9, 1.4 },
		Accuracy = extra.Accuracy or 0.7,
		Mag = extra.Mag or 0,
		Reload = extra.Reload or 0,
		Safe = extra.Safe or 0,
		Cook = extra.Cook or 0,
		Combo = extra.Combo or { 1, 1 },
		Charged = extra.Charged or 0,
		Move = extra.Move or "",
		Heal = extra.Heal or "",
		Hostile = if extra.Hostile == nil
			then use ~= "Treat" and use ~= "Show" and use ~= "Fumble"
			else extra.Hostile,
	}
	rows[key] = table.freeze(made)
	return made
end

local function bare(key: string, move: string)
	row(key, "Bare", { Move = move, Hostile = move ~= "Cpr" and move ~= "Talk" })
end

bare("Hand", "Shove")
bare("Fists", "")
bare("Kick", "Kick")
bare("Slam", "Haymaker")
bare("CPR", "Cpr")
bare("Talk", "Talk")

local function swing(key: string, low: number, high: number, charged: number, alt: string)
	row(key, "Swing", { Combo = { low, high }, Charged = charged, Move = alt, Rest = { 0.25, 0.6 } })
end

swing("Bat", 1, 3, 0.3, "Shove")
swing("Crowbar", 1, 3, 0.2, "Shove")
swing("GolfClub", 1, 1, 0.5, "Shove")
swing("Shovel", 1, 2, 0.3, "Sweep")
swing("Sledgehammer", 1, 1, 0.6, "Sweep")
swing("FireAxe", 1, 2, 0.4, "Thrust")
swing("Katana", 2, 4, 0.2, "Thrust")
swing("Sword", 2, 3, 0.3, "Thrust")
swing("EnergyBlade", 2, 4, 0.2, "Thrust")
swing("Chainsaw", 3, 6, 0, "Rev")
swing("Mop", 1, 3, 0.1, "Shove")

local function gun(key: string, spec: { number })
	row(key, "Shoot", {
		Far = spec[1],
		Near = spec[2],
		Aim = spec[3],
		Burst = { spec[4], spec[5] },
		Gap = spec[6],
		Rest = { spec[7], spec[8] },
		Accuracy = spec[9],
		Mag = spec[10],
		Reload = spec[11],
	})
end

gun("Pistol", { 70, 5, 0.45, 1, 2, 0.32, 0.6, 1.1, 0.72, 8, 1.4 })
gun("Revolver", { 70, 5, 0.55, 1, 1, 0, 0.85, 1.3, 0.78, 6, 2.2 })
gun("HandCannon", { 60, 6, 0.65, 1, 1, 0, 1.2, 1.7, 0.72, 5, 2.4 })
gun("Rifle", { 85, 6, 0.55, 3, 5, 0.1, 0.7, 1.2, 0.55, 30, 2 })
gun("CombatRifle", { 110, 8, 0.6, 3, 4, 0.12, 0.8, 1.3, 0.62, 30, 2.1 })
gun("Shotgun", { 24, 0, 0.35, 1, 1, 0, 0.9, 1.4, 0.9, 6, 2.6 })
gun("Sniper", { 240, 35, 2.2, 1, 1, 0, 2.4, 3.4, 0.95, 5, 2.8 })
gun("Minigun", { 70, 8, 1.1, 12, 22, 0.06, 1.4, 2.2, 0.42, 200, 4 })

local function launch(key: string, spec: { number })
	row(key, "Launch", {
		Far = spec[1],
		Near = spec[2],
		Aim = spec[3],
		Burst = { spec[4], spec[5] },
		Gap = spec[6],
		Rest = { spec[7], spec[8] },
		Accuracy = spec[9],
		Safe = spec[10],
		Mag = spec[11],
		Reload = spec[12],
	})
end

launch("NailGun", { 45, 3, 0.4, 3, 5, 0.16, 0.8, 1.3, 0.6, 0, 24, 1.8 })
launch("Rocket", { 160, 34, 1, 1, 1, 0, 2.6, 3.6, 0.85, 31, 1, 2.6 })
launch("Crossbow", { 120, 8, 0.8, 1, 1, 0, 1.6, 2.2, 0.8, 0, 1, 1.2 })
launch("Bow", { 100, 8, 0.9, 1, 1, 0, 1.2, 1.8, 0.75, 0, 0, 0 })
launch("Harpoon", { 70, 6, 0.6, 1, 1, 0, 2, 3, 0.75, 0, 1, 1.6 })
launch("Slingshot", { 60, 5, 0.6, 1, 1, 0, 0.9, 1.4, 0.7, 0, 0, 0 })

local function throw(key: string, far: number, near: number, safe: number, cook: number)
	row(key, "Throw", { Far = far, Near = near, Aim = 0.35, Rest = { 1.1, 1.8 }, Safe = safe, Cook = cook })
end

throw("Brick", 45, 4, 0, 0)
throw("Rock", 45, 4, 0, 0)
throw("Bottle", 40, 4, 0, 0)
throw("Knife", 40, 4, 0, 0)
throw("Star", 45, 4, 0, 0)
throw("Spear", 50, 5, 0, 0)
throw("Boomerang", 40, 5, 0, 0)
throw("Banana", 22, 3, 0, 0)
throw("Grenade", 45, 24, 24, 1.2)
throw("FireJar", 40, 16, 16, 0)
throw("PoisonSplash", 40, 17, 17, 0)
throw("StickyBomb", 30, 18, 18, 0)

local function place(key: string, far: number, safe: number)
	row(key, "Place", { Far = far, Near = 0, Aim = 0.6, Rest = { 4, 6 }, Safe = safe })
end

place("C4", 9, 23)
place("Mine", 12, 18)
place("TNT", 9, 38)
row("Fireworks", "Show", { Far = 30, Aim = 0.6, Rest = { 6, 9 }, Safe = 10 })

local function beam(key: string, use: Use, far: number, rest: number)
	row(key, use, { Far = far, Aim = 0.4, Burst = { 4, 8 }, Gap = 0.25, Rest = { rest, rest * 1.5 } })
end

beam("Flamethrower", "Beam", 18, 1.2)
beam("Laser", "Beam", 70, 1.2)
beam("BoilingWater", "Beam", 14, 1.4)
beam("FreezeRay", "Freeze", 40, 2)
beam("GrowthRay", "Resize", 50, 2.2)
beam("ShrinkRay", "Resize", 50, 2.2)
row("Taser", "Beam", { Far = 25, Aim = 0.4, Rest = { 2.5, 3.5 } })
row("Lightning", "Beam", { Far = 60, Aim = 0.8, Rest = { 3.5, 5 }, Safe = 0 })
row("GravityGun", "Push", { Far = 35, Aim = 0.5, Rest = { 2.5, 3.5 } })
row("PushGun", "Push", { Far = 30, Aim = 0.4, Rest = { 2, 3 } })
row("Balloon", "Float", { Far = 8, Aim = 0.5, Rest = { 4, 6 } })
row("Lasso", "Lasso", { Far = 30, Near = 6, Aim = 0.8, Rest = { 4, 6 } })
row("PortalGun", "Blink", { Far = 60, Aim = 0.4, Rest = { 6, 9 }, Hostile = false })
row("Sign", "Sign", { Far = 4, Aim = 0.3, Rest = { 8, 12 } })
row("Megaphone", "Shout", { Far = 25, Aim = 0.3, Rest = { 3, 5 } })
row("Cape", "Show", { Far = 10, Aim = 0.3, Rest = { 5, 8 } })
row("PoisonDart", "Dart", { Far = 60, Near = 4, Aim = 0.5, Rest = { 2.5, 3.5 }, Accuracy = 0.7 })
row("SleepDart", "Dart", { Far = 60, Near = 4, Aim = 0.5, Rest = { 2.5, 3.5 }, Accuracy = 0.7 })
row(
	"MedicineDart",
	"Dart",
	{ Far = 60, Near = 4, Aim = 0.5, Rest = { 3, 4 }, Accuracy = 0.8, Heal = "MedicineDart" }
)
for _, key in { "Rope", "Handcuffs", "Magnet" } do
	row(key, "Club", { Far = 5, Rest = { 0.5, 0.9 } })
end
for _, key in { "SwapRay", "BlackHole", "ZombieDart", "BubbleWrap" } do
	row(key, "Fumble", { Far = 8, Rest = { 6, 10 } })
end
for _, key in
	{
		"Bandage",
		"Splint",
		"Medkit",
		"Defibrillator",
		"Adrenaline",
		"Antidote",
		"Prosthetic",
		"BurnGel",
		"StitchKit",
		"BloodBag",
	}
do
	row(key, "Treat", { Far = 3, Heal = key })
end

Arms.Rows = table.freeze(rows)

function Arms.Row(key: string?): Row?
	return if key then rows[key] else nil
end

function Arms.Band(entry: Row, range: number, scale: number): (number, number)
	if entry.Use == "Swing" or entry.Use == "Club" or entry.Use == "Bare" then
		local reach = math.clamp(range * 0.72, 3.6, 6.5) * math.max(scale, 0.6)
		return 0, reach
	end
	local far = if range > 0 then math.min(entry.Far, range) else entry.Far
	return math.min(entry.Near, far * 0.8), far
end

function Arms.Spot(at: Vector3, target: Vector3, near: number, far: number): Vector3?
	local offset = Vector3.new(at.X - target.X, 0, at.Z - target.Z)
	local gap = offset.Magnitude
	local away = if gap > 0.05 then offset / gap else Vector3.xAxis
	if gap > far then
		local keep = math.max(near, far * 0.8)
		return Vector3.new(target.X, at.Y, target.Z) + away * keep
	elseif gap < near then
		return Vector3.new(target.X, at.Y, target.Z) + away * math.min(near * 1.25, far)
	end
	return nil
end

function Arms.Count(range: { number }, roll: () -> number): number
	local span = math.max(0, range[2] - range[1])
	return range[1] + math.min(span, math.floor(roll() * (span + 1)))
end

function Arms.Pause(range: { number }, roll: () -> number): number
	return range[1] + math.max(0, range[2] - range[1]) * roll()
end

function Arms.Chance(entry: Row, gap: number, far: number, speed: number, aimed: number): number
	return Tactics.Chance(entry.Accuracy, gap, math.max(far, 1), speed, 0, aimed)
end

function Arms.Miss(origin: Vector3, goal: Vector3, roll: () -> number): Vector3
	local side = (goal - origin):Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local sign = if roll() < 0.5 then -1 else 1
	return goal + side * sign * (2.5 + 3.5 * roll()) + Vector3.yAxis * (4 * roll() - 1)
end

function Arms.Flight(origin: Vector3, goal: Vector3, speed: number, lob: number): number
	local flat = Vector3.new(goal.X - origin.X, 0, goal.Z - origin.Z).Magnitude
	return math.max(flat / math.max(speed, 1) * (1 + lob * 2.4), 0.05)
end

function Arms.Lob(origin: Vector3, goal: Vector3, speed: number, lob: number, key: string): Vector3
	local t = Arms.Flight(origin, goal, speed, lob)
	local fall = Ballistics.Fall(key)
	local offset = goal - origin
	return Vector3.new(offset.X / t, (offset.Y + 0.5 * fall * t * t) / t, offset.Z / t)
end

function Arms.Lead(origin: Vector3, goal: Vector3, velocity: Vector3, speed: number, lob: number): Vector3
	local t = Arms.Flight(origin, goal, speed, lob)
	local ahead = goal + Vector3.new(velocity.X, 0, velocity.Z) * t
	t = Arms.Flight(origin, ahead, speed, lob)
	return goal + Vector3.new(velocity.X, 0, velocity.Z) * t
end

function Arms.Err(goal: Vector3, gap: number, skill: number, roll: () -> number): Vector3
	local spread = gap * 0.09 * (1 - math.clamp(skill, 0, 1)) + 0.6
	return goal + Vector3.new((roll() * 2 - 1) * spread, 0, (roll() * 2 - 1) * spread)
end

function Arms.Safe(entry: Row, radius: number): number
	return math.max(entry.Safe, if radius > 0 then radius + 5 else 0)
end

function Arms.Clear(point: Vector3, radius: number, friends: { Vector3 }): boolean
	for _, friend in friends do
		if (friend - point).Magnitude <= radius then
			return false
		end
	end
	return true
end

function Arms.Fire(from: Vector3, to: Vector3, others: { Vector3 }, slack: number): boolean
	for _, other in others do
		if Tactics.Between(from, to, other, slack) and (other - to).Magnitude > slack then
			return false
		end
	end
	return true
end

function Arms.Needs(body: Body.State, key: string): boolean
	if key == "Adrenaline" then
		return body.Alive and (body.HeartStopped or not body.Conscious)
	elseif key == "Bandage" then
		return Body.Bleeding(body) >= 0.3
	elseif key == "BloodBag" then
		return body.Blood < 70
	elseif key == "Antidote" then
		return body.Poison > 0 or body.Gas > 0
	elseif key == "BurnGel" then
		return body.Burning > 0 or body.Frost >= 20 or body.Scald > 0
	elseif key == "Splint" or key == "Prosthetic" then
		for _, name in Body.Limbs do
			local limb = body.Limbs[name]
			if limb.Broken and not limb.Splinted and not limb.Severed then
				return true
			end
		end
		return false
	elseif key == "StitchKit" then
		return body.HeartTorn or body.Throat or body.Lungs > 0
	elseif key == "Medkit" or key == "MedicineDart" then
		return body.Alive and Body.Trouble(body) >= 1
	end
	return false
end

function Arms.Treatment(body: Body.State, held: string?): string?
	if held and held ~= "Defibrillator" and Body.Treatments[held] and Arms.Needs(body, held) then
		return held
	end
	for _, key in Arms.Order do
		if Arms.Needs(body, key) then
			return key
		end
	end
	return nil
end

function Arms.Decode(value: number?): Choice
	local code = if type(value) == "number" then math.floor(value) else 0
	if code == 1 then
		return { Kind = "Any", Family = "", Tool = 0 }
	elseif code >= 2 and code < Arms.ToolOffset + 1 and Arms.Families[code - 1] then
		return { Kind = "Family", Family = Arms.Families[code - 1], Tool = 0 }
	elseif code > Arms.ToolOffset then
		return { Kind = "Tool", Family = "", Tool = code - Arms.ToolOffset }
	end
	return { Kind = "Clubs", Family = "", Tool = 0 }
end

function Arms.Usable(key: string): boolean
	local entry = rows[key]
	return entry ~= nil and entry.Use ~= "Bare" and entry.Use ~= "Fumble"
end

function Arms.Pick(choice: Choice, owned: { { Key: string, Family: string } }, roll: number): string?
	local pool: { string } = {}
	for _, tool in owned do
		local fits = if choice.Kind == "Family" then tool.Family == choice.Family else choice.Kind == "Any"
		if fits and Arms.Usable(tool.Key) then
			table.insert(pool, tool.Key)
		end
	end
	if #pool == 0 then
		return nil
	end
	return pool[math.clamp(math.floor(roll * #pool) + 1, 1, #pool)]
end

return table.freeze(Arms)
