--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Brain = require(script.Parent.Brain)
local Move = require(script.Parent.Move)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

local Fight = {}
local random = Random.new()
local nearby: { Npc } = {}
local giantMoves = { "Stomp", "Sweep", "Haymaker", "Throw" }
local giantWeights = { 3, 2, 3, 2 }

local function attackers(world: World, player: Player): number
	local total = 0
	for _, npc in world.Npcs do
		if npc.AngryAt == player and npc.State == "Fight" then
			total += 1
		end
	end
	return total
end

local function playerRoot(player: Player?): BasePart?
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function shovePlayer(world: World, player: Player, from: Vector3, power: number, topple: number)
	local root = playerRoot(player)
	if not root then
		return
	end
	local direction = ((root.Position - from) * Vector3.new(1, 0, 1))
	direction = if direction.Magnitude > 0.1 then direction.Unit else Vector3.xAxis
	local push = (direction + Vector3.new(0, 0.45, 0)) * power * root.AssemblyMass
	local character = player.Character
	if character then
		Packets.SandboxPush:FireClient(player, root, push)
	end
	local combat = world.Services.CombatService
	if topple > 0 and combat and combat.Topple then
		combat:Topple(player, topple)
	end
end

function Fight.Provoke(world: World, npc: Npc, player: Player, now: number, eager: boolean?)
	if npc.Zombie or not npc.Body.Conscious then
		return
	end
	if now - npc.HitAt > 10 then
		npc.Strikes = 0
	end
	npc.Strikes += 1
	local needed = if eager or npc.Role == "Puncher" or npc.Role == "Brute" then 1 else NpcConfig.FightHits
	if npc.Strikes < needed then
		return
	end
	local brave = npc.Traits.Courage >= 0.35 or npc.Role ~= ""
	local limit = NpcConfig.Attackers + (if eager then 1 else 0)
	if not brave or Body.Arms(npc.Body) == 0 or attackers(world, player) >= limit or now < npc.Swing then
		return
	end
	npc.AngryAt, npc.AngryUntil = player, now + NpcConfig.AngrySeconds
	npc.Anger = math.min(100, npc.Anger + 40)
	Brain.Enter(world, npc, "Fight", "Chase", now + npc.Delay, NpcConfig.FightSeconds, nil)
	Speech.Say(world, npc, "Fight", now, true)
end

function Fight.Grudge(world: World, npc: Npc, other: Npc, now: number)
	if npc == other or npc.Zombie or other.Zombie or not npc.Body.Conscious then
		return
	end
	if Body.Arms(npc.Body) == 0 then
		Brain.Scare(world, npc, other.Rig.Root.Position, 50, now)
		return
	end
	npc.Grudge, npc.GrudgeUntil = other, now + NpcConfig.GrudgeSeconds
	if npc.State ~= "Brawl" then
		Brain.Enter(world, npc, "Brawl", "Chase", now + npc.Delay, NpcConfig.BrawlSeconds, nil)
		Speech.Say(world, npc, "Brawl", now, true)
	end
end

local function power(npc: Npc, base: number): number
	return base * math.clamp(npc.Scale ^ 2, 0.2, 12)
end

local function giantMove(): string
	local total = 0
	for _, weight in giantWeights do
		total += weight
	end
	local roll = random:NextNumber(0, total)
	for index, weight in giantWeights do
		roll -= weight
		if roll <= 0 then
			return giantMoves[index]
		end
	end
	return "Haymaker"
end

local function strikeNpc(world: World, npc: Npc, target: Npc, now: number)
	local torso = Ragdoll.Torso(target.Rig)
	local from = npc.Rig.Root.Position
	local direction = ((torso.Position - from) * Vector3.new(1, 0, 1)).Unit
	if npc.Scale >= NpcConfig.Giant then
		local move = giantMove()
		Brain.Pose(
			world,
			npc,
			if move == "Stomp"
				then "Stomp"
				elseif move == "Sweep" then "Sweep"
				elseif move == "Throw" then "Throw"
				else "Haymaker"
		)
		if move == "Stomp" or move == "Sweep" then
			for _, other in world.Near(from, 4 * npc.Scale, nearby) do
				if other ~= npc and other.Body.Alive then
					local part = Ragdoll.Torso(other.Rig)
					local push = ((part.Position - from).Unit + Vector3.new(0, 0.5, 0)) * 40
					world.Hit(other, part, Body.Blunt, power(npc, NpcConfig.StompPower / 4), push * 40, nil)
				end
			end
		elseif move == "Throw" then
			world.Ragdoll(target, now, 2)
			local throw = direction * NpcConfig.GiantThrow[1] + Vector3.new(0, NpcConfig.GiantThrow[2], 0)
			world.Push(target, torso, throw * math.sqrt(npc.Scale))
		else
			world.Hit(target, torso, Body.Blunt, power(npc, 9), direction * 1100 * npc.Scale, nil)
		end
	else
		Brain.Pose(
			world,
			npc,
			if npc.Scale <= NpcConfig.Mini and random:NextNumber() < 0.5
				then "Kick"
				elseif random:NextNumber() < 0.5 then "Jab"
				else "Hook"
		)
		world.Hit(target, torso, Body.Blunt, power(npc, 8), direction * 1100, nil)
	end
	if target.Body.Conscious and target.Grudge ~= npc then
		Fight.Grudge(world, target, npc, now)
	end
end

local function chase(world: World, npc: Npc, goal: Vector3, reach: number, now: number): boolean
	local distance = Move.Distance(npc.Rig.Root.Position, goal)
	if distance > reach then
		Move.To(npc, goal, NpcConfig.JogSpeed, now)
		Brain.Pose(world, npc, nil)
		return false
	end
	Move.Stop(npc)
	Move.Face(npc, goal)
	return true
end

function Fight.Step(world: World, npc: Npc, now: number): boolean
	if npc.State == "Fight" then
		local root = playerRoot(npc.AngryAt)
		if not root or now >= npc.Until or now >= npc.AngryUntil or Body.Arms(npc.Body) == 0 then
			npc.AngryAt = nil
			npc.Swing = now + NpcConfig.FightRest
			Brain.Enter(world, npc, "Idle", "Idle", now, NpcConfig.FightRest, nil)
			Speech.Say(world, npc, "Grudge", now)
			return true
		end
		world.Set(npc, "Look", (npc.AngryAt :: Player).UserId)
		if chase(world, npc, root.Position, NpcConfig.PunchReach * npc.Scale, now) and now >= npc.StepAt then
			npc.StepAt = now + NpcConfig.PunchGap
			npc.Step += 1
			Brain.Pose(world, npc, if npc.Step % 2 == 0 then "Jab" else "Hook")
			shovePlayer(
				world,
				npc.AngryAt :: Player,
				npc.Rig.Root.Position,
				18 * npc.Scale,
				if npc.Step % 3 == 0 then 1.2 else 0
			)
		end
		return true
	elseif npc.State == "Brawl" then
		local target = npc.Grudge
		if not target or not target.Rig.Model.Parent or now >= npc.Until or now >= npc.GrudgeUntil then
			npc.Grudge = nil
			Brain.Enter(world, npc, "Idle", "Idle", now, NpcConfig.FightRest, nil)
			return true
		end
		if not target.Body.Alive or target.Mode == "Down" or target.Mode == "Dead" then
			npc.Grudge = nil
			Brain.Enter(world, npc, "Victory", "Idle", now, 4, "Cheer")
			Speech.Say(world, npc, "Victory", now, true)
			return true
		end
		world.Set(npc, "Look", -target.Id)
		local reach = NpcConfig.PunchReach * math.max(1, npc.Scale)
		if chase(world, npc, target.Rig.Root.Position, reach, now) and now >= npc.StepAt then
			npc.StepAt = now + NpcConfig.PunchGap * (if npc.Scale >= NpcConfig.Giant then 1.6 else 1)
			strikeNpc(world, npc, target, now)
		end
		return true
	end
	return false
end

local function victim(world: World, npc: Npc): (Npc?, Player?, Vector3?, number)
	local at = npc.Rig.Root.Position
	local best: Npc?, player: Player?, spot: Vector3?, gap = nil, nil, nil, NpcConfig.ZombieHunt
	for _, other in world.Near(at, NpcConfig.ZombieHunt, nearby) do
		if other ~= npc and not other.Zombie and other.Body.Alive and other.Mode ~= "Held" then
			local distance = (other.Rig.Root.Position - at).Magnitude
			if distance < gap then
				best, spot, gap = other, other.Rig.Root.Position, distance
			end
		end
	end
	for _, viewer in world.Viewers do
		local distance = (viewer.Position - at).Magnitude
		if distance < gap * 0.8 then
			best, player, spot, gap = nil, viewer.Player, viewer.Position, distance
		end
	end
	return best, player, spot, gap
end

local function bite(world: World, npc: Npc, target: Npc?, player: Player?, now: number)
	npc.Bite = now + NpcConfig.BiteGap
	Brain.Pose(world, npc, "ZombieAttack")
	if target then
		local parts = { "LeftLowerArm", "RightLowerArm", "UpperTorso", "LeftUpperLeg", "Head" }
		local part = target.Rig.Parts[parts[random:NextInteger(1, #parts)]] or Ragdoll.Torso(target.Rig)
		world.Hit(target, part, Body.Bullet, 12, Vector3.zero, nil)
		Body.StartInfection(target.Body)
		Speech.Say(world, target, "Bitten", now, true)
	elseif player then
		shovePlayer(world, player, npc.Rig.Root.Position, 12, 0)
	end
end

local function pounce(world: World, npc: Npc, target: Npc?, player: Player?, spot: Vector3, now: number)
	local spec = if npc.Runner then NpcConfig.RunnerPounce else NpcConfig.WalkerPounce
	npc.Pounce = now + spec[2]
	Brain.Pose(world, npc, "Pounce")
	local root = npc.Rig.Root
	local direction = ((spot - root.Position) * Vector3.new(1, 0, 1)).Unit
	task.delay(spec[3], function()
		if not root.Parent or not npc.Body.Alive then
			return
		end
		world.Push(npc, root, direction * spec[4] + Vector3.new(0, spec[5], 0))
		task.delay(0.45, function()
			if
				target
				and target.Rig.Model.Parent
				and (target.Rig.Root.Position - root.Position).Magnitude < 4
			then
				world.Knock(target, NpcConfig.PounceDown, os.clock())
				world.Push(target, Ragdoll.Torso(target.Rig), direction * NpcConfig.PounceShove * 0.4)
				Body.StartInfection(target.Body)
			elseif player then
				local their = playerRoot(player)
				if their and (their.Position - root.Position).Magnitude < 5 then
					shovePlayer(world, player, root.Position, 30, NpcConfig.PounceDown)
				end
			end
		end)
	end)
end

function Fight.Zombie(world: World, npc: Npc, now: number)
	local target, player, spot, distance = victim(world, npc)
	if not spot then
		if npc.State ~= "Shamble" or now >= npc.Until then
			npc.Home = Move.Near(npc.Rig.Root.Position, 20)
			Brain.Enter(world, npc, "Shamble", "Wander", now, 8, nil)
		end
		Move.To(npc, npc.Home or npc.Rig.Root.Position, NpcConfig.ZombieSpeed, now)
		Speech.Ambient(npc, "Zombie", now)
		return
	end
	if npc.State ~= "Hunt" then
		Brain.Enter(world, npc, "Hunt", "Chase", now, nil, nil)
		Speech.Say(world, npc, "Zombie", now, true)
	end
	Speech.Ambient(npc, "Zombie", now)
	world.Set(npc, "Look", if target then -target.Id elseif player then player.UserId else 0)
	local spec = if npc.Runner then NpcConfig.RunnerPounce else NpcConfig.WalkerPounce
	local legs = Body.Gait(npc.Body)
	if distance <= NpcConfig.BiteReach * npc.Scale then
		Move.Stop(npc)
		if now >= npc.Bite then
			bite(world, npc, target, player, now)
		end
		return
	end
	if legs ~= "Crawl" and legs ~= "Worm" and distance <= spec[1] and now >= npc.Pounce then
		pounce(world, npc, target, player, spot :: Vector3, now)
		return
	end
	Brain.Pose(world, npc, if legs == "Crawl" or legs == "Worm" then "ZombieCrawl" else nil)
	Move.To(npc, spot :: Vector3, NpcConfig.ZombieSpeed, now)
end

return Fight
