--!strict

export type Tuning = {
	Reach: number,
	Time: number,
	Gap: number,
	Tight: number,
	Brake: number,
	Margin: number,
	Ease: number,
	Push: number,
	Nudge: number,
	Swing: number,
	Still: number,
	Slow: number,
	Sunk: number,
	Level: number,
	Room: number,
	Patience: number,
	Hurry: number,
	Pass: number,
	Retreat: number,
}

export type Other = {
	Key: any,
	X: number,
	Y: number,
	Z: number,
	HeadX: number,
	HeadZ: number,
	VelocityX: number,
	VelocityZ: number,
	Long: number,
	Wide: number,
}

export type View = {
	Key: any,
	Quarry: any,
	X: number,
	Y: number,
	Z: number,
	HeadX: number,
	HeadZ: number,
	Speed: number,
	Want: number,
	Long: number,
	Wide: number,
	Gap: number,
}

export type Reading = {
	Cap: number,
	Push: number,
	Back: boolean,
	Rear: boolean,
	Still: boolean,
	Halted: boolean,
	Side: number,
	Gap: number,
	Key: any,
	X: number,
	Z: number,
	Clear: number,
	Deep: number,
	Room: number,
	Flank: number,
	Seen: boolean,
	SeenX: number,
	SeenZ: number,
}

export type Mind = {
	Waited: number,
	Pass: number,
	PassUntil: number,
	BackUntil: number,
	BackSteer: number?,
	Around: any,
	AroundX: number,
	AroundZ: number,
	AlongX: number,
	AlongZ: number,
	Berth: number,
	Depth: number,
}

local Yield = {}

function Yield.Reading(): Reading
	return {
		Cap = math.huge,
		Push = 0,
		Back = false,
		Rear = false,
		Still = false,
		Halted = false,
		Side = 0,
		Gap = math.huge,
		Key = nil,
		X = 0,
		Z = 0,
		Clear = 0,
		Deep = 0,
		Room = 0,
		Flank = 0,
		Seen = false,
		SeenX = 0,
		SeenZ = 0,
	}
end

function Yield.Other(): Other
	return {
		Key = nil,
		X = 0,
		Y = 0,
		Z = 0,
		HeadX = 0,
		HeadZ = 1,
		VelocityX = 0,
		VelocityZ = 0,
		Long = 0,
		Wide = 0,
	}
end

function Yield.View(): View
	return {
		Key = nil,
		Quarry = nil,
		X = 0,
		Y = 0,
		Z = 0,
		HeadX = 0,
		HeadZ = 1,
		Speed = 0,
		Want = 0,
		Long = 0,
		Wide = 0,
		Gap = 0,
	}
end

local function mark(into: Reading, other: Other, clear: number, deep: number, room: number)
	into.Key, into.X, into.Z, into.Clear, into.Deep, into.Room =
		other.Key, other.X, other.Z, clear, deep, room
end

local function sunk(view: View, other: Other): number
	local dx, dz = other.X - view.X, other.Z - view.Z
	local hx, hz, ox, oz = view.HeadX, view.HeadZ, other.HeadX, other.HeadZ
	local along = math.abs(hx * ox + hz * oz)
	local turned = math.abs(hx * oz - hz * ox)
	local depth = view.Long + along * other.Long + turned * other.Wide - math.abs(dx * hx + dz * hz)
	depth =
		math.min(depth, view.Wide + turned * other.Long + along * other.Wide - math.abs(dz * hx - dx * hz))
	depth = math.min(depth, other.Long + along * view.Long + turned * view.Wide - math.abs(dx * ox + dz * oz))
	return math.min(depth, other.Wide + turned * view.Long + along * view.Wide - math.abs(dz * ox - dx * oz))
end

local function inside(into: Reading)
	into.Cap, into.Back, into.Still, into.Halted, into.Gap = 0, true, false, false, 0
end

local function beside(
	into: Reading,
	other: Other,
	ahead: number,
	across: number,
	clear: number,
	deep: number,
	halted: boolean,
	tune: Tuning
)
	local away = if across < 0 then 1 else -1
	local room = math.abs(across) - clear
	if room < 0 then
		into.Push += away * tune.Push
		if ahead > 0 then
			inside(into)
		end
	elseif room < tune.Margin * 2 then
		into.Push += away * tune.Push * (1 - room / (tune.Margin * 2))
		if halted and into.Cap == math.huge then
			into.Flank = away
			mark(into, other, clear, deep, room)
		end
	end
end

local function side(across: number, facing: number): number
	if across > 0.75 then
		return -1
	elseif across < -0.75 then
		return 1
	end
	return if facing < -0.3 then 1 else -1
end

local function sweep(
	view: View,
	their: number,
	drift: number,
	space: number,
	across: number,
	clear: number,
	deep: number,
	tune: Tuning
): number
	local closing = math.max(view.Speed - their, 4)
	local first = across + drift * math.min(space / closing, tune.Time)
	local last = first + drift * math.min(2 * deep / closing, tune.Time)
	if first * last <= 0 or first * across <= 0 then
		return -clear
	end
	return math.min(math.abs(across), math.abs(first), math.abs(last)) - clear
end

local function front(
	into: Reading,
	view: View,
	other: Other,
	their: number,
	drift: number,
	space: number,
	across: number,
	clear: number,
	deep: number,
	reach: number,
	around: any,
	tune: Tuning
)
	local facing = other.HeadX * view.HeadX + other.HeadZ * view.HeadZ
	local halted = their * their + drift * drift < tune.Still * tune.Still
	local skirt = around ~= nil and (halted or other.Key == around)
	local wanted = if skirt then tune.Margin else tune.Margin * 2
	local room = math.abs(across) - clear
	if across > 0 or facing > 0.5 then
		room = sweep(view, their, drift, space, across, clear, deep, tune)
	end
	if room < wanted then
		local speed = math.max(view.Speed, 0)
		local rest = if skirt then tune.Tight * 0.5 else view.Gap
		local mine = if their < 0 then space * speed / (speed - their) else space
		local pace = math.max(their, 0)
			+ math.sqrt(2 * tune.Brake * math.max(mine - rest, 0))
			+ math.max(room, 0) * tune.Ease
		if pace < into.Cap then
			into.Cap, into.Gap, into.Side, into.Flank = pace, space, side(across, facing), 0
			into.Halted = halted
			into.Still = halted or (facing > 0.5 and their < view.Want * tune.Slow)
			mark(into, other, clear, deep, room)
		end
	end
	if facing < -0.3 and not halted then
		local near = math.clamp(1 - (math.abs(across) - clear) / (tune.Margin * 2), 0, 1)
		into.Push += side(across, facing) * near * (1 - space / reach) * tune.Nudge
	end
end

function Yield.Read(into: Reading, view: View, mind: Mind, others: { Other }, count: number, tune: Tuning)
	local around = if mind.Pass ~= 0 then mind.Around else nil
	into.Cap, into.Push, into.Back, into.Rear = math.huge, 0, false, false
	into.Still, into.Halted, into.Side, into.Gap, into.Flank = false, false, 0, math.huge, 0
	into.Key, into.Seen = nil, false
	local hx, hz = view.HeadX, view.HeadZ
	local reach = tune.Reach + math.max(view.Speed, 0) * tune.Time
	for index = 1, count do
		local other = others[index]
		if other.Key == view.Key or math.abs(other.Y - view.Y) > tune.Level then
			continue
		end
		if around ~= nil and other.Key == around then
			into.Seen, into.SeenX, into.SeenZ = true, other.X, other.Z
		end
		local dx, dz = other.X - view.X, other.Z - view.Z
		local ahead = dx * hx + dz * hz
		if other.Key == view.Quarry then
			if ahead > 0 and sunk(view, other) > tune.Sunk then
				inside(into)
			end
			continue
		end
		local across = dz * hx - dx * hz
		local along = math.abs(other.HeadX * hx + other.HeadZ * hz)
		local turned = math.abs(other.HeadZ * hx - other.HeadX * hz)
		local deep = view.Long + along * other.Long + turned * other.Wide
		local clear = view.Wide + turned * other.Long + along * other.Wide
		local space = ahead - deep
		local their = other.VelocityX * hx + other.VelocityZ * hz
		local drift = other.VelocityZ * hx - other.VelocityX * hz
		local far = reach + math.max(-their, 0) * tune.Time
		if space > far then
			continue
		elseif space >= 0 then
			front(into, view, other, their, drift, space, across, clear, deep, far, around, tune)
		elseif space > -2 * deep then
			local halted = their * their + drift * drift < tune.Still * tune.Still
			beside(into, other, ahead, across, clear, deep, halted, tune)
		elseif math.abs(across) - clear < tune.Margin and -space - 2 * deep < view.Gap then
			into.Rear = true
		end
	end
	into.Push = math.clamp(into.Push, -2, 2)
end

local function skirt(mind: Mind, read: Reading, view: View, way: number, now: number, seconds: number)
	mind.Pass, mind.PassUntil = way, now + seconds
	mind.Around, mind.AroundX, mind.AroundZ = read.Key, read.X, read.Z
	mind.AlongX, mind.AlongZ, mind.Berth, mind.Depth = view.HeadX, view.HeadZ, read.Clear, read.Deep
end

local function overtake(
	mind: Mind,
	read: Reading,
	view: View,
	patience: number,
	now: number,
	step: number,
	back: number,
	tune: Tuning
)
	local stopped = math.abs(view.Speed) < 2
	if mind.Pass ~= 0 then
		if read.Cap < 1 and stopped and now >= mind.BackUntil and not read.Rear then
			mind.BackUntil, mind.BackSteer = now + back, -mind.Pass * tune.Swing
			skirt(mind, read, view, mind.Pass, now, back + tune.Pass)
		end
	elseif (read.Halted or patience <= tune.Hurry) and (read.Gap >= tune.Room or read.Room > 0) then
		skirt(mind, read, view, read.Side, now, tune.Pass)
	else
		mind.Waited += step
		if mind.Waited >= patience then
			mind.Waited = 0
			skirt(mind, read, view, read.Side, now, back + tune.Pass)
			if stopped and not read.Rear then
				mind.BackUntil, mind.BackSteer = now + back, -read.Side * tune.Swing
			end
		end
	end
end

function Yield.Passing(mind: Mind, view: View, now: number): number
	local past = (mind.AroundX - view.X) * view.HeadX + (mind.AroundZ - view.Z) * view.HeadZ < -mind.Depth
	if now >= mind.PassUntil or past then
		mind.Pass = 0
	end
	return mind.Pass
end

function Yield.Decide(
	mind: Mind,
	read: Reading,
	view: View,
	patience: number,
	now: number,
	step: number,
	back: number,
	tune: Tuning
)
	if mind.Pass ~= 0 then
		if read.Seen then
			mind.AroundX, mind.AroundZ = read.SeenX, read.SeenZ
		else
			mind.Pass = 0
		end
	end
	local waits = patience == math.huge
	if read.Back then
		if not read.Rear then
			mind.BackUntil, mind.BackSteer = now + tune.Retreat, 0
		end
	elseif not waits and mind.Pass == 0 and read.Flank ~= 0 then
		skirt(mind, read, view, read.Flank, now, tune.Pass)
	elseif waits or not read.Still then
		mind.Waited = 0
	else
		overtake(mind, read, view, patience, now, step, back, tune)
	end
end

function Yield.Shift(
	mind: Mind,
	x: number,
	z: number,
	hx: number,
	hz: number,
	lane: number,
	tune: Tuning
): number
	if mind.Pass == 0 then
		return 0
	end
	local offset = (mind.AroundZ - z) * hx - (mind.AroundX - x) * hz
	local shift = offset + mind.Pass * (mind.Berth + tune.Margin) - lane
	return if mind.Pass < 0 then math.min(shift, 0) else math.max(shift, 0)
end

function Yield.Aim(mind: Mind, tune: Tuning): (number, number)
	local out = mind.Pass * (mind.Berth + tune.Margin)
	return mind.AroundX - mind.AlongZ * out + mind.AlongX * mind.Depth,
		mind.AroundZ + mind.AlongX * out + mind.AlongZ * mind.Depth
end

return Yield
