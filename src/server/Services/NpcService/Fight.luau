--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Arms = require(script.Parent.Arms)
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

local function viewerOf(world: World, player: Player): Types.Viewer?
	for _, viewer in world.Viewers do
		if viewer.Player == player then
			return viewer
		end
	end
	return nil
end

local function shovePlayer(world: World, player: Player, from: Vector3, power: number, topple: number)
	local root = playerRoot(player)
	local viewer = viewerOf(world, player)
	if not root or not viewer or not viewer.HurtMe then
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

local downModes: { [string]: boolean } = { Down = true, Dead = true, Held = true, Frozen = true }
local moveNames = { "Jab", "Hook", "Kick", "Haymaker", "Shove" }
local dodges = { "DodgeLeft", "DodgeRight", "DodgeBack" }

local function tired(npc: Npc, now: number): number
	local level = npc.Hits.Tire or 0
	local last = npc.Hits.TireAt or now
	level = math.max(0, level - (now - last) * NpcConfig.TireRecover)
	npc.Hits.Tire, npc.Hits.TireAt = level, now
	return level
end

local reactions: { [string]: boolean } =
	{ Hold = true, Dazed = true, Hop = true, Stumble = true, Kneel = true }

local function fighter(npc: Npc): boolean
	return npc.Role == "Puncher" or npc.Role == "Brute" or npc.Role == "Armed"
end

local function brawler(world: World, npc: Npc): boolean
	local owner = npc.Spawner
	if owner then
		return world.Brawlers[owner] == true
	end
	local at = npc.Rig.Root.Position
	local nearest: Types.Viewer?, gap = nil, math.huge
	for _, viewer in world.Viewers do
		local distance = (viewer.Position - at).Magnitude
		if distance < gap then
			nearest, gap = viewer, distance
		end
	end
	return nearest ~= nil and nearest.Brawl
end

local function enrage(world: World, npc: Npc, player: Player, now: number)
	npc.AngryAt, npc.AngryUntil = player, now + NpcConfig.AngrySeconds
	npc.Anger = math.min(100, npc.Anger + 40)
	if (reactions[npc.State] or npc.State == "GetUp") and now < npc.Until then
		npc.AngryUntil = npc.Until + NpcConfig.AngrySeconds
		return
	end
	Brain.Enter(world, npc, "Fight", "Chase", now + npc.Delay, NpcConfig.FightSeconds, nil)
	Speech.Say(world, npc, "Fight", now, true)
end

local function armed(npc: Npc): boolean
	return npc.Role == "Armed" and not npc.Body.Limbs.RightArm.Severed
end

local function pickMove(npc: Npc, target: Npc?): string
	local bare = Arms.Move(npc)
	if bare and random:NextNumber() < 0.5 then
		return bare
	elseif armed(npc) then
		return if random:NextNumber() < 0.6 then "Hook" else "Haymaker"
	end
	local total = 0
	local weights: { number } = {}
	local legs = Body.Gait(npc.Body) == ""
	for index, name in moveNames do
		local weight = NpcConfig.Moves[name].Weight
		if name == "Kick" and not legs then
			weight = 0
		elseif name == "Haymaker" and target and (target.Hits.Stagger or 0) > os.clock() then
			weight += 3
		end
		weights[index] = weight
		total += weight
	end
	local roll = random:NextNumber(0, total)
	for index, weight in weights do
		roll -= weight
		if roll <= 0 and weight > 0 then
			return moveNames[index]
		end
	end
	return "Jab"
end

local function crowd(world: World, at: Vector3, kind: string)
	local reacted = 0
	for _, other in world.Near(at, NpcConfig.SpectateRange, nearby) do
		if reacted >= 6 then
			break
		end
		local watching = other.State == "Spectate" or other.State == "Film" or other.State == "Look"
		if
			watching
			and other.Body.Conscious
			and random:NextNumber() < (if kind == "Down" then 0.7 else 0.3)
		then
			reacted += 1
			task.delay(other.Delay + random:NextNumber(0, 0.4), function()
				if other.Rig.Model.Parent and other.Body.Conscious and not downModes[other.Mode] then
					if kind == "Hit" then
						world.Act(other, "Wince")
					else
						Brain.Cheer(world, other)
					end
				end
			end)
		end
	end
end

function Fight.Provoke(world: World, npc: Npc, player: Player, now: number, eager: boolean?)
	if npc.Zombie or not npc.Body.Conscious or npc.Boxer or npc.Mode == "Crawl" then
		return
	end
	if now - npc.HitAt > 10 then
		npc.Strikes = 0
	end
	npc.Strikes += 1
	local viewer = viewerOf(world, player)
	local rallies = viewer ~= nil and viewer.Fighters
	local quick = eager
		or npc.Role == "Armed"
		or (rallies and fighter(npc))
		or (viewer ~= nil and viewer.FightBack)
	if npc.Strikes < (if quick then 1 else NpcConfig.FightHits) or now < npc.Swing then
		return
	end
	if Body.Arms(npc.Body) == 0 then
		Brain.Scare(world, npc, npc.Rig.Root.Position, 60, now)
		return
	end
	local limit = NpcConfig.Attackers + (if eager then 1 else 0)
	if attackers(world, player) >= limit then
		return
	end
	enrage(world, npc, player, now)
	if not rallies then
		return
	end
	for _, other in world.Near(npc.Rig.Root.Position, NpcConfig.FighterRange, nearby) do
		local free = other ~= npc and other.AngryAt == nil and Brain.Calm(other) and other.Body.Conscious
		if free and fighter(other) and Body.Arms(other.Body) > 0 and attackers(world, player) < limit then
			enrage(world, other, player, now)
		end
	end
end

function Fight.Grudge(world: World, npc: Npc, other: Npc, now: number)
	if npc == other or npc.Zombie or other.Zombie or not npc.Body.Conscious or npc.Mode == "Crawl" then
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
	local weapon = if armed(npc) then NpcConfig.ArmedPower else 1
	return base * weapon * math.clamp(npc.Scale ^ 2, 0.2, 12)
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

local function defended(
	world: World,
	npc: Npc,
	target: Npc,
	name: string,
	part: BasePart,
	toward: Vector3,
	landed: number
): boolean
	local spec = NpcConfig.Moves[name]
	local aware = target.Body.Conscious
		and not downModes[target.Mode]
		and (target.Hits.Stagger or 0) < landed
		and target.Rig.Root.CFrame.LookVector:Dot(-toward) > -0.2
	if not aware then
		return false
	end
	local spent = tired(target, landed) / 100
	local roll = random:NextNumber()
	local dodge = NpcConfig.DodgeChance * (1 - 0.6 * spent) * (if name == "Jab" then 0.6 else 1)
	local block = if Body.Arms(target.Body) > 0 then NpcConfig.BlockChance * (1 - 0.4 * spent) else 0
	if roll < dodge then
		local duck = (name == "Hook" or name == "Haymaker") and random:NextNumber() < 0.4
		world.Act(target, if duck then "Duck" else dodges[random:NextInteger(1, #dodges)])
		target.Hits.Tire = math.min(100, spent * 100 + 3)
		target.StepAt = math.min(target.StepAt, landed + 0.3)
		crowd(world, part.Position, "Dodge")
		return true
	elseif roll < dodge + block then
		world.Act(target, "Block")
		local arm = target.Rig.Parts.RightLowerArm or part
		world.Hit(target, arm, Body.Blunt, power(npc, spec.Power * 0.25), toward * spec.Push * 0.3, nil)
		return true
	end
	return false
end

local function struckPart(target: Npc, name: string, part: BasePart): BasePart
	local parts = target.Rig.Parts
	local pick = random:NextNumber()
	if name == "Kick" or (pick >= 0.3 and pick < 0.45) then
		return parts.LowerTorso or part
	elseif pick < 0.3 then
		return parts.Head or part
	end
	return part
end

local function landed(
	world: World,
	npc: Npc,
	target: Npc,
	name: string,
	part: BasePart,
	toward: Vector3,
	at: number
)
	local spec = NpcConfig.Moves[name]
	local spent = tired(target, at) / 100
	local struck = struckPart(target, name, part)
	world.Hit(target, struck, Body.Blunt, power(npc, spec.Power), toward * spec.Push, nil)
	local effects = world.Services.FxService
	if effects then
		effects:Emit(Wire.Thud, struck.Position, -toward, spec.Power / 5)
	end
	if (target.Hits.TakenAt or 0) < at - NpcConfig.StaggerWindow then
		target.Hits.Taken = 0
	end
	local taken = (target.Hits.Taken or 0) + 1
	target.Hits.Taken, target.Hits.TakenAt = taken, at
	local reeling = taken >= NpcConfig.StaggerHits
	local standing = not downModes[target.Mode]
	local floored = spec.Down > 0
		and (reeling or spent > 0.5 or target.Body.Pain > 30)
		and random:NextNumber() < 0.6
	if floored and target.Body.Alive and standing then
		target.Hits.Taken = 0
		world.Knock(target, spec.Down + random:NextNumber(0, 1.5), at)
		crowd(world, part.Position, "Down")
	elseif reeling and target.Body.Conscious and standing then
		target.Hits.Taken = 0
		target.Hits.Stagger = at + NpcConfig.StaggerSeconds
		target.StepAt = math.max(target.StepAt, at + NpcConfig.StaggerSeconds + 0.2)
		world.Act(target, "Stumble")
		crowd(world, part.Position, "Hit")
	elseif spec.Power >= 8 then
		crowd(world, part.Position, "Hit")
	end
end

local function resolve(world: World, npc: Npc, target: Npc, name: string, direction: Vector3)
	if not target.Rig.Model.Parent or not npc.Rig.Model.Parent or downModes[npc.Mode] then
		return
	end
	if not npc.Body.Conscious or not target.Body.Alive then
		return
	end
	local at = os.clock()
	local part = Ragdoll.Torso(target.Rig)
	local offset = (part.Position - npc.Rig.Root.Position) * Vector3.new(1, 0, 1)
	if offset.Magnitude > (NpcConfig.PunchReach + 1.2) * math.max(1, npc.Scale) then
		return
	end
	local toward = if offset.Magnitude > 0.1 then offset.Unit else direction
	if not defended(world, npc, target, name, part, toward, at) then
		landed(world, npc, target, name, part, toward, at)
	end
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
		local name = pickMove(npc, target)
		local spec = NpcConfig.Moves[name]
		local weary = tired(npc, now)
		npc.Hits.Tire = math.min(100, weary + spec.Tire)
		npc.StepAt = now + spec.Gap * (1 + weary / 100) * random:NextNumber(0.9, 1.25)
		world.Act(npc, name)
		task.delay(spec.Wind, function()
			resolve(world, npc, target, name, direction)
		end)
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
	Brain.Pose(world, npc, "FightStance")
	return true
end

local function rival(world: World, npc: Npc): Npc?
	local at = npc.Rig.Root.Position
	local best: Npc?, gap = nil, NpcConfig.BrawlRange
	for _, other in world.Near(at, NpcConfig.BrawlRange, nearby) do
		local fit = other ~= npc
			and other.Body.Alive
			and other.Body.Conscious
			and not other.Zombie
			and other.Boxer == nil
			and not downModes[other.Mode]
			and brawler(world, other)
		if fit then
			local distance = (other.Rig.Root.Position - at).Magnitude
			if distance < gap then
				best, gap = other, distance
			end
		end
	end
	return best
end

function Fight.Step(world: World, npc: Npc, now: number): boolean
	if Arms.Think(world, npc, now) then
		return true
	end
	local angry = npc.AngryAt ~= nil and now < npc.AngryUntil and now >= npc.Swing
	local held = (reactions[npc.State] or npc.State == "GetUp") and now < npc.Until
	if angry and npc.State ~= "Fight" and not held then
		Brain.Enter(world, npc, "Fight", "Chase", now, NpcConfig.FightSeconds, nil)
		Speech.Say(world, npc, "Fight", now, true)
	end
	if npc.Grudge == nil and Brain.Calm(npc) and now >= (npc.Hits.BrawlAt or 0) and brawler(world, npc) then
		npc.Hits.BrawlAt = now + NpcConfig.BrawlRest
		local other = rival(world, npc)
		if other and Body.Arms(npc.Body) > 0 then
			Fight.Grudge(world, npc, other, now)
		end
	end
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
		if Arms.Fight(world, npc, Arms.Player(world, npc.AngryAt :: Player, root), now) then
			return true
		end
		if chase(world, npc, root.Position, NpcConfig.PunchReach * npc.Scale, now) and now >= npc.StepAt then
			local name = pickMove(npc, nil)
			local spec = NpcConfig.Moves[name]
			local weary = tired(npc, now)
			npc.Hits.Tire = math.min(100, weary + spec.Tire)
			npc.StepAt = now + spec.Gap * (1 + weary / 100) * random:NextNumber(0.95, 1.3)
			world.Act(npc, name)
			local foe = npc.AngryAt :: Player
			task.delay(spec.Wind, function()
				local their = playerRoot(foe)
				if not their or not npc.Rig.Model.Parent or downModes[npc.Mode] or not npc.Body.Conscious then
					return
				end
				local from = npc.Rig.Root.Position
				local gap = ((their.Position - from) * Vector3.new(1, 0, 1)).Magnitude
				if gap <= (NpcConfig.PunchReach + 1) * npc.Scale then
					local weapon = if armed(npc) then NpcConfig.ArmedShove else 1
					shovePlayer(world, foe, from, spec.Shove * npc.Scale * weapon, spec.Down * 0.5 * weapon)
				end
			end)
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
		if Arms.Fight(world, npc, Arms.Npc(target), now) then
			return true
		end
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
	world.Act(npc, "ZombieAttack")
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
	world.Act(npc, "Pounce")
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

Arms.Hooks.Shove = shovePlayer
Arms.Hooks.Grudge = Fight.Grudge
Arms.Hooks.Defended = defended
Arms.Hooks.Provoke = Fight.Provoke

return Fight
