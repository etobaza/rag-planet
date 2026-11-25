--!strict

local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Move = {}
local random = Random.new()
local lastPath = 0
local path = PathfindingService:CreatePath({
	AgentRadius = 2,
	AgentHeight = 5,
	AgentCanJump = true,
	WaypointSpacing = 8,
})
local flat = Vector3.new(1, 0, 1)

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

function Move.Away(from: Vector3, threat: Vector3, distance: number): Vector3
	local direction = (from - threat) * flat
	direction = if direction.Magnitude > 0.1
		then direction.Unit
		else Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)).Unit
	return Move.Clamp(from + direction * distance)
end

function Move.Near(from: Vector3, radius: number): Vector3
	local angle = random:NextNumber(0, math.pi * 2)
	local reach = random:NextNumber(radius * 0.35, radius)
	return Move.Clamp(from + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach))
end

local function ask(npc: Npc, goal: Vector3, now: number)
	if now - lastPath < NpcConfig.PathGap or now - npc.PathAsked < 3 then
		return
	end
	lastPath, npc.PathAsked = now, now
	local from = npc.Rig.Root.Position
	task.spawn(function()
		local ok = pcall(path.ComputeAsync, path, from, goal)
		if not ok or path.Status ~= Enum.PathStatus.Success or npc.Goal ~= goal then
			return
		end
		local points = {}
		for _, waypoint in path:GetWaypoints() do
			table.insert(points, waypoint.Position)
		end
		npc.Path, npc.Waypoint = points, 1
	end)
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

function Move.To(npc: Npc, goal: Vector3, speed: number, now: number): boolean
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
	if npc.Goal == nil or (npc.Goal :: Vector3 - goal).Magnitude > 1.5 then
		npc.Goal, npc.Path, npc.GoalAt, npc.Progress = goal, nil, now, now
		npc.LastSpot = at
		humanoid:MoveTo(goal)
		return true
	end
	local points = npc.Path
	local target = goal
	if points then
		local waypoint = points[npc.Waypoint]
		while waypoint and ((waypoint - at) * flat).Magnitude < 3 do
			npc.Waypoint += 1
			waypoint = points[npc.Waypoint]
		end
		target = waypoint or goal
	end
	if (at - npc.LastSpot).Magnitude > 1 then
		npc.LastSpot, npc.Progress = at, now
	elseif now - npc.Progress > NpcConfig.StuckSeconds then
		humanoid.Jump = true
		npc.Air = -2
		npc.Progress = now
		ask(npc, goal, now)
	end
	if now - npc.GoalAt > NpcConfig.GoalGiveUp then
		Move.Stop(npc)
		return false
	end
	if humanoid.WalkToPoint ~= target or now - npc.GoalAt > 6 then
		humanoid:MoveTo(target)
	end
	return true
end

function Move.Arrived(npc: Npc, radius: number): boolean
	local goal = npc.Goal
	if not goal then
		return true
	end
	return ((goal - npc.Rig.Root.Position) * flat).Magnitude <= radius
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
