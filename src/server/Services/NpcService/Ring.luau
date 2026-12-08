--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Nav = require(ReplicatedStorage.Sandbox.Nav)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Benches = require(script.Parent.Benches)
local Brain = require(script.Parent.Brain)
local Move = require(script.Parent.Move)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World
type Boxer = Types.Boxer

type WatchSpot = { Position: Vector3, Approach: Vector3?, Seat: CFrame? }

export type Arena = {
	Center: Vector3,
	Half: number,
	Routes: { { Vector3 } },
	WatchSeats: { CFrame },
	Bell: (() -> ())?,
	Finish: ((winner: Model?, loser: Model?) -> ())?,
	Cancel: (() -> ())?,
}

export type Bout = {
	Phase: string,
	Since: number,
	A: Npc,
	B: Npc,
	Arena: Arena,
	Cheer: number,
	Watchers: { Npc },
	Spots: { WatchSpot },
	Winner: Npc?,
	Loser: Npc?,
}

local Ring = {}
local tune = NpcConfig.Ring
local random = Random.new()
local bouts: { Bout } = {}
local nearby: { Npc } = {}
local flat = Vector3.new(1, 0, 1)
local stepAt = 0
local watchAt = 0
local dodges = { "DodgeLeft", "DodgeRight", "DodgeBack", "Duck" }
local guardArms = { "LeftLowerArm", "RightLowerArm" }
local downModes: { [string]: boolean } =
	{ Down = true, Dead = true, Held = true, Frozen = true, Crawl = true }

local function zoneOf(point: Vector3): string?
	if not Site.Inside(point, 0) then
		return nil
	end
	local inside = Site.Local(point)
	local zone = Nav.Zone(inside.X, inside.Z)
	return if zone then zone.Name else nil
end

local function upright(npc: Npc): boolean
	return npc.Rig.Model.Parent ~= nil and npc.Body.Alive and npc.Body.Conscious and not downModes[npc.Mode]
end

local function available(npc: Npc): boolean
	return upright(npc)
		and npc.Boxer == nil
		and not npc.Zombie
		and npc.Law == nil
		and npc.Role ~= "Armed"
		and npc.HeldBy == nil
		and npc.Rig.Model:GetAttribute("Busy") == nil
		and Body.Arms(npc.Body) > 0
		and npc.Scale < NpcConfig.Giant
end

function Ring.Fit(npc: Npc): boolean
	return available(npc) and npc.Ringside == nil and npc.Seat == nil
end

local function inside(arena: Arena, x: number, z: number, y: number): Vector3
	local half = arena.Half - tune.Edge
	return Vector3.new(
		math.clamp(x, arena.Center.X - half, arena.Center.X + half),
		y,
		math.clamp(z, arena.Center.Z - half, arena.Center.Z + half)
	)
end

local function rise(npc: Npc): number
	return npc.Rig.Humanoid.HipHeight + npc.Rig.Root.Size.Y / 2
end

local function onMat(arena: Arena, npc: Npc): boolean
	local offset = npc.Rig.Root.Position - arena.Center
	return math.abs(offset.X) <= arena.Half
		and math.abs(offset.Z) <= arena.Half
		and math.abs(offset.Y - rise(npc)) < tune.Height
end

local function stepTo(npc: Npc, goal: Vector3, speed: number)
	local humanoid = npc.Rig.Humanoid
	local wanted = speed * npc.Scale
	if math.abs(humanoid.WalkSpeed - wanted) > 0.05 then
		humanoid.WalkSpeed = wanted
	end
	npc.Goal, npc.Path = nil, nil
	humanoid:MoveTo(goal)
end

local function walkRoute(npc: Npc, boxer: Boxer, now: number, entering: boolean)
	local point = boxer.Route[boxer.Waypoint]
	if not point then
		return
	end
	local root = npc.Rig.Root.Position
	local tolerance = if entering and boxer.Waypoint == 1 then tune.Arrive else 1.45
	local feet = root.Y - rise(npc)
	if Move.Distance(root, point) <= tolerance and math.abs(feet - point.Y) < 1.15 then
		boxer.Waypoint += 1
		return
	end
	if entering and boxer.Waypoint == 1 then
		Move.To(npc, point, NpcConfig.WalkSpeed, now, zoneOf(point))
	else
		stepTo(npc, point, NpcConfig.WalkSpeed)
	end
end

local function hold(npc: Npc)
	npc.Goal, npc.Path = nil, nil
	npc.Rig.Humanoid:Move(Vector3.zero)
	npc.Rig.Humanoid:MoveTo(npc.Rig.Root.Position)
end

local function footwork(npc: Npc, goal: Vector3, speed: number)
	local offset = (goal - npc.Rig.Root.Position) * flat
	local humanoid = npc.Rig.Humanoid
	humanoid.WalkSpeed = speed * npc.Scale
	npc.Goal, npc.Path = nil, nil
	humanoid:Move(if offset.Magnitude > 0.14 then offset.Unit else Vector3.zero)
end

local function face(npc: Npc, toward: Vector3)
	local root = npc.Rig.Root
	if root.Anchored or toward.Magnitude < 0.2 then
		return
	end
	local unit = toward.Unit
	if root.CFrame.LookVector:Dot(unit) < 0.97 then
		root.CFrame = CFrame.lookAlong(root.Position, unit)
	end
end

local function release(world: World, npc: Npc, now: number)
	local boxer = npc.Boxer
	if not boxer then
		return
	end
	npc.Boxer = nil
	npc.Rig.Humanoid.AutoRotate = true
	if
		upright(npc)
		and (
			npc.State == "Ring"
			or npc.State == "RingWalk"
			or npc.State == "RingWin"
			or npc.State == "RingExit"
		)
	then
		Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
	end
end

local function close(world: World, bout: Bout, now: number, quiet: boolean?)
	local index = table.find(bouts, bout)
	if not index then
		return
	end
	table.remove(bouts, index)
	for _, npc in { bout.A, bout.B } do
		release(world, npc, now)
	end
	for _, watcher in bout.Watchers do
		if watcher.Ringside and watcher.Ringside.Bout == bout then
			watcher.Ringside = nil
			Benches.Leave(world, watcher, false)
			if watcher.State == "RingWatch" then
				Brain.Enter(world, watcher, "Idle", "Idle", now, 1, nil)
			end
		end
	end
	table.clear(bout.Watchers)
	if quiet then
		return
	end
	if bout.Phase == "WalkIn" and bout.Arena.Cancel then
		task.spawn(bout.Arena.Cancel)
	elseif bout.Arena.Finish then
		local winner, loser = bout.Winner, bout.Loser
		task.spawn(
			bout.Arena.Finish,
			if winner then winner.Rig.Model else nil,
			if loser then loser.Rig.Model else nil
		)
	end
end

local function spots(arena: Arena): { WatchSpot }
	local list: { WatchSpot } = {}
	for _, seat in arena.WatchSeats do
		local front = seat.Position + seat.LookVector * (NpcConfig.BenchStand + 0.32)
		local ground = arena.Routes[1][1].Y
		local point = Vector3.new(front.X, ground, front.Z)
		local approach = Nav.SeatApproach(seat - Site.Center, NpcConfig.BenchStand)
		local entry = if approach then approach + Site.Center else front + seat.LookVector * 3
		table.insert(
			list,
			{ Position = point, Approach = Vector3.new(entry.X, ground, entry.Z), Seat = seat }
		)
	end
	if #list > 0 then
		return list
	end
	local bank = arena.Half + tune.WatchGap
	for _, side in { -1, 1 } do
		for x = -12, 12, 4 do
			table.insert(list, {
				Position = Vector3.new(
					arena.Center.X + x,
					arena.Routes[1][1].Y,
					arena.Center.Z + side * bank
				),
			})
		end
	end
	return list
end

function Ring.Pair(world: World, center: Vector3): (Npc?, Npc?)
	local first: Npc?, second: Npc? = nil, nil
	local near, next = tune.CallRadius, tune.CallRadius
	for _, npc in world.Npcs do
		if Ring.Fit(npc) and Brain.Calm(npc) then
			local distance = (npc.Rig.Root.Position - center).Magnitude
			if distance < near then
				second, next = first, near
				first, near = npc, distance
			elseif distance < next then
				second, next = npc, distance
			end
		end
	end
	return first, second
end

function Ring.Start(world: World, a: Npc, b: Npc, arena: Arena, now: number): Bout?
	if
		a == b
		or #arena.Routes < 2
		or #arena.Routes[1] < 4
		or #arena.Routes[2] < 4
		or not (Ring.Fit(a) and Ring.Fit(b))
	then
		return nil
	end
	local bout: Bout = {
		Phase = "WalkIn",
		Since = now,
		A = a,
		B = b,
		Arena = arena,
		Cheer = 0,
		Watchers = {},
		Spots = spots(arena),
		Winner = nil,
		Loser = nil,
	}
	for index, npc in { a, b } do
		local route = arena.Routes[index]
		local finish = npc.Errand
		if finish then
			npc.Errand = nil
			task.spawn(finish, false)
		end
		npc.Partner, npc.Grudge, npc.AngryAt = nil, nil, nil
		npc.Boxer = {
			Bout = bout,
			Foe = if index == 1 then b else a,
			Route = route,
			Waypoint = if onMat(arena, npc) then #route else 1,
			DownFor = 0,
			SwingUntil = 0,
			BoxAt = 0,
			CircleAt = 0,
			CircleSide = 0,
			DefendAt = 0,
			DodgeUntil = 0,
			GuardUntil = 0,
			StaggerUntil = 0,
			Lunge = nil,
			LungeUntil = 0,
			TalkAt = now + 4,
			Stalled = now,
		}
		Brain.Enter(world, npc, "RingWalk", "Wander", now, nil, nil)
		npc.Think = now
	end
	table.insert(bouts, bout)
	return bout
end

function Ring.Stop(world: World, bout: Bout)
	close(world, bout, os.clock(), true)
end

local function bell(world: World, bout: Bout, now: number)
	bout.Phase, bout.Since = "Fight", now
	for _, npc in { bout.A, bout.B } do
		local boxer = npc.Boxer
		if boxer and upright(npc) then
			boxer.BoxAt = now + random:NextNumber(tune.Every[1], tune.Every[2])
			npc.Rig.Humanoid.AutoRotate = false
			Brain.Enter(world, npc, "Ring", "Chase", now, nil, "FightStance")
			npc.Think = now
		end
	end
	if bout.Arena.Bell then
		task.spawn(bout.Arena.Bell)
	end
end

local function beaten(npc: Npc, dt: number): boolean
	local boxer = npc.Boxer
	if not boxer or not npc.Rig.Model.Parent or not npc.Body.Alive or not npc.Body.Conscious then
		return true
	end
	if downModes[npc.Mode] or npc.Rig.Ragdolled then
		boxer.DownFor += dt
		return boxer.DownFor >= tune.Count
	end
	boxer.DownFor = 0
	return false
end

local function strayed(bout: Bout, npc: Npc): boolean
	local offset = (npc.Rig.Root.Position - bout.Arena.Center) * flat
	return math.max(math.abs(offset.X), math.abs(offset.Z)) > bout.Arena.Half * 2
end

local function ringside(world: World, bout: Bout, now: number)
	local center = bout.Arena.Center
	for _, npc in world.Near(center, tune.CallRadius, nearby) do
		if #bout.Watchers >= tune.Watchers or #bout.Spots == 0 then
			return
		end
		if Ring.Fit(npc) and Brain.Calm(npc) and npc.State ~= "RingWatch" then
			local best, nearest = 1, math.huge
			for index, candidate in bout.Spots do
				local distance =
					Move.Distance(npc.Rig.Root.Position, candidate.Approach or candidate.Position)
				if distance < nearest then
					best, nearest = index, distance
				end
			end
			local spot = bout.Spots[best]
			table.remove(bout.Spots, best)
			npc.Ringside = {
				Bout = bout,
				Spot = spot.Position,
				Approach = spot.Approach,
				Frame = spot.Seat,
				CheerAt = now + random:NextNumber(2, tune.CheerEvery),
			}
			table.insert(bout.Watchers, npc)
			Brain.Enter(world, npc, "RingWatch", "Wander", now, nil, nil)
			npc.Think = now
		end
	end
end

local function readyToFight(bout: Bout, npc: Npc): boolean
	local boxer = npc.Boxer
	return boxer ~= nil and boxer.Waypoint > #boxer.Route and onMat(bout.Arena, npc)
end

local function beginExit(bout: Bout, now: number)
	bout.Phase, bout.Since = "Exit", now
	for _, npc in { bout.A, bout.B } do
		local boxer = npc.Boxer
		if boxer then
			local route = boxer.Route
			boxer.Route = { route[3], route[2], route[1] }
			local feet = npc.Rig.Root.Position.Y - rise(npc)
			boxer.Waypoint = if feet < bout.Arena.Center.Y - 1.4 then #boxer.Route else 1
			npc.Rig.Humanoid.AutoRotate = true
			npc.Think = now
		end
	end
end

local function exited(npc: Npc): boolean
	local boxer = npc.Boxer
	return not npc.Rig.Model.Parent or not npc.Body.Alive or boxer == nil or boxer.Waypoint > #boxer.Route
end

local function advance(world: World, bout: Bout, dt: number, now: number)
	bout.Cheer = math.max(0, bout.Cheer - dt)
	local a, b = bout.A, bout.B
	local age = now - bout.Since
	if bout.Phase == "WalkIn" then
		if not (a.Rig.Model.Parent and b.Rig.Model.Parent) or age >= tune.WalkMax then
			close(world, bout, now)
		elseif readyToFight(bout, a) and readyToFight(bout, b) then
			bell(world, bout, now)
		end
	elseif bout.Phase == "Fight" then
		local aOut, bOut = beaten(a, dt), beaten(b, dt)
		if aOut or bOut or strayed(bout, a) or strayed(bout, b) or age >= tune.MaxSeconds then
			bout.Phase, bout.Since = "Over", now
			if aOut ~= bOut then
				local winner, loser = if aOut then b else a, if aOut then a else b
				bout.Winner, bout.Loser = winner, loser
				bout.Cheer = tune.WinSeconds
				if upright(winner) then
					winner.Rig.Humanoid.AutoRotate = true
					hold(winner)
					Brain.Enter(world, winner, "RingWin", "Idle", now, tune.WinSeconds, "Cheer")
					Speech.Say(world, winner, "Victory", now, true)
				end
			end
		end
	elseif bout.Phase == "Over" and age >= tune.WinSeconds then
		beginExit(bout, now)
	elseif bout.Phase == "Exit" and ((exited(a) and exited(b)) or age >= tune.LeaveMax) then
		close(world, bout, now)
	end
end

function Ring.Step(world: World, now: number)
	if #bouts == 0 then
		stepAt = now
		return
	end
	local passed = now - stepAt
	if passed < tune.Tick then
		return
	end
	stepAt = now
	for index = #bouts, 1, -1 do
		advance(world, bouts[index], math.min(passed, 1), now)
	end
	if now >= watchAt then
		watchAt = now + 0.5
		for _, bout in bouts do
			if bout.Phase ~= "Over" then
				ringside(world, bout, now)
			end
		end
	end
end

local function land(world: World, npc: Npc, swing: string)
	local boxer = npc.Boxer
	local bout: Bout? = boxer and boxer.Bout
	if not boxer or not bout or bout.Phase ~= "Fight" or not upright(npc) then
		return
	end
	local foe = boxer.Foe
	local theirs = foe.Boxer
	local now = os.clock()
	local spec = tune.Swings[swing]
	local from = npc.Rig.Root.Position
	local offset = (foe.Rig.Root.Position - from) * flat
	if not theirs or offset.Magnitude > (tune.Reach + 1) * npc.Scale or theirs.DodgeUntil > now then
		return
	end
	local toward = if offset.Magnitude > 0.1 then offset.Unit else npc.Rig.Root.CFrame.LookVector
	local parts = foe.Rig.Parts
	local power = spec.Power
	local name: string
	if theirs.GuardUntil > now then
		name = guardArms[random:NextInteger(1, 2)]
		power *= tune.GuardTakes
	else
		local roll = random:NextNumber()
		name = if roll < spec.Head
			then "Head"
			elseif roll < spec.Head + tune.HeadTorso then "UpperTorso"
			else "LowerTorso"
	end
	local part = parts[name] or Ragdoll.Torso(foe.Rig)
	world.Hit(foe, part, Body.Blunt, power, toward * power * tune.Push, nil)
	local effects = world.Services.FxService
	if effects then
		effects:Emit(Wire.Thud, part.Position, -toward, power / 5)
	end
	if power >= tune.StaggerAt then
		bout.Cheer = math.max(bout.Cheer, tune.BigHit)
		if name == "Head" and upright(foe) then
			theirs.StaggerUntil = now + tune.Stagger
			world.Act(foe, "Stumble")
		end
	end
end

local function throw(world: World, npc: Npc, boxer: Boxer, swing: string, now: number)
	local spec = tune.Swings[swing]
	boxer.SwingUntil = now + spec.Length
	boxer.Lunge = nil
	hold(npc)
	Brain.Pose(world, npc, "FightStance")
	world.Act(npc, spec.Clip)
	task.delay(spec.Hit, land, world, npc, swing)
end

local function pick(npc: Npc): string
	local roll = random:NextNumber()
	local swing = if roll < tune.HookShare
		then "Hook"
		elseif roll < tune.HookShare + 0.35 then "JabL"
		else "JabR"
	local limbs = npc.Body.Limbs
	if swing == "JabL" and limbs.LeftArm.Severed then
		return "JabR"
	elseif swing ~= "JabL" and limbs.RightArm.Severed then
		return "JabL"
	end
	return swing
end

local function box(world: World, npc: Npc, boxer: Boxer, bout: Bout, now: number)
	local foe = boxer.Foe
	local arena = bout.Arena
	local at = npc.Rig.Root.Position
	local their = foe.Rig.Root.Position
	local away = (at - their) * flat
	local gap = math.max(away.Magnitude, 0.1)
	local dir = away / gap
	local scale = npc.Scale
	local keep, reach, tight = tune.Hold * scale, tune.Reach * scale, tune.BodyMin * scale
	local lungeTo = math.max(reach - 0.3, tight + 0.05)
	face(npc, -away)
	local function along(distance: number): Vector3
		local move = (gap - distance) / 2
		return inside(arena, at.X - dir.X * move, at.Z - dir.Z * move, at.Y)
	end
	if now < boxer.SwingUntil then
		return
	end
	if now < boxer.StaggerUntil then
		boxer.Lunge = nil
		hold(npc)
		return
	end
	local theirs = foe.Boxer
	if theirs and theirs.SwingUntil > now and now >= boxer.DefendAt and gap <= reach + 1 then
		boxer.DefendAt = now + tune.DefendEvery
		local roll = random:NextNumber()
		local skill = npc.Traits.Swim
		if roll < skill * tune.DodgeSkill then
			boxer.DodgeUntil = now + tune.Dodge
			world.Act(npc, dodges[random:NextInteger(1, #dodges)])
		elseif roll < skill then
			boxer.GuardUntil = now + tune.Guard
			world.Act(npc, "Block")
		end
	end
	if now < boxer.DodgeUntil then
		return
	end
	if gap < tight or not upright(foe) then
		boxer.Lunge = nil
		Brain.Pose(world, npc, nil)
		footwork(npc, along(keep), tune.BackOff)
		return
	end
	local lunge = boxer.Lunge
	if lunge then
		if gap <= reach then
			throw(world, npc, boxer, lunge, now)
			return
		end
		if now < boxer.LungeUntil and gap <= keep + tune.Slack + 1 then
			Brain.Pose(world, npc, nil)
			footwork(npc, along(lungeTo), tune.Step * tune.Lunge)
			return
		end
		boxer.Lunge = nil
	end
	if gap > keep + tune.Slack then
		Brain.Pose(world, npc, nil)
		footwork(npc, along(keep), tune.Step)
	elseif gap < keep - tune.SlackIn then
		Brain.Pose(world, npc, nil)
		footwork(npc, along(keep), tune.BackOff)
	else
		if now >= boxer.CircleAt then
			boxer.CircleAt = now + random:NextNumber(tune.Circle[1], tune.Circle[2])
			boxer.CircleSide = random:NextInteger(-1, 1)
		end
		if boxer.CircleSide ~= 0 then
			local turn = boxer.CircleSide * tune.Orbit
			local cos, sin = math.cos(turn), math.sin(turn)
			Brain.Pose(world, npc, nil)
			footwork(
				npc,
				inside(
					arena,
					their.X + (dir.X * cos - dir.Z * sin) * keep,
					their.Z + (dir.Z * cos + dir.X * sin) * keep,
					at.Y
				),
				tune.Step
			)
		else
			hold(npc)
			Brain.Pose(world, npc, "FightStance")
		end
	end
	if now >= boxer.BoxAt and gap <= keep + tune.Slack then
		boxer.BoxAt = now + random:NextNumber(tune.Every[1], tune.Every[2]) * (1 + npc.Body.Pain / 100)
		local swing = pick(npc)
		if gap <= reach then
			throw(world, npc, boxer, swing, now)
		else
			boxer.Lunge, boxer.LungeUntil = swing, now + tune.LungeSeconds
			Brain.Pose(world, npc, nil)
			footwork(npc, along(lungeTo), tune.Step * tune.Lunge)
		end
	end
end

local function watch(world: World, npc: Npc, now: number): boolean
	local seat = npc.Ringside
	if not seat then
		return false
	end
	local bout: Bout = seat.Bout
	if
		not table.find(bouts, bout)
		or not available(npc)
		or (npc.State ~= "RingWatch" and not Brain.Calm(npc))
	then
		npc.Ringside = nil
		Benches.Leave(world, npc, true)
		local index = table.find(bout.Watchers, npc)
		if index then
			table.remove(bout.Watchers, index)
		end
		return false
	end
	if not npc.Seat and Move.Distance(npc.Rig.Root.Position, seat.Spot) > tune.SpotReach then
		Brain.Enter(world, npc, "RingWatch", "Wander", now, nil, nil)
		local approach = seat.Approach
		if approach and Move.Distance(npc.Rig.Root.Position, approach) < 2.4 then
			seat.Approach = nil
			npc.Goal, npc.Path = nil, nil
			stepTo(npc, seat.Spot, NpcConfig.WalkSpeed)
		elseif not approach and seat.Frame then
			stepTo(npc, seat.Spot, NpcConfig.WalkSpeed)
		elseif
			not Move.To(npc, approach or seat.Spot, NpcConfig.WalkSpeed, now, zoneOf(approach or seat.Spot))
		then
			seat.Approach = nil
			seat.Spot, seat.Frame = npc.Rig.Root.Position, nil
		end
		return true
	end
	local frame = seat.Frame
	if frame and not npc.Seat and not world.Seats[frame.Position] then
		Brain.Enter(world, npc, "RingWatch", "Watch", now, nil, "Sit")
		local picked: Types.BenchSeat = { Index = frame.Position, Frame = frame, Leaving = false }
		npc.Seat, world.Seats[picked.Index] = picked, npc
		Benches.Sit(npc, picked)
	end
	Move.Stop(npc)
	if not npc.Seat then
		Move.Face(npc, bout.Arena.Center)
		Brain.Enter(world, npc, "RingWatch", "Watch", now, nil, nil)
	end
	if bout.Cheer > 0 or now >= seat.CheerAt then
		if now >= seat.CheerAt then
			seat.CheerAt = now + tune.CheerEvery * random:NextNumber(0.7, 1.3)
		end
		if now >= (npc.Hits.Cheered or 0) then
			npc.Hits.Cheered = now + tune.CheerFor
			if not npc.Seat then
				Brain.Cheer(world, npc)
			end
			Speech.Say(world, npc, "Cheer", now)
		end
	end
	return true
end

function Ring.Think(world: World, npc: Npc, now: number): boolean
	local boxer = npc.Boxer
	if not boxer then
		return watch(world, npc, now)
	end
	local bout: Bout = boxer.Bout
	if not table.find(bouts, bout) then
		release(world, npc, now)
		return false
	end
	if bout.Phase == "WalkIn" then
		Brain.Enter(world, npc, "RingWalk", "Wander", now, nil, nil)
		if readyToFight(bout, npc) then
			Move.Stop(npc)
			Move.Face(npc, bout.Arena.Center)
		else
			walkRoute(npc, boxer, now, true)
		end
		return true
	elseif bout.Phase == "Fight" then
		if not upright(npc) or npc.Rig.Ragdolled then
			return true
		end
		if not onMat(bout.Arena, npc) then
			if now - boxer.Stalled >= tune.Stall then
				npc.Rig.Humanoid.AutoRotate = true
				Brain.Enter(world, npc, "RingWalk", "Wander", now, nil, nil)
				if boxer.Waypoint > #boxer.Route then
					boxer.Waypoint = 1
				end
				walkRoute(npc, boxer, now, true)
			end
			return true
		end
		if npc.State ~= "Ring" then
			npc.Rig.Humanoid.AutoRotate = false
			Brain.Enter(world, npc, "Ring", "Chase", now, nil, "FightStance")
		end
		boxer.Stalled = now
		boxer.Waypoint = #boxer.Route + 1
		box(world, npc, boxer, bout, now)
		if now >= boxer.TalkAt then
			boxer.TalkAt = now + random:NextNumber(tune.Talk[1], tune.Talk[2])
			Speech.Say(world, npc, "Fight", now)
		end
		return true
	elseif bout.Phase == "Exit" then
		Brain.Enter(world, npc, "RingExit", "Wander", now, nil, nil)
		walkRoute(npc, boxer, now, false)
		return true
	end
	return now < npc.Until and npc.State == "RingWin"
end

function Ring.Forget(world: World, npc: Npc)
	local boxer = npc.Boxer
	if boxer and boxer.Bout.Phase == "WalkIn" then
		close(world, boxer.Bout, os.clock())
	end
	npc.Ringside = nil
end

return Ring
