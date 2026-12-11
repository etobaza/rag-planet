--!strict

local Headlines = {}

local byEvent: { [string]: { string } } = {
	Nuke = {
		"NUCLEAR TEST FLATTENS {place}; {n} DUMMIES 'MILDLY INCONVENIENCED'",
		"{who} PRESSES BIG RED BUTTON; {n} DUMMIES CANCEL LUNCH",
	},
	Tornado = {
		"TORNADO TOURS {place}, KEEPS {n} SOUVENIRS",
		"FUNNEL CLOUD ADOPTS {n} DUMMIES, RETURNS THEM AIRMAIL",
	},
	BlackHole = { "BLACK HOLE OPENS OVER {place}; {n} DUMMIES 'SPAGHETTIFIED BUT OK'" },
	Tsunami = {
		"WAVE FROM THE STRAIT WASHES {n} DUMMIES DOWN THE AVENUE",
		"{place} FLOODED; {n} DUMMIES BLAME {who}",
	},
	MeteorRain = {
		"METEORS STRIKE {place} {n} TIMES OVER, SCIENTISTS 'NOT SURPRISED'",
		"SKY FALLS; {n} DUMMIES ASK FOR REFUND",
	},
	SharkRain = {
		"SHARKS FALL FROM SKY; {n} DUMMIES 'SAW IT COMING'",
		"FORECAST WAS CLEAR, SAYS DUMMY HIT BY SHARK",
	},
	ZombieOutbreak = {
		"ZOMBIE OUTBREAK IN {place}; DOCTORS RECOMMEND ANTIDOTE",
		"{n} DUMMIES DOWN AS DEAD RISE; MAYOR 'MONITORING'",
	},
	Disco = {
		"{place} DISCO DRAWS RECORD CROWD; {n} INJURED DANCING",
		"MIRROR BALL SPOTTED OVER {place}; NOBODY ASKS WHY",
	},
	TRex = {
		"T-REX ESCAPES, {n} DUMMIES DISAGREE WITH IT",
		"PREHISTORIC GUEST CHOMPS {n}; ZOO 'LOOKING INTO IT'",
	},
	GiantDummy = {
		"GIANT DUMMY HURLS {n} NEIGHBOURS ACROSS {place}",
		"LOCAL GIANT 'JUST WANTED A HUG'; {n} DISAGREE",
	},
	ZeroGravity = {
		"GRAVITY TAKES DAY OFF; {n} DUMMIES DRIFT HOME",
		"PHYSICS PAUSED IN {place}; {n} LAND BADLY",
	},
	Earthquake = {
		"QUAKE SHAKES {place}; {n} DUMMIES 'FELT THAT'",
		"GROUND OPENS UNDER {place}; {who} DENIES EVERYTHING",
	},
	Lightning = {
		"LIGHTNING STRIKES {place}, TWICE, AND AGAIN; {n} CHARGED",
		"{n} DUMMIES RECHARGED BY STORM",
	},
	Fireworks = {
		"FIREWORK SHOW DAZZLES; {n} DUMMIES CAUGHT BY DUDS",
		"{place} LIT UP; {n} DUMMIES LIT UP MORE",
	},
	BullRun = { "STAMPEDE TRAMPLES {n}; BULLS 'HAD SOMEWHERE TO BE'" },
	BeeSwarm = { "BEES SWARM {place}; {n} DUMMIES NOW 'VERY ALLERGIC'" },
}

local general = {
	"{event} LEAVES {n} DUMMIES FLAT; CITY CALLS IT 'A TUESDAY'",
	"{n} DUMMIES DOWN AFTER {event}; {place} REOPENS IN FIVE MINUTES",
	"{who}'S {event} KNOCKS OUT {n}; 'FINE,' SAYS EVERYONE",
}

local quiet = {
	"{event} PASSES; NOBODY HURT, EVERYONE DISAPPOINTED",
	"{who} TRIGGERS {event}; DUMMIES 'NOT IMPRESSED'",
}

local function pick(list: { string }, roll: number): string
	return list[math.clamp(math.floor(roll * #list) + 1, 1, #list)]
end

local function fill(template: string, values: { [string]: string }): string
	local text = string.gsub(template, "{(%a+)}", function(key: string): string
		return values[key] or key
	end)
	return string.upper(string.sub(text, 1, 140))
end

function Headlines.Event(
	key: string,
	name: string,
	count: number,
	who: string,
	roll: number,
	place: string
): string
	local list = if count <= 0 then quiet else byEvent[key] or general
	return fill(pick(list, roll), { n = tostring(count), who = who, event = name, place = place })
end

function Headlines.Rescue(saved: number, total: number, who: string, roll: number): string
	local list = if saved >= total
		then { "HEROES CATCH ALL {n} FALLING DUMMIES; {who} SIGNS AUTOGRAPHS" }
		elseif saved == 0 then { "NOBODY CATCHES ANYONE; FALLING DUMMIES 'NOT SURPRISED'" }
		else {
			"RESCUERS CATCH {n} OF {total} FALLING DUMMIES",
			"{who} AND FRIENDS SAVE {n}; {total} ASKED",
		}
	return fill(pick(list, roll), { n = tostring(saved), total = tostring(total), who = who })
end

function Headlines.Digest(
	events: number,
	knockouts: number,
	top: string?,
	best: number,
	roll: number
): string?
	if events <= 0 then
		return nil
	end
	local list = {
		"{events} DISASTERS THIS HOUR; {n} DUMMIES DOWN; INSURERS FLEE CITY",
		"CITY SURVIVES {events} CATASTROPHES; {n} DUMMIES 'FINE'",
	}
	if top and best > 0 then
		table.insert(list, "{top} BLAMED FOR {best} KNOCKOUTS IN ONE GO; HERO OR MENACE?")
	end
	return fill(pick(list, roll), {
		events = tostring(events),
		n = tostring(knockouts),
		top = top or "",
		best = tostring(best),
	})
end

return table.freeze(Headlines)
