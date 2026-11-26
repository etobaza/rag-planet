--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Nav = require(ReplicatedStorage.Sandbox.Nav)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Move = {}
local random = Random.new()
local flat = Vector3.new(1, 0, 1)

local function roll(): number
	return random:NextNumber()
end

function Move.Speed(npc: Npc, base: number): number
	local body = npc.Body
	local gait = Body.Gait(body)
	local speed = base
	if npc.Zombie then
		speed = if npc.Runner then NpcConfig.ZombieRunnerSpeed else NpcConfig.ZombieSpeed
	elseif gait == "Crawl" then
		speed = if Body.Arms(body) >= 2 then NpcConfig.CrawlSpeed else NpcConfig.OneArmCrawlSpeed
	elseif gait == "Worm" then
		speed = NpcConfig.WormSpeed
	elseif gait == "Limp" or gait == "Hop" then
		speed = math.min(base, NpcConfig.LimpSpeed)
	elseif gait == "Hunch" or body.Gut > 0 then
		speed = math.min(base, NpcConfig.HunchSpeed + (base - NpcConfig.WalkSpeed) * 0.3)
	end
	if body.Weak > 0 or body.Drowsy then
		speed *= 0.7
	end
	if body.Adrenaline > 0 then
		speed *= 1.2
	end
	return speed * math.clamp(npc.Scale ^ -0.5, 0.5, 1.6) * npc.Scale
end

function Move.Clamp(point: Vector3, margin: number?): Vector3
	local inside = Site.Local(point)
	local half = Site.Size / 2 - Vector2.new(margin or 10, margin or 10)
	return Site.World(math.clamp(inside.X, -half.X, half.X), math.clamp(inside.Z, -half.Y, half.Y), 0)
end

function Move.Away(npc: Npc, from: Vector3, threat: Vector3, distance: number): Vector3
	if npc.CityAway then
		return npc.CityAway(from, threat) or from
	end
	if not Site.Inside(from, 0) then
		local direction = (from - threat) * flat
		direction = if direction.Magnitude > 0.1 then direction.Unit else Vector3.xAxis
		return Move.Clamp(from + direction * distance)
	end
	local at, danger = Site.Local(from), Site.Local(threat)
	local x, z = Nav.Away(at.X, at.Z, danger.X, danger.Z, distance, roll)
	return Site.World(x, z, 0)
end

function Move.Near(from: Vector3, radius: number): Vector3
	local at = Site.Local(Move.Clamp(from))
	local x, z = Nav.Around(at.X, at.Z, radius, roll)
	return Site.World(x, z, 0)
end

function Move.Free(point: Vector3, allow: string?): boolean
	local at = Site.Local(point)
	return Nav.Free(at.X, at.Z, allow)
end

local function plan(npc: Npc, at: Vector3, goal: Vector3, allow: string?)
	npc.Path, npc.Waypoint = nil, 1
	if npc.Rig.Model:GetAttribute("City") or not Site.Inside(at, 0) or not Site.Inside(goal, 0) then
		return
	end
	local from, to = Site.Local(at), Site.Local(goal)
	local points = Nav.Path(from.X, from.Z, to.X, to.Z, allow)
	if not points then
		npc.Path = {}
		return
	end
	local path: { Vector3 } = table.create(#points)
	for index, point in points do
		path[index] = Vector3.new(Site.Center.X + point.X, goal.Y, Site.Center.Z + point.Z)
	end
	npc.Path = path
end

function Move.Stop(npc: Npc)
	if npc.Goal ~= nil then
		npc.Goal, npc.Path = nil, nil
		npc.Rig.Humanoid:Move(Vector3.zero)
		npc.Rig.Humanoid:MoveTo(npc.Rig.Root.Position)
	end
end

local mobile: { [string]: boolean } = { Errand = true, Fight = true, Queue = true }

function Move.Held(npc: Npc): boolean
	local busy = npc.Rig.Model:GetAttribute("Busy")
	return type(busy) == "string" and not mobile[busy]
end

function Move.To(
	npc: Npc,
	goal: Vector3,
	speed: number,
	now: number,
	allow: string?,
	goalRadius: number?
): boolean
	if Move.Held(npc) then
		return false
	end
	local humanoid = npc.Rig.Humanoid
	local root = npc.Rig.Root
	local at = root.Position
	local wanted = Move.Speed(npc, speed)
	if math.abs(humanoid.WalkSpeed - wanted) > 0.05 then
		humanoid.WalkSpeed = wanted
	end
	local fresh = npc.Goal == nil or (npc.Goal :: Vector3 - goal).Magnitude > 1.5
	if fresh then
		local moved = npc.Goal ~= nil and now - npc.PathAsked < NpcConfig.PathGap
		npc.Goal = goal
		if moved and npc.Path and #npc.Path > 0 then
			npc.Path[#npc.Path] = goal
		else
			npc.GoalAt, npc.Progress, npc.LastSpot, npc.Stuck, npc.PathAsked = now, now, at, 0, now
			plan(npc, at, goal, allow)
		end
	end
	local points = npc.Path
	local target = goal
	if points then
		local waypoint = points[npc.Waypoint]
		while
			waypoint
			and ((waypoint - at) * flat).Magnitude
				< (if npc.Waypoint == #points then goalRadius or 2.2 else 2.2)
		do
			npc.Waypoint += 1
			waypoint = points[npc.Waypoint]
		end
		if not waypoint then
			humanoid:Move(Vector3.zero)
			return #points > 0
		end
		target = waypoint
	end
	if (at - npc.LastSpot).Magnitude > 1 then
		npc.LastSpot, npc.Progress = at, now
	elseif now - npc.Progress > NpcConfig.StuckSeconds then
		npc.Progress = now
		npc.Stuck += 1
		if npc.Stuck > NpcConfig.StuckTries then
			Move.Stop(npc)
			return false
		end
		local toward = (target - at) * flat
		if toward.Magnitude > 0.1 then
			local side = toward.Unit:Cross(Vector3.yAxis) * (if npc.Stuck % 2 == 1 then 3.5 else -3.5)
			local step = at + side + toward.Unit * 1.5
			if not Site.Inside(step, 0) or Move.Free(step, allow) then
				local path: { Vector3 } = points or { goal }
				table.insert(path, npc.Waypoint, step)
				npc.Path = path
				target = step
			end
		end
	end
	if now - npc.GoalAt > NpcConfig.GoalGiveUp then
		Move.Stop(npc)
		return false
	end
	if humanoid.WalkToPoint ~= target or now - npc.Moved > 4 then
		npc.Moved = now
		humanoid:MoveTo(target)
	end
	return true
end

function Move.Arrived(npc: Npc, radius: number): boolean
	local goal = npc.Goal
	if not goal then
		return false
	end
	if ((goal - npc.Rig.Root.Position) * flat).Magnitude <= radius then
		return true
	end
	local points = npc.Path
	return points ~= nil and #points > 0 and npc.Waypoint > #points
end

function Move.Distance(a: Vector3, b: Vector3): number
	return ((a - b) * flat).Magnitude
end

function Move.Face(npc: Npc, point: Vector3)
	local root = npc.Rig.Root
	local at = root.Position
	local look = (point - at) * flat
	if look.Magnitude < 0.2 or root.Anchored then
		return
	end
	if root.CFrame.LookVector:Dot(look.Unit) > 0.97 then
		return
	end
	npc.Rig.Humanoid:Move(Vector3.zero)
	root.CFrame = CFrame.lookAlong(at, look.Unit)
end

return Move
