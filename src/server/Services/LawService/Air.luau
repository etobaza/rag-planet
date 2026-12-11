--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Law)
local Heat = require(ReplicatedStorage.Law.Heat)
local Kit = require(ReplicatedStorage.Law.Kit)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Sightline = require(script.Parent.Parent.Parent.Utils.Sightline)
local Gear = require(script.Parent.Gear)
local Motor = require(script.Parent.Motor)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Chopper = Types.Chopper

local Air = {}
local spec = Config.Air
local flat = Vector3.new(1, 0, 1)
local byBox: { [BasePart]: Chopper } = {}
local last: { [Player]: Vector3 } = {}
local boxes: { { number } } = {}
local shares = { 1, 0.7, 0.45, 0.2 }
local slack = 0.5

local function remove(context: Context, chopper: Chopper)
	local index = table.find(context.Choppers, chopper)
	if index then
		table.remove(context.Choppers, index)
	end
	byBox[chopper.Box] = nil
	chopper.Box:Destroy()
end

local function ceiling(at: Vector3): number
	table.clear(boxes)
	Sightline.Towers(at, spec.Margin, boxes)
	local top = 0
	for _, box in boxes do
		top = math.max(top, box[5])
	end
	return top
end

local function passable(at: Vector3, height: number): boolean
	local top = ceiling(at)
	return top == 0 or height >= top + spec.Clear - slack
end

local function orbit(center: Vector3, out: Vector3, height: number): Vector3
	local limit = math.max(Motor.Road + spec.Over, height) - spec.Clear
	for _, share in shares do
		local point = center + out * spec.Radius * share
		if ceiling(point) <= limit then
			return Vector3.new(point.X, height, point.Z)
		end
	end
	return Vector3.new(center.X, height, center.Z)
end

local function fly(chopper: Chopper, goal: Vector3, speed: number, dt: number): Vector3
	local at = chopper.At
	local height = at.Y
	local to = (goal - at) * flat
	local gap = to.Magnitude
	local floor = goal.Y
	local held = ceiling(at)
	if held > 0 then
		floor = math.max(floor, held + spec.Clear)
	end
	local moved = Vector3.zero
	local pace = math.min(speed, chopper.Pace + spec.Accel * dt, math.sqrt(2 * spec.Accel * gap) + spec.Drift)
	chopper.Pace = pace
	if gap > 0.05 then
		local step = to / gap * math.min(gap, pace * dt)
		local top = ceiling(at + step)
		if top == 0 or height >= top + spec.Clear - slack then
			moved = step
		else
			local x, z = Vector3.new(step.X, 0, 0), Vector3.new(0, 0, step.Z)
			local wide = math.abs(step.X) >= math.abs(step.Z)
			for _, slide in { if wide then x else z, if wide then z else x } do
				if slide.Magnitude > step.Magnitude * 0.25 and passable(at + slide, height) then
					moved = slide
					break
				end
			end
			if moved == Vector3.zero or top <= Motor.Road + spec.Over - spec.Clear then
				floor = math.max(floor, top + spec.Clear)
			end
			if moved == Vector3.zero then
				chopper.Pace = 0
			end
		end
	end
	local rise = math.clamp(floor - height, -spec.Sink * dt, spec.Climb * dt)
	chopper.At = at + moved + Vector3.yAxis * rise
	return moved
end

local function crossed(part: BasePart, from: Vector3, to: Vector3, pad: number): boolean
	local frame = part.CFrame
	local a, b = frame:PointToObjectSpace(from), frame:PointToObjectSpace(to)
	local half = part.Size / 2 + Vector3.one * pad
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local start, span, reach = (a :: any)[axis], (b :: any)[axis] - (a :: any)[axis], (half :: any)[axis]
		if math.abs(span) < 1e-4 then
			if math.abs(start) > reach then
				return false
			end
		else
			local near, far = (-reach - start) / span, (reach - start) / span
			if near > far then
				near, far = far, near
			end
			enter, leave = math.max(enter, near), math.min(leave, far)
			if enter > leave then
				return false
			end
		end
	end
	return true
end

local function crash(context: Context, chopper: Chopper, kind: string, by: Player?)
	if chopper.State == "Crash" then
		return
	end
	local part = chopper.Box
	local now = os.clock()
	local at = part.Position
	local drift = if kind == "Dive" then 38 elseif kind == "Fall" then 16 else 6
	local over = at + part.CFrame.LookVector * flat * drift
	local ground = Sightline.Ground(over, 400, now) or Vector3.new(over.X, Motor.Road, over.Z)
	local falls = spec.Falls
	local seconds = if kind == "Dive" then falls.Dive elseif kind == "Spin" then falls.Spin else falls.Fall
	chopper.State, chopper.Since, chopper.Sees = "Crash", now, false
	chopper.Land, chopper.LandAt, chopper.By = ground, now + seconds, by
	part:SetAttribute("Land", ground)
	part:SetAttribute("Until", workspace:GetServerTimeNow() + seconds)
	part:SetAttribute("Crash", kind)
	part:SetAttribute("State", "Crash")
	if by then
		context.Crime(by, "LawWreck", at, true)
	end
end

local function land(context: Context, chopper: Chopper)
	local combat = context.Services.CombatService
	local blast = spec.Blast
	combat.Hits.Explode(
		combat:Context(),
		chopper.Land + Vector3.yAxis * 2,
		blast[1],
		Body.Blast,
		blast[2],
		blast[3],
		chopper.By
	)
	remove(context, chopper)
end

local function zone(part: BasePart, point: Vector3, kind: number?): string
	if kind == Body.Blast then
		return "Hull"
	end
	local zones = spec.Zones
	local at = part.CFrame:PointToObjectSpace(point) + Kit.Helicopter.Center
	if at.Z < zones.Cockpit then
		return "Cockpit"
	elseif at.Z > zones.Tail then
		return "Tail"
	elseif at.Y > zones.Engine then
		return "Engine"
	end
	return "Hull"
end

function Air.Hit(
	context: Context,
	part: BasePart,
	point: Vector3,
	impulse: Vector3,
	amount: number,
	by: Player?,
	kind: number?
): boolean
	local chopper = byBox[part]
	if not chopper then
		return false
	end
	if chopper.State == "Crash" or amount <= 0 then
		return true
	end
	if by then
		context.Crime(by, "LawAssault", part.Position, true)
	end
	local where = zone(part, point, kind)
	local hull = amount
	if where == "Cockpit" then
		hull *= spec.Graze
		local open = chopper.Canopy <= 0
		chopper.Canopy -= amount
		if not open and chopper.Canopy <= 0 then
			part:SetAttribute("Canopy", false)
			local away = if impulse.Magnitude > 0.01 then -impulse.Unit else Vector3.yAxis
			context.Services.FxService:Emit(Wire.Break, point, away, Wire.Debris.Glass + 16)
		end
		chopper.Pilot -= if open then amount else amount * 0.5
		if chopper.Pilot <= 0 then
			part:SetAttribute("Pilot", false)
			crash(context, chopper, "Dive", by)
		end
	elseif where == "Tail" then
		hull *= spec.Graze
		chopper.Tail -= amount
		if chopper.Tail <= 0 then
			crash(context, chopper, "Spin", by)
		end
	elseif where == "Engine" then
		hull *= spec.Engine
	end
	chopper.Hull = math.max(0, chopper.Hull - hull)
	local share = chopper.Hull / spec.Hp
	part:SetAttribute("Breakable", chopper.Hull)
	part:SetAttribute("Stage", if share < 0.3 then 2 elseif share < 0.6 then 1 else 0)
	if chopper.Hull <= 0 then
		crash(context, chopper, "Fall", by)
	end
	return true
end

local function launch(context: Context, owner: Player?, target: Vector3, stars: number): Chopper?
	if #context.Choppers >= Config.AirLimit then
		return nil
	end
	local angle = context.Random:NextNumber(0, math.pi * 2)
	local away = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 520
	local start = Vector3.new(target.X, 0, target.Z) + away
	local height = math.max(Motor.Road + spec.Height, target.Y + spec.Above, ceiling(start) + spec.Clear)
	local paint = spec.Paints[math.clamp(stars, 1, #spec.Paints)]
	local part = Instance.new("Part")
	part.Name = "Helicopter"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	local size = Gear.Size("Helicopter")
	part.Size = Vector3.new(spec.Width, size.Y, size.Z)
	part.CFrame = CFrame.lookAlong(start + Vector3.yAxis * height, -away.Unit)
	part:SetAttribute("Model", "Helicopter")
	part:SetAttribute("Paint", Color3.fromRGB(paint[1], paint[2], paint[3]))
	part:SetAttribute("Air", true)
	part:SetAttribute("State", "Fly")
	part:SetAttribute("Target", if owner then owner.UserId else nil)
	part:SetAttribute("Breakable", spec.Hp)
	local chopper: Chopper = {
		Box = part,
		Owner = owner,
		Watch = if owner then nil else target,
		Sweep = nil,
		SpotAt = 0,
		Center = target * flat + away,
		At = part.Position,
		Pace = 0,
		Level = part.Position.Y,
		Angle = angle,
		Sees = false,
		SightAt = 0,
		State = "Fly",
		Since = os.clock(),
		Hull = spec.Hp,
		Canopy = spec.Canopy,
		Pilot = spec.Pilot,
		Tail = spec.Tail,
		Land = target,
		LandAt = 0,
		By = nil,
	}
	byBox[part] = chopper
	part.Parent = context.Folder
	table.insert(context.Choppers, chopper)
	return chopper
end

function Air.Send(context: Context, owner: Player): Chopper?
	local wanted = context.Wanted[owner]
	local target = wanted and (if wanted.Seen then wanted.At else wanted.Last or wanted.At)
	if not wanted or not target then
		return nil
	end
	return launch(context, owner, target, wanted.Heat.Stars)
end

function Air.Watch(context: Context, at: Vector3): Chopper?
	return launch(context, nil, at, 1)
end

function Air.Draft(context: Context, owner: Player, at: Vector3): boolean
	for _, chopper in context.Choppers do
		local watch = chopper.Watch
		if chopper.State == "Fly" and watch and ((watch - at) * flat).Magnitude < Config.Trouble.Divert then
			chopper.Owner, chopper.Watch, chopper.Sweep = owner, nil, nil
			chopper.Box:SetAttribute("Target", owner.UserId)
			return true
		end
	end
	return false
end

function Air.Leave(chopper: Chopper)
	if chopper.State == "Fly" then
		chopper.State, chopper.Since, chopper.Sees = "Leave", os.clock(), false
		chopper.Box:SetAttribute("State", "Leave")
	end
end

local function ram(context: Context)
	for player in last do
		if player.Parent ~= Players then
			last[player] = nil
		end
	end
	local rule = spec.Ram
	for _, player in Players:GetPlayers() do
		local at, velocity = context.Where(player)
		local before = last[player]
		if not at then
			last[player] = nil
			continue
		end
		last[player] = at
		if not before or velocity.Magnitude < rule.Speed or (at - before).Magnitude > rule.Skip then
			continue
		end
		for _, chopper in context.Choppers do
			local part = chopper.Box
			if chopper.State == "Crash" or not crossed(part, before, at, rule.Pad) then
				continue
			end
			local where = zone(part, at, nil)
			local away = if velocity.Magnitude > 0.1 then -velocity.Unit else Vector3.yAxis
			local fx = context.Services.FxService
			fx:Emit(Wire.Blast, part.Position, Vector3.yAxis, rule.Burst, nil)
			fx:Emit(Wire.Break, at, away, Wire.Debris.Glass + 24)
			chopper.Hull = 0
			part:SetAttribute("Breakable", 0)
			part:SetAttribute("Stage", 2)
			if where == "Cockpit" then
				part:SetAttribute("Canopy", false)
				part:SetAttribute("Pilot", false)
			end
			crash(
				context,
				chopper,
				if where == "Cockpit" then "Dive" elseif where == "Tail" then "Spin" else "Fall",
				player
			)
		end
	end
end

local function sweep(center: Vector3, since: number, now: number): Vector3
	local rule = spec.Search
	local index = (now - since) // rule.Lap % rule.Laps
	local angle = since * 2.4 + index * math.rad(rule.Turn)
	return center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (rule.Start + rule.Step * index)
end

local function bearing(context: Context, chopper: Chopper, now: number): (Vector3?, Vector3?, number, boolean)
	local owner = chopper.Owner
	local watch = chopper.Watch
	if not owner then
		if not watch then
			return nil, nil, 0, false
		end
		chopper.Sweep = chopper.Sweep or now
		return sweep(watch, chopper.Sweep :: number, now), nil, 0, true
	end
	local wanted = context.Wanted[owner]
	if not wanted or wanted.Heat.Stars == 0 then
		return nil, nil, 0, false
	end
	local live, known = wanted.At, wanted.Last or wanted.At
	if wanted.Seen and live then
		chopper.Sweep = nil
		return live, live, Config.SightAir, false
	elseif not known then
		return nil, nil, 0, false
	elseif wanted.Heat.Search ~= Heat.Search then
		return known, live, Config.SightAir, true
	end
	chopper.Sweep = chopper.Sweep or now
	return sweep(known, chopper.Sweep :: number, now), live, spec.Search.Sight, true
end

function Air.Step(context: Context, now: number, dt: number)
	if #context.Choppers == 0 then
		table.clear(last)
		return
	end
	ram(context)
	for index = #context.Choppers, 1, -1 do
		local chopper = context.Choppers[index]
		local part = chopper.Box
		local state = chopper.State
		if state == "Crash" then
			if now >= chopper.LandAt then
				land(context, chopper)
			end
			continue
		elseif state == "Leave" then
			local out = Vector3.new(math.cos(chopper.Angle), 0, math.sin(chopper.Angle))
			local at = chopper.At
			local moved = fly(chopper, at + out * 400 + Vector3.yAxis * spec.Speed * 0.25, spec.Speed, dt)
			part.CFrame = CFrame.lookAlong(chopper.At, if moved.Magnitude > 0.01 then moved.Unit else out)
			if now - chopper.Since > 7 then
				remove(context, chopper)
			end
			continue
		end
		local target, live, sight, spotting = bearing(context, chopper, now)
		if not target then
			Air.Leave(chopper)
			continue
		end
		local to = (target - chopper.Center) * flat
		if to.Magnitude > 0.5 then
			local reach = ((target - chopper.At) * flat).Magnitude
			local follow = math.clamp((reach - spec.Radius) * spec.Catch, spec.Follow, spec.Speed)
			chopper.Center += to.Unit * math.min(to.Magnitude, follow * dt)
		end
		local level = if chopper.Watch
			then Motor.Road + spec.Watch.Height
			else math.max(Motor.Road + spec.Height, target.Y + spec.Above)
		chopper.Level += math.clamp(level - chopper.Level, -spec.Lift * dt, spec.Lift * dt)
		chopper.Angle = (chopper.Angle + spec.Turn * dt) % (math.pi * 2)
		local out = Vector3.new(math.cos(chopper.Angle), 0, math.sin(chopper.Angle))
		local goal = orbit(chopper.Center, out, chopper.Level)
		local moved = fly(chopper, goal, spec.Speed, dt)
		local position = chopper.At
		local far = ((goal - position) * flat).Magnitude > spec.Radius * 0.5
		part.CFrame = CFrame.lookAlong(
			position,
			if far and moved.Magnitude > 0.01 then moved.Unit else Vector3.new(-out.Z, 0, out.X)
		)
		if now >= chopper.SightAt then
			chopper.SightAt = now + 0.5
			chopper.Sees = live ~= nil
				and (live - position).Magnitude <= sight
				and Sightline.Clear(position, live, now)
		end
		if now >= chopper.SpotAt then
			chopper.SpotAt = now + spec.Spot
			local center = chopper.Center
			part:SetAttribute(
				"Spot",
				if spotting then Vector3.new(center.X, target.Y - 2.5, center.Z) else nil
			)
		end
	end
end

function Air.Has(context: Context, owner: Player): boolean
	for _, chopper in context.Choppers do
		if chopper.Owner == owner and chopper.State == "Fly" then
			return true
		end
	end
	return false
end

function Air.Sees(context: Context, owner: Player): boolean
	for _, chopper in context.Choppers do
		if chopper.Owner == owner and chopper.Sees then
			return true
		end
	end
	return false
end

function Air.Clear(context: Context)
	for index = #context.Choppers, 1, -1 do
		remove(context, context.Choppers[index])
	end
end

return Air
