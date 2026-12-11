--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Planet = require(ReplicatedStorage.Config.Planet)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)
local Shield = require(ReplicatedStorage.Law.Shield)
local Tactics = require(ReplicatedStorage.Law.Tactics)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Roads = require(ReplicatedStorage.World.Roads)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Brain = require(script.Parent.Brain)
local Hazards = require(script.Parent.Hazards)
local Move = require(script.Parent.Move)
local Speech = require(script.Parent.Speech)
local Sightline = require(script.Parent.Parent.Parent.Utils.Sightline)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

export type Host = {
	Where: (player: Player) -> (Vector3?, Vector3, number),
	Harm: (model: Model, player: Player, unit: Config.Unit, origin: Vector3, hit: boolean) -> (),
	Rocket: (model: Model, origin: Vector3, at: Vector3) -> (),
}
export type Order = {
	Target: Player?,
	Prey: Model?,
	Point: Vector3?,
	Last: Vector3?,
	Board: boolean,
	Blind: boolean,
	Hold: boolean,
	Stroll: boolean,
	Close: number?,
	Seen: number,
	Arrived: boolean,
	Host: Host,
	Pose: string?,
	Face: Vector3?,
	Cover: boolean,
	Bank: Vector3?,
}
type Team = {
	Members: { Npc },
	Fresh: { Npc },
	Spots: { Vector3 },
	Posts: { Vector3 },
	Threat: Vector3,
	Base: Vector3,
	Lead: Npc?,
	Sum: number,
}

local Law = {}
local random = Random.new()
local tune = Config.Tactics
local firing: { Npc } = {}
local units: { Npc } = {}
local teams: { [string]: Team } = {}
local musterAt, searchAt = 0, 0
local boxes: { Tactics.Box } = {}
local plots: { { number } } = {}
local nooks: { Vector3 } = {}
local scores: { number } = {}
local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell)
local scale = Planet.SurfaceScale
local physical: { [string]: boolean } = { Down = true, Dead = true, Held = true, Frozen = true }
local reactions: { [string]: boolean } =
	{ Hold = true, Dazed = true, Hop = true, Stumble = true, Kneel = true }
local swings = { "Hook", "Haymaker" }
local flat = Vector3.new(1, 0, 1)
local spans = table.freeze({ 7, 14, 22, 32, 44, 58 })

local function usable(npc: Npc): boolean
	local body = npc.Body
	return npc.Rig.Model.Parent ~= nil
		and not physical[npc.Mode]
		and npc.Mode ~= "Crawl"
		and body.Alive
		and body.Conscious
		and body.Shocked <= 0
		and not body.Limbs.RightArm.Severed
end

local function quarry(world: World, law: Types.Law): (Vector3?, Vector3, number, BasePart?, number)
	local order: Order = law.Order
	local player = order.Target
	if player then
		if player.Parent ~= Players then
			return nil, Vector3.zero, 0, nil, 0
		end
		local position, velocity, mode = order.Host.Where(player)
		return position, velocity, mode, nil, player.UserId
	end
	local prey = order.Prey
	local other = prey and world.ByModel[prey]
	if other and other.Body.Alive and not physical[other.Mode] then
		local torso = Ragdoll.Torso(other.Rig)
		return torso.Position, torso.AssemblyLinearVelocity, 0, torso, -other.Id
	end
	return nil, Vector3.zero, 0, nil, 0
end

local function say(world: World, npc: Npc, law: Types.Law, key: string, now: number, gap: number)
	if key ~= "" and now - law.SaidAt >= gap then
		law.SaidAt = now
		Speech.Say(world, npc, key, now, true)
	end
end

local function enter(world: World, npc: Npc, mode: string, now: number)
	if npc.State ~= "Law" or npc.Mode ~= mode then
		Brain.Enter(world, npc, "Law", mode, now, nil, nil)
	end
end

local function shook(law: Types.Law): boolean
	local unit: Config.Unit = law.Unit
	return law.Hp < unit.Hp * tune.Hurt and (law.Role == "Line" or law.Role == "Support")
end

local function jam(law: Types.Law, now: number)
	if law.Jam == 0 then
		law.Jam = now
	end
end

local function muster(world: World)
	debug.profilebegin("Law Muster")
	for _, team in teams do
		table.clear(team.Fresh)
	end
	for index = #units, 1, -1 do
		local npc = units[index]
		local law = npc.Law
		if not law or npc.Rig.Model.Parent == nil then
			units[index] = units[#units]
			units[#units] = nil
			continue
		end
		law.Team = nil
		local order: Order = law.Order
		if order.Board or not usable(npc) then
			continue
		end
		local goal, _, _, _, id = quarry(world, law)
		if not goal then
			continue
		end
		local unit: Config.Unit = law.Unit
		local key = `{unit.Faction}{id}`
		local team = teams[key]
		if not team then
			team = {
				Members = {},
				Fresh = {},
				Spots = {},
				Posts = {},
				Threat = goal,
				Base = Vector3.xAxis,
				Lead = nil,
				Sum = 0,
			}
			teams[key] = team
		end
		team.Threat = goal
		table.insert(team.Fresh, npc)
		law.Team = team
	end
	for key, team in teams do
		local fresh = team.Fresh
		local count = #fresh
		if count == 0 then
			teams[key] = nil
			continue
		end
		local sum, middle = 0, Vector3.zero
		table.clear(team.Spots)
		for index, npc in fresh do
			local spot = npc.Rig.Root.Position
			sum += npc.Id * (npc.Id + 7)
			middle += spot
			team.Spots[index] = spot
		end
		local away = (middle / count - team.Threat) * flat
		if away.Magnitude > 1 and away.Unit:Dot(team.Base) < 0.94 then
			team.Base = away.Unit
		end
		if sum ~= team.Sum or count ~= #team.Members then
			team.Sum = sum
			local order = Tactics.Order(team.Threat, team.Base, team.Spots)
			table.clear(team.Members)
			for index, pick in order do
				team.Members[index] = fresh[pick]
			end
		end
		team.Lead = nil
		table.clear(team.Posts)
		for index, npc in team.Members do
			local law = npc.Law :: Types.Law
			local unit: Config.Unit = law.Unit
			local spot = npc.Rig.Root.Position
			law.Index = index
			team.Spots[index] = spot
			team.Posts[index] = law.Post or spot
			if unit.Shield and law.Role == "Point" and not team.Lead then
				team.Lead = npc
			end
		end
	end
	debug.profileend()
end

local function plan(law: Types.Law, at: Vector3, goal: Vector3, now: number)
	law.RouteAt, law.RouteGoal, law.Leg = now + 3, goal, 1
	local points = Pursuit.Route(map, at.X / scale, at.Z / scale, goal.X / scale, goal.Z / scale, 200)
	if not points or #points < 4 then
		law.Route = nil
		return
	end
	local route: { Vector3 } = table.create(#points // 2 + 1)
	for index = 1, #points, 2 do
		table.insert(route, Vector3.new(points[index] * scale, at.Y, points[index + 1] * scale))
	end
	table.insert(route, goal)
	if Move.Distance(at, route[2]) < Move.Distance(route[1], route[2]) then
		law.Leg = 2
	end
	law.Route = route
end

local function fits(
	at: Vector3,
	heading: Vector3,
	reach: number,
	lift: number,
	now: number
): (boolean, boolean)
	local origin = at + Vector3.yAxis * lift - heading * 1.2
	return Sightline.Fits(origin, origin + heading * (reach + 1.2), 1.2, now)
end

local function around(law: Types.Law, at: Vector3, target: Vector3, forward: Vector3, now: number): Vector3?
	local across = Vector3.new(-forward.Z, 0, forward.X)
	for _, span in spans do
		for flip = 1, -1, -2 do
			local heading = (across * (flip * law.Side) - forward * 0.3).Unit
			local point = at + heading * span
			local onward = (target - point) * flat
			if
				onward.Magnitude > 1
				and fits(at, heading, span, -0.7, now)
				and fits(point, onward.Unit, math.min(onward.Magnitude, 12), -0.7, now)
			then
				law.Side *= flip
				return point
			end
		end
	end
	return nil
end

local function steer(npc: Npc, law: Types.Law, at: Vector3, target: Vector3, now: number): Vector3
	local way = (target - at) * flat
	local length = way.Magnitude
	if length < 3 then
		return target
	end
	local detour = law.Detour
	local held = detour ~= nil and now < law.DetourAt and Move.Distance(at, detour) > 2.5
	if Site.Inside(at, 0) then
		if held and detour then
			return detour
		elseif npc.Stuck == 0 then
			law.Detour = nil
			return target
		end
	end
	local forward = way / length
	local open, car = fits(at, forward, math.min(length, 10), -0.7, now)
	if open then
		law.Detour = nil
		return target
	end
	local vault = Config.Vault
	if not car and fits(at, forward, vault.Reach, vault.Lift, now) then
		law.Detour = nil
		if now >= law.VaultAt and fits(at, forward, 3, -0.7, now) == false then
			law.VaultAt = now + vault.Gap
			npc.Rig.Humanoid.Jump = true
			npc.Air = -2
		end
		return target
	end
	if held and detour then
		return detour
	end
	local point = around(law, at, target, forward, now)
	if point then
		law.Detour, law.DetourAt = point, now + Move.Distance(at, point) / law.Unit.Speed + 1
		return point
	end
	law.Detour = nil
	return target
end

local function go(npc: Npc, law: Types.Law, goal: Vector3, speed: number, now: number): boolean
	local at = npc.Rig.Root.Position
	if Site.Inside(at, 0) and Site.Inside(goal, 0) then
		law.Route = nil
		return Move.To(npc, steer(npc, law, at, goal, now), speed, now)
	end
	if Move.Distance(at, goal) < Config.Direct then
		law.Route = nil
		return Move.To(npc, steer(npc, law, at, goal, now), speed, now)
	end
	if not law.Route or now >= law.RouteAt or (law.RouteGoal - goal).Magnitude > 40 then
		plan(law, at, goal, now)
	end
	local route = law.Route
	if not route then
		return Move.To(npc, steer(npc, law, at, goal, now), speed, now)
	end
	local point = route[law.Leg]
	while point and law.Leg < #route and Move.Distance(at, point) < 7 do
		law.Leg += 1
		point = route[law.Leg]
	end
	if Move.To(npc, steer(npc, law, at, point or goal, now), speed, now) then
		return true
	end
	law.RouteAt = 0
	return false
end

local function walk(world: World, npc: Npc, law: Types.Law, at: Vector3, point: Vector3, now: number): boolean
	local hazard = Hazards.Charge(world, point, tune.Scatter)
	local target = if hazard then Tactics.Away(point, hazard, tune.Flee, Vector3.xAxis) else point
	law.Route = nil
	return Move.To(npc, steer(npc, law, at, target, now), law.Unit.Speed, now)
end

local function slot(spot: Vector3, heading: Vector3, reach: number): Vector3
	for step = 0, 2 do
		local point = spot + heading * reach * (1 - step * 0.25)
		if not Sightline.Inside(point) then
			return point
		end
	end
	return spot + heading * reach * 0.25
end

local function shelter(
	law: Types.Law,
	team: Team,
	at: Vector3,
	spot: Vector3,
	goal: Vector3,
	heading: Vector3,
	reach: number,
	now: number
): (Vector3, Vector3?)
	local cover = tune.Cover
	local unit: Config.Unit = law.Unit
	local open = slot(spot, heading, reach)
	table.clear(boxes)
	table.clear(plots)
	table.clear(nooks)
	table.clear(scores)
	for _, car in Sightline.Cars(now) do
		local frame, size = car.Frame, car.Size
		local middle = frame.Position
		local right, look = frame.RightVector * flat, frame.LookVector * flat
		if
			car.Speed < cover.Still
			and size.X >= cover.Width
			and right.Magnitude > 0.7
			and look.Magnitude > 0.7
			and math.abs(middle.Y - at.Y) < 8
			and Move.Distance(middle, at) < cover.Reach + size.Z / 2
			and Move.Distance(middle, spot) > size.Z / 2 + 6
		then
			table.insert(boxes, {
				Center = middle,
				Right = right.Unit,
				Look = look.Unit,
				HalfX = size.X / 2,
				HalfZ = size.Z / 2,
			})
		end
	end
	Sightline.Towers(at, cover.Reach, plots)
	for _, plot in plots do
		if plot[5] > at.Y then
			table.insert(boxes, {
				Center = Vector3.new((plot[1] + plot[2]) / 2, at.Y, (plot[3] + plot[4]) / 2),
				Right = Vector3.xAxis,
				Look = Vector3.zAxis,
				HalfX = (plot[2] - plot[1]) / 2,
				HalfZ = (plot[4] - plot[3]) / 2,
			})
		end
	end
	for _, box in boxes do
		Tactics.Faces(box, spot, at.Y, nooks)
	end
	local bonus = if shook(law) then tune.Weights.Shaken else 0
	for index = 1, #nooks, 2 do
		local hide, peek = nooks[index], nooks[index + 1]
		local score = -math.huge
		if
			Move.Distance(hide, at) <= cover.Reach
			and Move.Distance(peek, spot) <= unit.Range
			and not Sightline.Inside(hide)
			and not Sightline.Inside(peek)
		then
			score = Tactics.Score(hide, at, spot, reach, heading, team.Posts, law.Index, true) + bonus
		end
		scores[(index + 1) // 2] = score
	end
	local bare = Tactics.Score(open, at, spot, reach, heading, team.Posts, law.Index, false)
	local lift = Vector3.yAxis * tune.Eye
	for _ = 1, cover.Tries do
		local best, top = 0, bare
		for index, score in scores do
			if score > top then
				best, top = index, score
			end
		end
		if best == 0 then
			break
		end
		scores[best] = -math.huge
		local hide, peek = nooks[best * 2 - 1], nooks[best * 2]
		if Sightline.Clear(hide + lift, goal, now) then
			return hide, nil
		elseif Sightline.Clear(peek + lift, goal, now) then
			return peek, hide
		end
	end
	return open, nil
end

local function probe(
	law: Types.Law,
	team: Team,
	spot: Vector3,
	goal: Vector3,
	reach: number,
	now: number
): Vector3?
	local bearing = Tactics.Bearing(law.Index, #team.Members)
	local lift = Vector3.yAxis * tune.Eye
	for try = 1, #tune.Probe.Turns * #tune.Probe.Rings do
		local point = Tactics.Probe(spot, team.Base, bearing, reach, spot.Y, try)
		if not Sightline.Inside(point) and Sightline.Clear(point + lift, goal, now) then
			return point
		end
	end
	return nil
end

local function station(
	npc: Npc,
	law: Types.Law,
	team: Team,
	spot: Vector3,
	goal: Vector3,
	bare: boolean,
	now: number
): Vector3?
	if now < law.PushUntil then
		return nil
	end
	local unit: Config.Unit = law.Unit
	local reach = math.min(law.Reach + tune.Backoff, unit.Range * 0.9)
	if not shook(law) then
		reach = law.Reach
		if law.Role == "Line" then
			reach = math.min(reach, math.max(Move.Distance(npc.Rig.Root.Position, spot), tune.Near))
		end
	end
	local stuck = (law.Blocked ~= 0 and now - law.Blocked > tune.Reposition)
		or (law.Jam ~= 0 and now - law.Jam > tune.Reposition)
	local post = law.Post
	local stale = post == nil or now >= law.PostAt or (law.PostFor - spot).Magnitude > tune.Drift
	if not stale and not stuck then
		return post
	end
	local heading = Tactics.Turn(team.Base, Tactics.Bearing(law.Index, #team.Members))
	local hide: Vector3? = nil
	if bare and not stuck then
		post = slot(spot, heading, reach)
	elseif now < searchAt then
		return post
	elseif stuck then
		searchAt = now + tune.Cover.Gap
		post = probe(law, team, spot, goal, reach, now)
	else
		searchAt = now + tune.Cover.Gap
		post, hide = shelter(law, team, npc.Rig.Root.Position, spot, goal, heading, reach, now)
	end
	law.Blocked, law.Jam = 0, 0
	law.Post, law.Hide, law.PostFor = post, hide, spot
	law.PostAt = now + random:NextNumber(tune.Hold[1], tune.Hold[2])
	if post then
		team.Posts[law.Index] = post
	else
		law.PushUntil = now + tune.Push
	end
	return post
end

local function sweep(npc: Npc, law: Types.Law, at: Vector3, now: number): boolean
	local order: Order = law.Order
	local center = order.Last or order.Point or law.Last
	if not center then
		return false
	end
	local point = law.Sweep
	if not point or now >= law.LapAt or Move.Distance(at, point) < 5 then
		local team: Team? = law.Team
		if point then
			law.Lap += 1
		end
		law.LapAt = now + tune.Sweep.Seconds
		local middle = Vector3.new(center.X, at.Y, center.Z)
		local found = Tactics.Sweep(
			middle,
			if team then team.Base else Vector3.xAxis,
			law.Index,
			if team then #team.Members else 1,
			law.Lap
		)
		for _, car in Sightline.Cars(now) do
			local body = car.Frame.Position
			local beyond = (body - at) * flat
			if
				car.Size.X >= tune.Cover.Width
				and beyond.Magnitude > 1
				and Move.Distance(body, found) < tune.Sweep.Snap
			then
				local far = body + beyond.Unit * (car.Size.Z / 2 + 3)
				found = Vector3.new(far.X, at.Y, far.Z)
				break
			end
		end
		if Sightline.Inside(found) then
			found = middle
		end
		law.Sweep = found
		return go(npc, law, found, law.Unit.Speed, now)
	end
	return go(npc, law, point, law.Unit.Speed, now)
end

local function aim(world: World, npc: Npc, law: Types.Law, id: number, now: number)
	if (npc.Attrs.Aim or 0) == id then
		return
	end
	if id ~= 0 and (npc.Attrs.Aim or 0) == 0 then
		law.AimAt = now
	end
	world.Set(npc, "Aim", if id == 0 then nil else id)
end

local function rest(world: World, npc: Npc, law: Types.Law, now: number)
	law.Burst = 0
	aim(world, npc, law, 0, now)
	world.Set(npc, "Look", 0)
end

local function line(npc: Npc, law: Types.Law, goal: Vector3, now: number): (boolean, Vector3, Vector3)
	local at = npc.Rig.Root.Position
	local lift = Vector3.yAxis * tune.Muzzle
	local from = at + lift
	local team: Team? = law.Team
	if team and Tactics.Masked(from, goal, team.Spots, law.Index, tune.Mask) then
		return false, from, from
	end
	local clear, stop = Sightline.Shot(from, goal + lift, now)
	if not clear and (stop - goal - lift).Magnitude >= tune.Sight.Slack then
		return false, from, stop
	end
	local veil = law.Veil
	if veil and now < law.VeilUntil then
		return false, from, veil
	end
	return true, from, stop
end

local function shoot(world: World, npc: Npc, law: Types.Law, now: number): boolean
	local goal, velocity, mode, part = quarry(world, law)
	local rig = npc.Rig
	local hand = rig.Parts.RightHand
	if not goal or not hand or not law.Sight then
		return false
	end
	local unit: Config.Unit, tool, order: Order = law.Unit, law.Tool, law.Order
	local origin = hand.Position + rig.Root.CFrame.LookVector * 1.4 + Vector3.yAxis * 0.2
	local offset = goal - origin
	local gap = offset.Magnitude
	if gap > unit.Range * 1.15 or gap < 0.5 or order.Hold then
		return false
	end
	local open, from, stop = line(npc, law, goal, now)
	local blocked = not open
	if open then
		law.Jam = 0
	else
		jam(law, now)
		local short = if unit.Blast > 0 then Config.Rocket.Radius + 6 else 3
		if (stop - from).Magnitude < short then
			return false
		end
	end
	local chance = Tactics.Chance(unit.Accuracy, gap, unit.Range, velocity.Magnitude, mode, now - law.AimAt)
	local hit = not blocked and random:NextNumber() < chance
	local point = goal
	if blocked then
		point = stop
	elseif unit.Blast > 0 then
		point = goal + velocity * Config.Rocket.Lead * math.min(1, gap / Config.Rocket.Speed)
	elseif not hit then
		local side = offset:Cross(Vector3.yAxis)
		side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
		local sign = if random:NextNumber() < 0.5 then -1 else 1
		point = goal + side * sign * random:NextNumber(2.5, 6) + Vector3.yAxis * random:NextNumber(-1, 3)
	end
	local direction = (point - origin).Unit
	world.Set(npc, "Shots", (npc.Attrs.Shots or 0) % 250 + 1)
	local fx = world.Services.FxService
	if unit.Blast > 0 then
		order.Host.Rocket(rig.Model, origin, point)
		return not blocked
	elseif unit.Stuns then
		fx:Emit(Wire.Zap, point, direction, 1)
	elseif tool then
		fx:Emit(Wire.Shot, origin, direction, tool.Id)
	end
	if blocked then
		fx:Emit(Wire.Spark, stop, -direction, 3)
		return false
	end
	local target = order.Target
	if target then
		order.Host.Harm(rig.Model, target, unit, origin, hit)
	elseif hit and part and tool then
		local victim = part.Parent
		if victim and victim:IsA("Model") and Shield.Blocks(victim, part, direction) then
			fx:Emit(Wire.Spark, part.Position, -direction, 3)
		else
			world.Services.NpcService:Hit(
				part,
				tool.Kind,
				tool.Damage,
				part.Position,
				direction * tool.Impulse * 0.5,
				nil
			)
		end
	end
	return true
end

local function swing(world: World, npc: Npc, law: Types.Law, now: number)
	law.RestAt = now + Config.Melee.Rest * random:NextNumber(0.9, 1.3)
	world.Act(npc, swings[random:NextInteger(1, #swings)])
	local order: Order = law.Order
	task.delay(0.28, function()
		if npc.Law ~= law or not usable(npc) then
			return
		end
		local goal, _, _, part = quarry(world, law)
		local origin = npc.Rig.Root.Position
		if not goal or Move.Distance(origin, goal) > Config.Melee.Reach + 1.5 then
			return
		end
		local target, tool = order.Target, law.Tool
		if target then
			order.Host.Harm(npc.Rig.Model, target, law.Unit, origin, true)
		elseif part and tool then
			local away = (part.Position - origin) * flat
			local direction = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			world.Services.NpcService:Hit(
				part,
				tool.Kind,
				tool.Damage,
				part.Position,
				direction * tool.Impulse * 0.3,
				nil
			)
		end
	end)
end

local function idle(world: World, npc: Npc, law: Types.Law, at: Vector3, now: number)
	local order: Order = law.Order
	local unit: Config.Unit = law.Unit
	rest(world, npc, law, now)
	law.Sight = false
	law.Post, law.Hide, law.Sweep = nil, nil, nil
	local point = order.Point
	if order.Board then
		if not point or Move.Distance(at, point) < 7 then
			order.Arrived = true
			Move.Stop(npc)
			enter(world, npc, "Guard", now)
		else
			go(npc, law, point, unit.Speed, now)
			enter(world, npc, "Chase", now)
		end
	elseif point and Move.Distance(at, point) > 9 then
		local speed = if order.Stroll then NpcConfig.WalkSpeed * 1.25 else unit.Speed
		go(npc, law, point, speed, now)
		enter(world, npc, if order.Stroll then "Wander" else "Chase", now)
	elseif order.Face then
		law.Pace = nil
		Move.Stop(npc)
		enter(world, npc, "Guard", now)
		Move.Face(npc, at + order.Face * 10)
		Brain.Pose(world, npc, order.Pose)
	else
		Brain.Pose(world, npc, nil)
		local kept = point or law.Home
		local home = if kept and Move.Distance(at, kept) <= 30 then kept else at
		law.Home = home
		if now >= law.PaceAt then
			law.PaceAt = now + random:NextNumber(4, 8)
			local turn = random:NextNumber(0, math.pi * 2)
			local pace = home + Vector3.new(math.cos(turn), 0, math.sin(turn)) * random:NextNumber(5, 12)
			law.Pace = if Sightline.Inside(pace) then nil else pace
		end
		local pace = law.Pace
		if pace and Move.Distance(at, pace) > 3 and go(npc, law, pace, NpcConfig.WalkSpeed * 1.25, now) then
			enter(world, npc, "Wander", now)
		else
			law.Pace = nil
			Move.Stop(npc)
			enter(world, npc, "Guard", now)
		end
	end
end

local function hold(
	world: World,
	npc: Npc,
	law: Types.Law,
	team: Team,
	goal: Vector3,
	mode: number,
	ducked: boolean,
	now: number
): boolean
	local unit: Config.Unit = law.Unit
	local at = npc.Rig.Root.Position
	local spot = Vector3.new(goal.X, at.Y, goal.Z)
	local seen = law.Sight
	local moving = false
	local stand = station(npc, law, team, spot, goal, mode ~= 0, now)
	if not stand then
		if Move.Distance(at, spot) > law.Reach * 0.5 then
			moving = go(npc, law, spot, unit.Speed, now)
		end
	else
		local nook = law.Hide
		local target = if nook and ducked then nook else stand
		local far = Move.Distance(at, target)
		local free = far <= tune.Short
			or not seen
			or (goal - at).Magnitude > unit.Range * 1.1
			or Tactics.Moves(law.Index, #team.Members, now, tune.Bound)
		if far > 1.8 and free then
			moving = walk(world, npc, law, at, target, now)
			if not moving or npc.Stuck > 1 then
				law.Post, law.Hide, law.PushUntil = nil, nil, now + tune.Push
			end
		end
	end
	if moving or ducked or seen then
		law.Blocked = 0
	elseif law.Blocked == 0 then
		law.Blocked = now
	end
	return moving
end

local function close(world: World, npc: Npc, law: Types.Law, spot: Vector3, now: number): boolean
	local order: Order = law.Order
	local at = npc.Rig.Root.Position
	local away = (spot - at) * flat
	local span = away.Magnitude
	if not order.Hold and law.Role ~= "Line" and law.Role ~= "Support" then
		if law.Burst > 0 then
			law.PushUntil = 0
		elseif law.Jam ~= 0 and now - law.Jam > tune.Reposition then
			law.Jam, law.PushUntil = 0, now + tune.Push
		end
		if now < law.PushUntil and span > 1 then
			local toward = away / span
			local side = Vector3.new(-toward.Z, 0, toward.X) * law.Side
			local point = at + side * tune.Space + toward * math.clamp(span - tune.Near, 0, tune.Space)
			if walk(world, npc, law, at, point, now) then
				return true
			end
			law.Side = -law.Side
			return false
		end
	end
	if law.Role == "Point" and not order.Hold then
		return span > tune.Point + 1 and walk(world, npc, law, at, spot - away / span * tune.Point, now)
	end
	local team: Team? = law.Team
	local reach = order.Close or law.Reach
	local lead = if team and not order.Hold then team.Lead else nil
	local front = if lead
			and lead ~= npc
			and lead.Stuck == 0
			and usable(lead)
		then lead.Rig.Root.Position
		else nil
	if front and span > tune.Stack.Break and Move.Distance(front, spot) < span then
		local point = Tactics.Stack(front, spot, law.Index, at.Y)
		return Move.Distance(at, point) > 2 and walk(world, npc, law, at, point, now)
	elseif span > reach then
		local side = Vector3.new(-away.Z, 0, away.X) / span
		local fan = math.min(1, span / (reach * 2))
		return walk(world, npc, law, at, spot + side * law.Slot * fan, now)
	end
	return false
end

local function advance(
	world: World,
	npc: Npc,
	law: Types.Law,
	goal: Vector3,
	mode: number,
	ducked: boolean,
	now: number
): (boolean, boolean)
	local order: Order = law.Order
	local unit: Config.Unit = law.Unit
	local at = npc.Rig.Root.Position
	local spot = Vector3.new(goal.X, at.Y, goal.Z)
	local seen = law.Sight
	local team: Team? = law.Team
	local role = law.Role
	local bank = order.Bank
	if bank then
		local stand = Vector3.new(bank.X, at.Y, bank.Z)
		return Move.Distance(at, stand) > 3 and go(npc, law, stand, unit.Speed, now), false
	elseif order.Blind and not seen then
		law.Post, law.Hide = nil, nil
		local voice = Config.Voices[unit.Faction]
		if voice then
			say(world, npc, law, voice.Lost, now, 12)
		end
		return sweep(npc, law, at, now), false
	elseif now - order.Seen >= tune.Lost then
		law.Post, law.Hide = nil, nil
	elseif team and not order.Hold and (role == "Line" or role == "Support") then
		local moving = hold(world, npc, law, team, goal, mode, ducked, now)
		return moving, moving
	elseif seen then
		return close(world, npc, law, spot, now), false
	end
	return Move.Distance(at, spot) > 6 and go(npc, law, spot, unit.Speed, now), false
end

local function engage(world: World, npc: Npc, law: Types.Law, goal: Vector3, quiet: boolean, now: number)
	local unit: Config.Unit = law.Unit
	if unit.Melee then
		if Move.Distance(npc.Rig.Root.Position, goal) <= Config.Melee.Reach then
			swing(world, npc, law, now)
		end
	elseif law.Burst > 0 or quiet then
		return
	elseif not line(npc, law, goal, now) then
		law.RestAt = now + 0.3
		jam(law, now)
	else
		law.Jam = 0
		law.Burst = random:NextInteger(unit.Burst[1], unit.Burst[2])
		law.ShotAt = math.max(now + 0.1, law.AimAt + Config.Aim.Hold)
		if not table.find(firing, npc) then
			table.insert(firing, npc)
		end
		local voice = Config.Voices[unit.Faction]
		if voice and random:NextNumber() < 0.25 then
			say(world, npc, law, voice.Fire, now, 8)
		end
	end
end

local function look(npc: Npc, law: Types.Law, goal: Vector3, mode: number, now: number)
	law.SightAt = now + Config.SightGap * random:NextNumber(0.8, 1.3)
	local at = npc.Rig.Root.Position
	local head = npc.Rig.Parts.Head
	local eye = if head then head.Position else at + Vector3.yAxis * 2
	local post = law.Post
	if post and law.Hide and Move.Distance(at, post) > 2 then
		eye = post + Vector3.yAxis * tune.Eye
	end
	local limit = if mode == 2 then Config.SightAir else Config.Sight
	law.Sight = (goal - eye).Magnitude <= limit and Sightline.Clear(eye, goal, now)
end

local function think(world: World, npc: Npc, now: number)
	local law = npc.Law :: Types.Law
	local order: Order = law.Order
	local unit: Config.Unit = law.Unit
	local rig = npc.Rig
	local at = rig.Root.Position
	if reactions[npc.State] and now < math.min(npc.Until, npc.Since + Config.Flinch) then
		return
	end
	local goal, _, mode, _, id = quarry(world, law)
	if order.Board or not goal then
		idle(world, npc, law, at, now)
		return
	end
	local hazard = Hazards.Charge(world, at, tune.Scatter)
	if hazard then
		rest(world, npc, law, now)
		law.Post, law.Hide = nil, nil
		local point = Tactics.Away(at, hazard, tune.Flee, -rig.Root.CFrame.LookVector)
		Move.To(npc, steer(npc, law, at, point, now), unit.Speed, now)
		enter(world, npc, "Chase", now)
		return
	end
	if law.Hp < law.Felt and law.Hide then
		law.DuckUntil = math.max(law.DuckUntil, now + tune.Cover.Keep[1])
	end
	law.Felt = law.Hp
	local ducked = law.Hide ~= nil and now < law.DuckUntil
	if now >= law.SightAt then
		look(npc, law, goal, mode, now)
	end
	local seen = law.Sight
	if seen then
		local voice = Config.Voices[unit.Faction]
		if now - order.Seen > 5 and voice then
			say(world, npc, law, voice.Spot, now, 5)
		end
		order.Seen, law.Last = now, goal
		law.Sweep, law.Lap = nil, 0
	end
	local moving, quiet = advance(world, npc, law, goal, mode, ducked, now)
	local gap = (goal - at).Magnitude
	local ready = seen and gap <= unit.Range * 1.2 and not order.Hold and not ducked and usable(npc)
	local cover = seen and order.Hold and order.Cover and usable(npc)
	aim(world, npc, law, if ready or cover then id else 0, now)
	world.Set(npc, "Look", if seen then id else 0)
	if ready and gap <= unit.Range and now >= law.RestAt then
		engage(world, npc, law, goal, quiet, now)
	end
	if moving then
		enter(world, npc, "Chase", now)
	else
		Move.Stop(npc)
		enter(world, npc, "Guard", now)
		if seen then
			Move.Face(npc, Vector3.new(goal.X, at.Y, goal.Z))
		end
	end
end

local function step(world: World, now: number)
	if now >= musterAt and (#units > 0 or next(teams) ~= nil) then
		musterAt = now + 0.5
		muster(world)
	end
	for index = #firing, 1, -1 do
		local npc = firing[index]
		local law = npc.Law
		if not law or law.Burst <= 0 or not usable(npc) then
			if law then
				law.Burst = 0
			end
			firing[index] = firing[#firing]
			firing[#firing] = nil
			continue
		end
		if now < law.ShotAt then
			continue
		end
		local unit: Config.Unit = law.Unit
		local tool = law.Tool
		if shoot(world, npc, law, now) then
			law.Burst -= 1
			law.ShotAt = now
				+ math.max(0.09, if tool then tool.Cooldown else 0.3) * random:NextNumber(1, 1.35)
		else
			law.Burst = 0
		end
		if law.Burst <= 0 then
			local pause = random:NextNumber(unit.Rest[1], unit.Rest[2])
			law.RestAt = now + pause * (if shook(law) then tune.Shaken else 1)
			if law.Hide and law.Jam == 0 then
				law.DuckUntil = now + random:NextNumber(tune.Cover.Keep[1], tune.Cover.Keep[2])
			end
		end
	end
end

function Law.Extend(
	service: any,
	byModel: { [Model]: Npc },
	world: World,
	spawn: (spot: Vector3, prepare: (npc: Npc) -> ()) -> Model?
): ((npc: Npc, now: number) -> (), (now: number) -> ())
	Sightline.Bind(function(x: number, z: number): any
		return world.Services.FlightService:Ruin(1, x, z)
	end)

	function service.Enlist(
		_self: any,
		spot: Vector3,
		kind: string,
		order: Order,
		dress: ((model: Model) -> ())?
	): Model?
		local unit = Config.Units[kind]
		if not unit then
			return nil
		end
		local model = spawn(spot, function(npc: Npc)
			local reach = if unit.Melee
				then Config.Melee.Reach - 1.5
				elseif unit.Stuns then Config.Stun.Reach * 0.5
				elseif unit.Role == "Support" then math.clamp(
					unit.Range * 0.6,
					tune.Support[1],
					tune.Support[2]
				)
				else math.clamp(unit.Range * 0.45, Config.Reach[1], Config.Reach[2])
			npc.Law = {
				Kind = kind,
				Unit = unit,
				Order = order,
				Tool = Tools.ByKey[unit.Weapon],
				Hp = unit.Hp,
				Reach = reach * random:NextNumber(0.8, 1.15),
				Slot = (npc.Id % 5 - 2) * Config.Slots,
				Sight = false,
				SightAt = 0,
				Last = nil,
				Burst = 0,
				ShotAt = 0,
				RestAt = os.clock() + random:NextNumber(0.4, 1.2),
				AimAt = 0,
				Route = nil,
				RouteAt = 0,
				RouteGoal = spot,
				Leg = 1,
				SaidAt = 0,
				Side = if npc.Id % 2 == 0 then 1 else -1,
				Detour = nil,
				DetourAt = 0,
				VaultAt = 0,
				Role = unit.Role,
				Team = nil,
				Index = 1,
				Post = nil,
				Hide = nil,
				PostAt = 0,
				PostFor = spot,
				DuckUntil = 0,
				Blocked = 0,
				Jam = 0,
				PushUntil = 0,
				Veil = nil,
				VeilUntil = 0,
				Sweep = nil,
				Lap = 0,
				LapAt = 0,
				Felt = unit.Hp,
				Home = nil,
				Pace = nil,
				PaceAt = 0,
			}
			table.insert(units, npc)
			npc.Rig.Humanoid.JumpPower = Config.Vault.Power
			npc.Role, npc.Kit, npc.Grave, npc.Bystander, npc.Ambient = "", false, false, false, false
			npc.Undying, npc.Body.Immortal = false, false
			npc.Traits.Courage = 1
			local body = npc.Rig.Model
			body:SetAttribute("City", true)
			body:SetAttribute("Weapon", unit.Weapon)
			body:SetAttribute("Law", kind)
			body:SetAttribute("Faction", unit.Faction)
			if dress then
				dress(body)
			end
		end)
		local npc = model and byModel[model]
		local title = Config.Titles[kind]
		if model and npc and title then
			model:SetAttribute("Nickname", `{title} {npc.Name}`)
		end
		return model
	end

	function service.Veil(_self: any, model: Model, player: Player, point: Vector3)
		local npc = byModel[model]
		local law = npc and npc.Law
		if not npc or not law then
			return
		end
		local order: Order = law.Order
		local goal = if order.Target == player then order.Host.Where(player) else nil
		if goal and Tactics.Between(npc.Rig.Root.Position, goal, point, tune.Sight.Near) then
			law.Veil, law.VeilUntil = point, os.clock() + tune.Sight.Veil
		end
	end

	function service.Rally(_self: any, model: Model, share: number)
		local npc = byModel[model]
		local law = npc and npc.Law
		if law then
			local unit: Config.Unit = law.Unit
			law.Hp = math.max(law.Hp, unit.Hp * math.clamp(share, 0, 1))
			law.Felt = law.Hp
		end
	end

	function service.Lawful(_self: any, model: Model): string?
		local npc = byModel[model]
		local law = npc and npc.Law
		return if law then law.Unit.Faction else nil
	end

	return function(npc: Npc, now: number)
		think(world, npc, now)
	end, function(now: number)
		step(world, now)
	end
end

return Law
