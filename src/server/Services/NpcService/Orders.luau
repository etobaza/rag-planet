--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Talk = require(ReplicatedStorage.Sandbox.Talk)
local Brain = require(script.Parent.Brain)
local Care = require(script.Parent.Care)
local Fight = require(script.Parent.Fight)
local Memory = require(script.Parent.Memory)
local Move = require(script.Parent.Move)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

local Orders = {}
local random = Random.new()
local nearby: { Npc } = {}
local obedience: { [string]: number } = {
	Dry = 0.5,
	Nervous = 0.6,
	Tough = 0.35,
	Kind = 0.72,
	Joker = 0.55,
	Grump = 0.3,
	Showoff = 0.62,
	Dreamer = 0.55,
}
local risky: { [string]: number } =
	{ Fight = 0.25, FightMe = 0.3, PlayDead = 0.1, Lie = 0.1, Jump = 0.05, Hide = 0.05 }
local legOrders: { [string]: boolean } = {
	Follow = true,
	Come = true,
	Go = true,
	Run = true,
	Hide = true,
	Jump = true,
	Dance = true,
	Stand = true,
	Spin = true,
	LineUp = true,
	Scatter = true,
	GetOut = true,
	StandOn = true,
	GetIn = true,
	Hug = true,
}
local armOrders: { [string]: boolean } = {
	Wave = true,
	Clap = true,
	Point = true,
	HandsUp = true,
	Salute = true,
	Flex = true,
	Hug = true,
	ThumbsUp = true,
	PickUp = true,
	Bring = true,
	PullOut = true,
	Help = true,
	Fight = true,
	FightMe = true,
	Crawl = true,
}
local poses: { [string]: { any } } = {
	Dance = { "Dance", 8, "Dancing" },
	Kneel = { "Kneel", 10, "Obey" },
	Sit = { "SitGround", 30, "Obey" },
	HandsUp = { "HandsUp", 6, "Obey" },
	Wave = { "Wave", 2.2, "Hello" },
	Clap = { "Clap", 4, "Cheer" },
	Point = { "Point", 3, "Obey" },
	Stretch = { "", 2.6, "Stretch" },
	Scream = { "Scream", 2, "Scream" },
	Laugh = { "Laugh", 3, "Laugh" },
	Cry = { "Cry", 4, "Cry" },
	Cheer = { "Cheer", 4, "Cheer" },
	Salute = { "", 2.2, "Obey" },
	Bow = { "", 2.3, "Obey" },
	Flex = { "", 2.4, "Brave" },
	Pray = { "ClaspHands", 6, "Obey" },
	Crawl = { "Crawl", 8, "Crawl" },
	Sing = { "Talk2", 6, "Sing" },
}
local socials: { [string]: string } = {
	Hello = "Hello",
	Bye = "Bye",
	Thanks = "Flattered",
	Compliment = "Flattered",
	Insult = "Insulted",
	Threat = "Threatened",
	Love = "Love",
	Yes = "Nod",
	No = "Shrug",
	Laugh = "Laugh",
	Joke = "Laugh",
	Cheer = "Cheer",
	Calm = "Calming",
	Hug = "Love",
}
local questions: { [string]: string } = {
	Name = "Name",
	WhoAreYou = "Name",
	Like = "Like",
	Favorite = "Like",
	Where = "Where",
	Doing = "DoingNothing",
	Age = "Age",
	TellJoke = "Joke",
	Why = "Why",
	Hungry = "Shrug",
}

local function busy(npc: Npc): boolean
	local body = npc.Body
	local model = npc.Rig.Model
	return npc.HeldBy ~= nil
		or npc.Holder ~= nil
		or body.Burning > 0
		or body.Submerged > 0
		or body.Frozen > 0
		or npc.Mode == "Down"
		or npc.Mode == "Stuck"
		or model:GetAttribute("Pinned") == true
		or model:GetAttribute("Cuffed") == true
		or model:GetAttribute("Chained") == true
end

local function able(npc: Npc, order: string): boolean
	local gait = Body.Gait(npc.Body)
	if legOrders[order] and (gait == "Crawl" or gait == "Worm") then
		return false
	end
	if armOrders[order] and Body.Arms(npc.Body) == 0 then
		return false
	end
	return order ~= "StandOn"
		and order ~= "GetIn"
		and order ~= "PickUp"
		and order ~= "Drop"
		and order ~= "Swim"
end

local function obeys(npc: Npc, player: Player, order: string, intent: Talk.Intent): boolean
	local entry = Memory.Get(npc, player)
	local chance = obedience[npc.Traits.Persona] or 0.5
	chance += entry.Trust * 0.5 + npc.Fear / 100 * 0.4 - npc.Anger / 100 * 0.5
	chance += (if entry.Friend then 0.35 else 0) + (if intent.Polite then 0.1 else 0) - (if intent.Rude
		then 0.15
		else 0)
	chance -= (risky[order] or 0) + npc.Pride * 0.2
	if npc.Traits.Persona == "Showoff" and (order == "Dance" or order == "Flex" or order == "Jump") then
		chance += 0.3
	end
	return random:NextNumber() < chance
end

local function emote(
	world: World,
	npc: Npc,
	pose: string,
	seconds: number,
	now: number,
	target: (() -> Vector3?)?
)
	Move.Stop(npc)
	npc.Emote, npc.EmoteUntil, npc.EmoteTarget = pose, now + seconds, target
	Brain.Enter(world, npc, "Emote", "Idle", now, seconds, pose)
end

Orders.Emote = emote

local function emoting(world: World, npc: Npc, now: number)
	local target = npc.EmoteTarget
	local point = if target then target() else nil
	if now >= npc.EmoteUntil or (target and not point) then
		npc.Emote, npc.EmoteTarget = "", nil
		Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
	elseif point then
		Move.Face(npc, point)
	end
end

local function viewerRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function spin(npc: Npc)
	local root = npc.Rig.Root
	for step = 1, 4 do
		task.delay(step * 0.2, function()
			if root.Parent and not root.Anchored then
				root.CFrame *= CFrame.Angles(0, math.pi / 2, 0)
			end
		end)
	end
end

local function nearestPatient(world: World, npc: Npc): Npc?
	local best, gap = nil, 60
	for _, other in world.Npcs do
		if other ~= npc and Care.Wants(other) then
			local distance = Move.Distance(other.Rig.Root.Position, npc.Rig.Root.Position)
			if distance < gap then
				best, gap = other, distance
			end
		end
	end
	return best
end

local function rival(world: World, npc: Npc): Npc?
	local best, gap = nil, 30
	for _, other in world.Near(npc.Rig.Root.Position, 30, nearby) do
		if other ~= npc and other.Body.Alive and other.Body.Conscious and not other.Zombie then
			local distance = Move.Distance(other.Rig.Root.Position, npc.Rig.Root.Position)
			if distance < gap then
				best, gap = other, distance
			end
		end
	end
	return best
end

local function travel(world: World, npc: Npc, state: string, goal: Vector3, seconds: number, now: number)
	npc.Home = goal
	Brain.Enter(world, npc, state, "Wander", now, seconds, nil)
end

local actions: { [string]: (World, Npc, Player, number, number) -> string? } = {
	Follow = function(world, npc, player, now)
		npc.Follow, npc.FollowUntil = player, now + 60
		Brain.Enter(world, npc, "Follow", "Follow", now, 60, nil)
		return "Follow"
	end,
	Come = function(world, npc, player, now)
		npc.Follow, npc.FollowUntil = player, now + 15
		Brain.Enter(world, npc, "Come", "Follow", now, 15, nil)
		return "Obey"
	end,
	Go = function(world, npc, player, now)
		local root = viewerRoot(player)
		local from = if root then root.Position else npc.Rig.Root.Position
		travel(world, npc, "Go", Move.Away(npc, npc.Rig.Root.Position, from, 30), 12, now)
		return "Obey"
	end,
	Run = function(world, npc, player, now)
		local root = viewerRoot(player)
		local from = if root then root.Position else npc.Rig.Root.Position
		travel(world, npc, "Run", Move.Away(npc, npc.Rig.Root.Position, from, 40), 10, now)
		return "Obey"
	end,
	Hide = function(world, npc, player, now)
		local root = viewerRoot(player)
		local from = if root then root.Position else npc.Rig.Root.Position
		travel(world, npc, "Hide", Move.Away(npc, npc.Rig.Root.Position, from, 40), 10, now)
		return "Hide"
	end,
	Jump = function(_world, npc)
		npc.Rig.Humanoid.Jump = true
		npc.Air = -2
		return "Obey"
	end,
	Turn = function(_world, npc)
		local root = npc.Rig.Root
		if not root.Anchored then
			root.CFrame *= CFrame.Angles(0, math.pi, 0)
		end
		return "Obey"
	end,
	Spin = function(_world, npc)
		spin(npc)
		return "Dancing"
	end,
	Lie = function(world, npc, _player, now)
		world.Ragdoll(npc, now, 10)
		return "PlayDead"
	end,
	PlayDead = function(world, npc, _player, now)
		world.Ragdoll(npc, now, 10)
		return "PlayDead"
	end,
	Sleep = function(world, npc, _player, now)
		world.Ragdoll(npc, now, 12)
		return "Yawn"
	end,
	WakeUp = function(_world, npc)
		npc.Body.Daze = 0
		return "Yawn"
	end,
	Stand = function(world, npc, _player, now)
		npc.Emote, npc.EmoteUntil = "", 0
		Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
		return "Obey"
	end,
	Stop = function(world, npc, _player, now)
		npc.Follow, npc.Emote, npc.EmoteUntil, npc.AngryAt, npc.Grudge = nil, "", 0, nil, nil
		Move.Stop(npc)
		Brain.Enter(world, npc, "Idle", "Idle", now, 3, nil)
		return "Obey"
	end,
	Stay = function(world, npc, _player, now)
		npc.Follow = nil
		Move.Stop(npc)
		Brain.Enter(world, npc, "Stay", "Idle", now, 60, nil)
		return "Stay"
	end,
	Wait = function(world, npc, _player, now)
		npc.Follow = nil
		Move.Stop(npc)
		Brain.Enter(world, npc, "Stay", "Idle", now, 30, nil)
		return "Stay"
	end,
	Freeze = function(world, npc, _player, now)
		Move.Stop(npc)
		Brain.Enter(world, npc, "Stay", "Idle", now, 10, nil)
		return "Obey"
	end,
	Fight = function(world, npc, _player, now)
		local other = rival(world, npc)
		if not other then
			return "Shrug"
		end
		Fight.Grudge(world, npc, other, now)
		return "Brave"
	end,
	FightMe = function(world, npc, player, now)
		npc.Strikes = NpcConfig.FightHits
		npc.Swing = 0
		Fight.Provoke(world, npc, player, now, true)
		return if npc.State == "Fight" then "Brave" else "RefuseScared"
	end,
	Help = function(world, npc, _player, now)
		local patient = nearestPatient(world, npc)
		if not patient then
			return "Shrug"
		end
		npc.Task, npc.Patient = "Help", patient
		Brain.Enter(world, npc, "Help", "Help", now, nil, nil)
		return "Obey"
	end,
	Bring = function(world, npc, _player, now)
		local patient = nearestPatient(world, npc)
		if not patient then
			return "Confused"
		end
		npc.Task, npc.Patient = "Help", patient
		Brain.Enter(world, npc, "Help", "Help", now, nil, nil)
		return "Obey"
	end,
	HelpMe = function(world, npc, player, now)
		npc.Task, npc.Target, npc.Step = "HelpPlayer", player, 0
		Brain.Enter(world, npc, "HelpPlayer", "Help", now, 30, nil)
		return "HelpPlayer"
	end,
	PullOut = function(_world, npc)
		local done, failed = Body.PullOut(npc.Body, nil)
		return if not done then "Shrug" elseif failed then "Agony" else "PullOut"
	end,
	Look = function(world, npc, player, now)
		world.Set(npc, "Look", player.UserId)
		npc.LookAt = now + 5
		return "Obey"
	end,
	LookUp = function(world, npc)
		world.Set(npc, "Look", 0)
		return "Wow"
	end,
	Quiet = function(_world, npc, _player, now)
		npc.Hush = now + 60
		return "Hush"
	end,
	Calm = function(_world, npc)
		npc.Fear, npc.Anger = 0, 0
		return "Calming"
	end,
	Nod = function(world, npc, _player, now)
		emote(world, npc, "Nod", 1.2, now)
		return "Nod"
	end,
	ThumbsUp = function()
		return "Nod"
	end,
	Shrug = function(world, npc, _player, now)
		emote(world, npc, "Shrug", 1.5, now)
		return "Shrug"
	end,
	Warn = function(world, npc)
		for _, other in world.Near(npc.Rig.Root.Position, NpcConfig.WitnessRange, nearby) do
			if other ~= npc then
				other.Fear = math.min(100, other.Fear + 25)
				world.Set(other, "Look", -npc.Id)
			end
		end
		return "Warned"
	end,
	GetOut = function(world, npc, player, now)
		local root = viewerRoot(player)
		local from = if root then root.Position else npc.Rig.Root.Position
		travel(world, npc, "Go", Move.Away(npc, npc.Rig.Root.Position, from, 35), 12, now)
		return "Obey"
	end,
	Scatter = function(world, npc, player, now)
		local root = viewerRoot(player)
		local from = if root then root.Position else npc.Rig.Root.Position
		travel(world, npc, "Run", Move.Away(npc, npc.Rig.Root.Position, from, 25), 8, now)
		return "Scream"
	end,
	LineUp = function(world, npc, player, now)
		local root = viewerRoot(player)
		if not root then
			return "Confused"
		end
		local slot = (npc.Id % 8) - 3.5
		local spot = root.Position + root.CFrame.LookVector * 10 + root.CFrame.RightVector * slot * 3
		travel(world, npc, "LineUp", spot, 15, now)
		return "Obey"
	end,
	Hug = function(world, npc, player, now)
		npc.Follow, npc.FollowUntil = player, now + 8
		Brain.Enter(world, npc, "Come", "Follow", now, 8, nil)
		return "Love"
	end,
	Free = function(_world, npc)
		local model = npc.Rig.Model
		if model:GetAttribute("Cuffed") or model:GetAttribute("Chained") then
			return "Effort"
		end
		return "Shrug"
	end,
}

local function perform(world: World, npc: Npc, player: Player, order: string, now: number): string
	local pose = poses[order]
	if npc.Carried and (pose or actions[order]) then
		Care.Release(world, npc)
	end
	if pose then
		emote(world, npc, pose[1] :: string, pose[2] :: number, now)
		if pose[1] == "" then
			world.Act(npc, order)
		end
		return pose[3] :: string
	end
	local action = actions[order]
	if action then
		return action(world, npc, player, now, 0) or "Obey"
	end
	return "Confused"
end

local function order(
	world: World,
	npc: Npc,
	player: Player,
	name: string,
	intent: Talk.Intent,
	now: number
): string
	local entry = Memory.Get(npc, player)
	local chosen: string = if name == "Again" then entry.Order else name
	if chosen == "" then
		return "Confused"
	end
	name = chosen
	if not able(npc, name) then
		return "Cant"
	end
	if not obeys(npc, player, name, intent) then
		npc.Pride = math.min(1, npc.Pride + 0.1)
		return if npc.Fear > 40 or npc.Traits.Persona == "Nervous" then "RefuseScared" else "Refuse"
	end
	entry.Order = name
	npc.OrderBy = player
	Memory.Talked(npc, player, 0.03)
	return perform(world, npc, player, name, now)
end

local function social(npc: Npc, player: Player, name: string): string
	local entry = Memory.Get(npc, player)
	if name == "Sorry" then
		local forgive = entry.Score > -2 and npc.Traits.Persona ~= "Grump"
		if forgive then
			entry.Score = math.min(3, entry.Score + 1)
			npc.Anger = 0
		end
		return if forgive then "Forgive" else "Unforgiving"
	elseif name == "Insult" then
		npc.Anger = math.min(100, npc.Anger + 30)
		Memory.Talked(npc, player, -0.15)
	elseif name == "Threat" then
		npc.Fear = math.min(100, npc.Fear + 40)
		Memory.Talked(npc, player, -0.2)
	elseif name == "Compliment" or name == "Thanks" or name == "Love" then
		Memory.Talked(npc, player, 0.1)
	elseif name == "Hug" and Memory.Wary(npc, player) then
		return "NotFriends"
	else
		Memory.Talked(npc, player, 0.02)
	end
	if name == "Joke" and npc.Traits.Persona ~= "Joker" and random:NextNumber() < 0.5 then
		return "Shrug"
	end
	if name == "Calm" then
		npc.Fear = 0
	end
	return socials[name] or "Confused"
end

local function question(world: World, npc: Npc, player: Player, name: string, now: number): string
	local entry = Memory.Get(npc, player)
	Memory.Talked(npc, player, 0.02)
	if name == "HowAreYou" or name == "AreYouOkay" then
		return if Body.Trouble(npc.Body) > 0 or npc.Body.Pain > 25 then "FeelingBad" else "Feeling"
	elseif name == "WhatHappened" or name == "WhoHurt" then
		local hurter = npc.LastHurtBy
		local recent = hurter and now - npc.HitAt < NpcConfig.LieWindow
		if recent and hurter == player and (npc.Fear > 30 or entry.Friend) then
			return "Lie"
		end
		if hurter and recent then
			world.Set(npc, "Look", hurter.UserId)
		end
		return "WhatHappened"
	elseif name == "Friends" then
		return if entry.Friend then "Friends" else "NotFriends"
	elseif name == "Scared" then
		return if npc.Fear > 30 then "Yes" else "No"
	end
	return questions[name] or "Confused"
end

function Orders.Answer(world: World, npc: Npc, player: Player, intent: Talk.Intent, now: number): string?
	if npc.Zombie or not npc.Body.Alive or not npc.Body.Conscious then
		return nil
	end
	local name = Talk.Name(intent)
	local kind = intent.Kind
	if kind == Talk.Kinds.Order then
		if busy(npc) then
			return "Busy"
		end
		return order(world, npc, player, name, intent, now)
	elseif kind == Talk.Kinds.Social then
		return social(npc, player, name)
	elseif kind == Talk.Kinds.Question then
		return question(world, npc, player, name, now)
	end
	return "Confused"
end

function Orders.Talk(world: World, npc: Npc, player: Player, intent: Talk.Intent, now: number)
	local speakers = { npc }
	if intent.Group then
		for _, other in world.Near(npc.Rig.Root.Position, 40, nearby) do
			if other ~= npc and #speakers < 12 and other.Body.Alive and not other.Zombie then
				table.insert(speakers, other)
			end
		end
	end
	local delay = NpcConfig.ReplyDelay[1] + NpcConfig.ReplyDelay[2] * intent.Words
	for index, speaker in speakers do
		local reply = Orders.Answer(world, speaker, player, intent, now)
		if reply and index <= NpcConfig.Speakers then
			local wait = delay + (index - 1) * NpcConfig.ReplyDelay[3]
			task.delay(wait, function()
				if speaker.Rig.Model.Parent then
					world.Set(speaker, "Look", player.UserId)
					Speech.Say(world, speaker, reply, os.clock(), true)
				end
			end)
		end
	end
	if intent.Kind == Talk.Kinds.Social and (intent.Rude or Talk.Name(intent) == "Threat") then
		for _, other in world.Near(npc.Rig.Root.Position, NpcConfig.WitnessRange, nearby) do
			if other ~= npc and not table.find(speakers, other) and other.Body.Conscious then
				Memory.Saw(other, player, false, now)
			end
		end
	end
	if now - npc.AskedAt > NpcConfig.AskEvery and random:NextNumber() < NpcConfig.AskChance then
		npc.AskedAt = now
		task.delay(delay + 2.5, function()
			if npc.Rig.Model.Parent and npc.Body.Conscious then
				Speech.Say(world, npc, "Ask", os.clock(), true, nil, Lines.Icon.Question)
			end
		end)
	end
end

function Orders.Step(world: World, npc: Npc, now: number): boolean
	local state = npc.State
	if state == "Emote" then
		emoting(world, npc, now)
		return true
	elseif state == "Follow" or state == "Come" then
		local player = npc.Follow
		local root = player and viewerRoot(player)
		if not root or now >= npc.FollowUntil or now >= npc.Until then
			npc.Follow = nil
			Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
			return true
		end
		local distance = Move.Distance(root.Position, npc.Rig.Root.Position)
		if distance > 5 then
			Move.To(
				npc,
				root.Position,
				if distance > 20 then NpcConfig.JogSpeed else NpcConfig.WalkSpeed * 1.3,
				now
			)
		else
			Move.Stop(npc)
			Move.Face(npc, root.Position)
			if state == "Come" then
				npc.Follow = nil
				Brain.Enter(world, npc, "Idle", "Idle", now, 4, nil)
			end
		end
		return true
	elseif state == "Stay" then
		return now < npc.Until
	elseif state == "Go" or state == "Run" or state == "Hide" or state == "LineUp" then
		local goal = npc.Home
		local speed = if state == "Run" or state == "Hide" then NpcConfig.JogSpeed else NpcConfig.WalkSpeed
		if not goal or now >= npc.Until or not Move.To(npc, goal, speed, now) or Move.Arrived(npc, 2.5) then
			npc.Home = nil
			if state == "Hide" then
				emote(world, npc, "Cower", 6, now)
			else
				Brain.Enter(world, npc, if state == "LineUp" then "Stay" else "Idle", "Idle", now, 8, nil)
			end
		end
		return true
	end
	return false
end

return Orders
