--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Benches = require(script.Parent.Benches)
local Haunts = require(script.Parent.Haunts)
local Hazards = require(script.Parent.Hazards)
local Memory = require(script.Parent.Memory)
local Move = require(script.Parent.Move)
local Recall = require(script.Parent.Recall)
local Senses = require(script.Parent.Senses)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World
type Viewer = Types.Viewer

local tune = NpcConfig.Minds
local scaryKinds = { Blast = true, Kill = true, Whiz = true, Shot = true, Crash = true }
local idleKinds = { Help = true, Car = true, Weapon = true, Siren = true, Thud = true }

local Brain = {}
local random = Random.new()
local nearby: { Npc } = {}
local calmModes = { Idle = true, Wander = true, Watch = true }
local reactions: { [string]: { any } } = {
	Head = { "Dazed", "HoldHead", 2.8, "HurtHead" },
	Chest = { "Hold", "HoldChest", 2.2, "HurtChest" },
	Belly = { "Hold", "HoldGut", 3, "HurtGut" },
	Hand = { "Hold", "HandShake", 1.8, "HurtHand" },
	Arm = { "Hold", "HoldArm", 1.6, "HurtArm" },
	Foot = { "Hop", "Hop", 3, "HurtFoot" },
	Shin = { "Stumble", "Stumble", 1.2, "HurtLeg" },
	Thigh = { "Hold", "HoldLeg", 1.6, "HurtLeg" },
}
local weaponIcons: { [string]: string } = {
	Gun = "Gun",
	Launcher = "Rocket",
	Explosive = "Bomb",
	Throw = "Knife",
	Beam = "Zap",
	Melee = "Blade",
}

local cheers = { "Cheer", "Clap", "Point", "Laugh", "Cheer" }
local fidgets = { "CheckWatch", "Yawn", "Shrug", "LookAround", "Stretch", "LookAround" }
local gazes = { "Point", "LookAround", "Clap", "LookAround", "CheckWatch", "Laugh" }
local waterStates = { Tread = true, SwimStruggle = true, Drowning = true }

function Brain.Pose(world: World, npc: Npc, pose: string?)
	world.Set(npc, "Pose", npc.Hold or (if pose == "" then nil else pose))
end

function Brain.LeaveChat(world: World, npc: Npc)
	local partner = npc.Partner
	if partner then
		npc.Partner, partner.Partner = nil, nil
		world.Chats -= 1
		world.Set(npc, "Look", 0)
		world.Set(partner, "Look", 0)
	end
end

function Brain.Enter(
	world: World,
	npc: Npc,
	state: string,
	mode: string,
	now: number,
	seconds: number?,
	pose: string?
)
	if npc.Seat and state ~= "Bench" and state ~= "ToBench" then
		Benches.Leave(world, npc, false)
	end
	if npc.State ~= state then
		if npc.State == "Chat" then
			Brain.LeaveChat(world, npc)
		end
		npc.State, npc.Since, npc.Step, npc.StepAt = state, now, 0, now
	end
	npc.Until = if seconds then now + seconds else math.huge
	if npc.Mode ~= mode then
		npc.Mode = mode
		world.Set(npc, "Mode", mode)
	end
	world.Set(npc, "State", state)
	Brain.Pose(world, npc, pose)
end

function Brain.In(npc: Npc, state: string): boolean
	return npc.State == state
end

function Brain.Rising(npc: Npc): boolean
	return npc.State == "GetUp" and os.clock() < npc.Until
end

function Brain.Calm(npc: Npc): boolean
	return calmModes[npc.Mode] == true and npc.Errand == nil and npc.Boxer == nil and not Brain.Rising(npc)
end

function Brain.Viewer(world: World, at: Vector3, limit: number): (Viewer?, number)
	local best, gap = nil, limit
	for _, viewer in world.Viewers do
		local distance = (viewer.Position - at).Magnitude
		if distance < gap then
			best, gap = viewer, distance
		end
	end
	return best, gap
end

local function look(world: World, npc: Npc, value: number)
	world.Set(npc, "Look", value)
end

Brain.Look = look

function Brain.Swim(world: World, npc: Npc, now: number): boolean
	local model = npc.Rig.Model
	if model:GetAttribute("Hazard") ~= "Water" then
		if waterStates[npc.State] then
			Brain.Enter(world, npc, "Idle", "Idle", now, 1, nil)
			Speech.Ambient(npc, "Calm", now)
		end
		return false
	end
	local stage = model:GetAttribute("HazardStage")
	local state = if stage == 3 then "Drowning" elseif stage == 2 then "SwimStruggle" else "Tread"
	if npc.State ~= state then
		Move.Stop(npc)
		local pose = if stage == 3 then "Drown" elseif stage == 2 then "SwimStruggle" else "SwimIdle"
		Brain.Enter(world, npc, state, "Stuck", now, nil, pose)
		Speech.Ambient(npc, if stage == 3 then "Drown" elseif stage == 2 then "Help" else "", now)
	end
	return true
end

local function panicChance(npc: Npc): number
	local courage = npc.Traits.Courage
	local scale = if courage >= 0.8 then 0.6 elseif courage < 0.125 then 1.25 else 1
	return scale
end

function Brain.Scare(world: World, npc: Npc, from: Vector3, amount: number, now: number)
	if npc.Zombie or not npc.Body.Conscious then
		return
	end
	npc.Fear = math.min(100, npc.Fear + amount * panicChance(npc))
	if npc.Reacting < now then
		npc.Reacting = now + npc.Delay
	end
	local busy = (npc.State == "Hold" or npc.State == "Dazed" or npc.State == "Kneel" or npc.State == "GetUp")
		and now < npc.Until
	if npc.Fear >= 40 and npc.State ~= "Panic" and npc.Errand == nil and not busy and npc.Mode ~= "Crawl" then
		local seconds = random:NextNumber(NpcConfig.PanicSeconds[1], NpcConfig.PanicSeconds[2])
			* panicChance(npc)
		Brain.Enter(world, npc, "Panic", "Flee", now + npc.Delay, seconds, nil)
		npc.Goal = nil
		npc.Path = nil
		npc.Home = Move.Away(npc, npc.Rig.Root.Position, from, NpcConfig.PanicDistance)
		Speech.Ambient(npc, "Panic", now)
		Speech.Say(world, npc, if amount > 50 then "Panic" else "Scared", now)
	end
end

function Brain.React(world: World, npc: Npc, reaction: string, part: string, power: number, now: number)
	local spec = reactions[reaction]
	if not spec or npc.Zombie or not npc.Body.Conscious or npc.Mode == "Chase" or npc.Mode == "Crawl" then
		return
	end
	npc.HitAt = now
	local count = (npc.Hits[reaction] or 0) + 1
	npc.Hits[reaction] = count
	local state, pose, seconds, line =
		spec[1] :: string, spec[2] :: string, spec[3] :: number, spec[4] :: string
	if (reaction == "Shin" and count >= 3) or (reaction == "Thigh" and count >= 2) then
		state, pose, seconds = "Kneel", "Kneel", 3
		npc.Hits[reaction] = 0
	elseif reaction == "Foot" and npc.Body.Limbs[Body.Parts[part]].Broken then
		state, pose, seconds = "Stumble", "Stumble", 1.2
	end
	if reaction == "Shin" or reaction == "Thigh" or reaction == "Foot" then
		npc.Hits.Limp = now + 6
		if reaction == "Thigh" then
			npc.Hits.ThighLimp = now + 6
		end
	end
	Move.Stop(npc)
	Brain.Enter(world, npc, state, "Hurt", now, seconds * (0.85 + power / 200), pose)
	Speech.Say(world, npc, line, now)
end

local function threat(viewer: Viewer): boolean
	return viewer.Armed
end

local function aimedAt(viewer: Viewer, at: Vector3): boolean
	local offset = at - viewer.Position
	local distance = offset.Magnitude
	if distance > NpcConfig.AimRange or distance < 1 then
		return false
	end
	return viewer.Look:Dot(offset.Unit) > math.cos(math.rad(NpcConfig.AimCone))
end

local function calmIdle(world: World, npc: Npc, now: number, seconds: number?)
	seconds = seconds or random:NextNumber(NpcConfig.IdleSeconds[1], NpcConfig.IdleSeconds[2])
	Move.Stop(npc)
	Brain.Enter(world, npc, "Idle", "Idle", now, seconds, nil)
	Speech.Ambient(npc, "Calm", now)
	if random:NextNumber() < NpcConfig.FidgetChance then
		world.Act(npc, fidgets[random:NextInteger(1, #fidgets)])
	end
end

Brain.Idle = calmIdle

function Brain.Spectate(world: World, npc: Npc, point: Vector3, seconds: number, now: number)
	Move.Stop(npc)
	Move.Face(npc, point)
	npc.Home = nil
	npc.Hits.WatchX, npc.Hits.WatchZ = point.X, point.Z
	Brain.Enter(world, npc, "Spectate", "Watch", now, seconds, nil)
	npc.StepAt = now + random:NextNumber(1, 4)
end

function Brain.Cheer(world: World, npc: Npc)
	world.Act(npc, cheers[random:NextInteger(1, #cheers)])
end

local function bench(world: World, npc: Npc, now: number): boolean
	local goal = Benches.Reserve(world, npc)
	if not goal then
		return false
	end
	npc.Home = goal
	Brain.Enter(world, npc, "ToBench", "Wander", now, 30, nil)
	return true
end

local function wander(world: World, npc: Npc, now: number)
	local from = Haunts.From(npc)
	local goal = Haunts.Spot(world.Npcs, from, NpcConfig.WanderRadius, npc)
	for _ = 1, 4 do
		if not Hazards.Feared(npc, goal, now) and not Hazards.Charge(world, goal, NpcConfig.ChargeKeep) then
			break
		end
		goal = Haunts.Spot(world.Npcs, from, NpcConfig.WanderRadius, npc)
	end
	npc.Home = goal
	Brain.Enter(
		world,
		npc,
		"Wander",
		"Wander",
		now,
		random:NextNumber(NpcConfig.WanderSeconds[1], NpcConfig.WanderSeconds[2]),
		nil
	)
end

local function attend(world: World, npc: Npc, now: number): boolean
	local view = Haunts.View(world.Npcs, npc)
	if
		not view
		or Hazards.Feared(npc, view.Spot, now)
		or Hazards.Charge(world, view.Spot, NpcConfig.ChargeKeep)
	then
		return false
	end
	npc.Home = view.Spot
	npc.Hits.WatchX, npc.Hits.WatchZ = view.Look.X, view.Look.Z
	Brain.Enter(world, npc, "Attend", "Wander", now, 40, nil)
	return true
end

local function rest(world: World, npc: Npc, now: number): boolean
	if not Haunts.Vacant(world.Npcs, npc.Rig.Root.Position, NpcConfig.TalkRoom, npc) then
		return false
	end
	Move.Stop(npc)
	local seconds = random:NextNumber(NpcConfig.SitSeconds[1], NpcConfig.SitSeconds[2])
	Brain.Enter(world, npc, "Sit", "Idle", now, seconds, "SitGround")
	Speech.Ambient(npc, "Sit", now)
	return true
end

local function gather(world: World, npc: Npc, now: number): boolean
	local other = Haunts.Company(npc, Brain.Calm)
	local spot = other and Haunts.Beside(world.Npcs, npc, other.Rig.Root.Position)
	if not spot then
		return false
	end
	npc.Home = spot
	Brain.Enter(world, npc, "Gather", "Wander", now, random:NextNumber(12, 30), nil)
	return true
end

local function mourn(world: World, npc: Npc, now: number): boolean
	local yard = world.Graveyard.Position
	if Move.Distance(npc.Rig.Root.Position, yard) > NpcConfig.GraveRange then
		return false
	end
	npc.Home = Haunts.Spot(world.Npcs, yard + Vector3.new(0, 0, 12), 10, npc)
	Brain.Enter(world, npc, "Visit", "Wander", now, 40, nil)
	return true
end

local function life(world: World, npc: Npc, now: number): boolean
	local roll = random:NextNumber()
	if roll < 0.45 then
		return attend(world, npc, now)
	elseif roll < 0.6 then
		return bench(world, npc, now)
	elseif roll < 0.7 then
		return rest(world, npc, now)
	elseif roll < 0.8 then
		npc.Home = Haunts.Spot(world.Npcs, Haunts.From(npc), NpcConfig.ViewRange, npc)
		Brain.Enter(world, npc, "View", "Wander", now, random:NextNumber(20, 40), nil)
		Speech.Ambient(npc, "View", now)
		return true
	elseif roll < 0.92 then
		return gather(world, npc, now)
	end
	return mourn(world, npc, now)
end

local function canListen(world: World, npc: Npc): boolean
	local model = npc.Rig.Model
	return npc.State == "Idle"
		and Brain.Calm(npc)
		and npc.Body.Alive
		and npc.Body.Conscious
		and not npc.Zombie
		and world.ByModel[model] == npc
		and model:GetAttribute("Busy") == nil
end

local function chat(world: World, npc: Npc, now: number): boolean
	if world.Chats >= NpcConfig.Chats or now < npc.ChatAt then
		return false
	end
	for _, other in world.Near(npc.Rig.Root.Position, NpcConfig.ChatRange, nearby) do
		if other ~= npc and canListen(world, other) and now >= other.ChatAt then
			local distance = (other.Rig.Root.Position - npc.Rig.Root.Position).Magnitude
			if distance > NpcConfig.ChatNear and distance < NpcConfig.ChatRange then
				local seconds = random:NextNumber(NpcConfig.ChatSeconds[1], NpcConfig.ChatSeconds[2])
				npc.Partner, other.Partner = other, npc
				world.Chats += 1
				for _, side in { npc, other } do
					side.ChatAt = now
						+ seconds
						+ random:NextNumber(NpcConfig.ChatCooldown[1], NpcConfig.ChatCooldown[2])
					Move.Stop(side)
					Brain.Enter(world, side, "Chat", "Idle", now, seconds, nil)
					Speech.Ambient(side, "", now)
					look(world, side, -(side.Partner :: Npc).Id)
				end
				npc.StepAt = now + random:NextNumber(0.3, 1.2)
				other.StepAt = math.huge
				return true
			end
		end
	end
	return false
end

local function listen(world: World, speaker: Npc, now: number)
	local listeners = 0
	for _, other in world.Near(speaker.Rig.Root.Position, NpcConfig.ListenRange, nearby) do
		if
			canListen(world, other)
			and (other.Rig.Root.Position - speaker.Rig.Root.Position).Magnitude <= NpcConfig.ListenRange
		then
			local untilAt = now + 2.5
			other.GlanceAt, other.LookAt = math.max(other.GlanceAt, untilAt), untilAt
			look(world, other, -speaker.Id)
			listeners += 1
			if listeners == 2 then
				break
			end
		end
	end
end

local function chatting(world: World, npc: Npc, now: number)
	local partner = npc.Partner
	if not partner or partner.State ~= "Chat" or now >= npc.Until then
		calmIdle(world, npc, now)
		return
	end
	Move.Face(npc, partner.Rig.Root.Position)
	if now >= npc.StepAt then
		npc.StepAt = math.huge
		partner.StepAt = now + random:NextNumber(1.8, 3)
		npc.Step += 1
		local key = if partner.Step == 0
			then "Chat"
			elseif random:NextNumber() < 0.3 then "Gossip"
			else "ChatReply"
		Speech.Say(world, npc, key, now, true)
		listen(world, npc, now)
		if key == "Gossip" then
			Memory.Gossip(npc, partner)
		end
	end
end

local function glance(world: World, npc: Npc, viewer: Viewer?, distance: number, now: number)
	if npc.State == "Chat" or now < npc.LookAt then
		return
	end
	if not viewer then
		look(world, npc, 0)
		return
	end
	local curious = npc.Traits.Chatty >= 0.5
	local range = NpcConfig.GlanceRange * (if curious then 1.5 else 1)
	if distance < range and now >= npc.GlanceAt then
		npc.GlanceAt = now
			+ random:NextNumber(NpcConfig.GlanceSeconds[1], NpcConfig.GlanceSeconds[2])
			+ random:NextNumber(NpcConfig.GlanceRest[1], NpcConfig.GlanceRest[2])
				/ (if curious then 1.5 else 1)
		npc.LookAt = now + random:NextNumber(NpcConfig.GlanceSeconds[1], NpcConfig.GlanceSeconds[2])
		look(world, npc, viewer.Player.UserId)
	else
		look(world, npc, 0)
	end
end

local function greet(world: World, npc: Npc, viewer: Viewer, distance: number, now: number): boolean
	local entry = Memory.Get(npc, viewer.Player)
	local friend = entry.Friend
	local reach = if friend then NpcConfig.FriendGreet[2] else 16
	local gap = if friend then NpcConfig.FriendGreet[3] elseif Memory.Warm(npc, viewer.Player) then 30 else 60
	if distance > reach or (friend and distance < NpcConfig.FriendGreet[1]) or now - entry.Greeted < gap then
		return false
	end
	if Memory.Wary(npc, viewer.Player) then
		entry.Greeted = now
		Speech.Say(world, npc, "GreetWary", now, false, nil, Lines.Icon.Eyebrow)
		return false
	end
	local mood = Recall.Mood(entry, now, tune)
	local warm = friend or mood == "Warm" or mood == "Friend"
	local chance = 0.2 + 0.2 * npc.Traits.Chatty + (if warm or mood == "Regular" then 0.25 else 0)
	entry.Greeted = now
	if random:NextNumber() > chance and not friend then
		return false
	end
	Move.Stop(npc)
	Move.Face(npc, viewer.Position)
	Brain.Enter(world, npc, "Wave", "Idle", now, NpcConfig.WaveSeconds, "Wave")
	look(world, npc, viewer.Player.UserId)
	if warm then
		local named = #entry.Episodes > 0 and random:NextNumber() < 0.6
		Speech.Say(world, npc, if named then "GreetName" else "GreetWarm", now, true, nil, Lines.Icon.Heart)
	elseif mood == "Regular" then
		Speech.Say(world, npc, "Regular", now, true)
	else
		Speech.Say(world, npc, "Greet", now, true)
	end
	return true
end

local function report(
	world: World,
	npc: Npc,
	viewer: Viewer,
	entry: Types.Memory,
	distance: number,
	now: number
): boolean
	if not npc.Bystander or now - npc.Phoned < tune.CallGap or entry.Called >= entry.Seen then
		return false
	end
	if distance < 8 or distance > NpcConfig.WitnessRange then
		return false
	end
	local deed = tune.Deeds[entry.Doing]
	local fresh = deed ~= nil and deed.Score <= -1 and now - entry.Seen < tune.WitnessFor
	if not fresh and Recall.Standing(entry) > tune.CallStanding then
		return false
	end
	npc.Phoned, entry.Called = now, now
	Move.Stop(npc)
	Move.Face(npc, viewer.Position)
	Brain.Enter(world, npc, "Film", "Idle", now, 3, "HoldItem")
	look(world, npc, viewer.Player.UserId)
	Speech.Say(world, npc, "Phone", now, true, nil, Lines.Icon.Phone)
	local law = world.Services.LawService
	if law and law.Report then
		law:Report(viewer.Player, viewer.Position, "Witness")
	end
	return true
end

local function wary(world: World, npc: Npc, viewer: Viewer?, distance: number, now: number): boolean
	local entry = viewer and npc.Memory[viewer.Player.UserId]
	if not viewer or not entry then
		return false
	end
	local mood = Recall.Mood(entry, now, tune)
	local reach = NpcConfig.WaryKeep * 1.5
	local dreaded = viewer.Tool ~= nil and viewer.Tool.Key == entry.Feared
	local panicking = npc.State == "Panic"
	if (mood == "Afraid" or dreaded) and distance < reach and not panicking then
		look(world, npc, viewer.Player.UserId)
		Speech.Say(world, npc, if dreaded then "FearTool" else "Resent", now)
		Brain.Scare(world, npc, viewer.Position, 45, now)
		return Brain.In(npc, "Panic")
	end
	if report(world, npc, viewer, entry, distance, now) then
		return true
	end
	if mood ~= "Grudge" and mood ~= "Wary" then
		return false
	end
	local keep = if viewer.Blade
			or viewer.Armed
			or mood == "Grudge"
		then NpcConfig.WaryKeep
		else NpcConfig.WaryShuffle
	if distance >= keep then
		return false
	end
	if npc.State ~= "Shuffle" then
		look(world, npc, viewer.Player.UserId)
		if mood == "Grudge" then
			Speech.Say(world, npc, "Resent", now, false)
		else
			Speech.Say(world, npc, "GreetWary", now, false, nil, Lines.Icon.Eyebrow)
		end
	end
	npc.Home = Move.Away(npc, npc.Rig.Root.Position, viewer.Position, keep + 4)
	Brain.Enter(world, npc, "Shuffle", "Alert", now, 3, nil)
	look(world, npc, viewer.Player.UserId)
	return true
end

local function alerts(world: World, npc: Npc, viewer: Viewer?, distance: number, now: number): boolean
	if not viewer or not npc.Bystander then
		return false
	end
	local at = npc.Rig.Root.Position
	if threat(viewer) and aimedAt(viewer, at) and now >= npc.HandsUpAt then
		npc.HandsUpAt = now + NpcConfig.HandsUpSeconds + NpcConfig.HandsUpCooldown
		Move.Stop(npc)
		local beg = npc.Traits.Courage < 0.55
		Brain.Enter(
			world,
			npc,
			"HandsUp",
			"Alert",
			now,
			NpcConfig.HandsUpSeconds * random:NextNumber(0.6, 1),
			"HandsUp"
		)
		look(world, npc, viewer.Player.UserId)
		local family = viewer.Tool and viewer.Tool.Family or ""
		local icon = Lines.Icon[weaponIcons[family] or "Fear"]
		Speech.Say(world, npc, if beg then "Beg" else "Weapon", now, true, nil, icon)
		return true
	end
	local speed = (viewer.Velocity * Vector3.new(1, 0, 1)).Magnitude
	if speed > NpcConfig.RushSpeed and distance < NpcConfig.RushRange then
		npc.Home = Move.Away(npc, at, viewer.Position, 6)
		Brain.Enter(world, npc, "StepAside", "Alert", now, 1.5, nil)
		look(world, npc, viewer.Player.UserId)
		Speech.Say(world, npc, "Startle", now)
		return true
	end
	local blade = viewer.Blade and distance < NpcConfig.BackOffMelee
	if (blade or (threat(viewer) and distance < 8)) and npc.Traits.Courage < 0.8 then
		npc.Home = Move.Away(npc, at, viewer.Position, NpcConfig.BackOffMelee + 4)
		Brain.Enter(world, npc, "BackOff", "Flee", now, NpcConfig.BackOffSeconds, nil)
		look(world, npc, viewer.Player.UserId)
		Speech.Say(world, npc, "BackOff", now)
		return true
	end
	return false
end

local function stimuli(world: World, npc: Npc, now: number): boolean
	if not npc.Bystander then
		return false
	end
	local root = npc.Rig.Root
	local at = root.Position
	for _, event in world.Stimuli do
		local ready = (event.At + npc.Delay <= now or event.At <= npc.Heard)
			and now - event.At < NpcConfig.StimulusLife
		if ready and event.At > npc.Reacting then
			local offset = event.Position - at
			local distance = offset.Magnitude
			local witness = distance <= event.Radius
			if witness or Senses.Heard(distance, event.Loud, tune) then
				npc.Reacting = event.At
				local by = event.By
				local deed = event.Deed
				local seen = witness and Senses.Sees(distance, offset:Dot(root.CFrame.LookVector), tune)
				if by and deed and seen and event.Victim ~= npc then
					local pal = event.Victim ~= nil and event.Victim == npc.Partner
					Memory.Witness(npc, by, deed, if pal then tune.Pal else tune.Witness, now)
				end
				local scary = scaryKinds[event.Kind] == true
				local brave = npc.Traits.Courage >= 0.55
				if scary and (witness or distance < 40) and (not brave or distance < 20) then
					Speech.Say(world, npc, if event.Kind == "Kill" then "Witness" else "Startle", now, true)
					Brain.Scare(world, npc, event.Position, if event.Kind == "Blast" then 70 else 45, now)
					return true
				end
				if event.Kind == "Spectacle" and npc.Traits.Chatty >= 0.4 then
					Move.Stop(npc)
					Move.Face(npc, event.Position)
					Brain.Enter(
						world,
						npc,
						"Film",
						"Idle",
						now,
						random:NextNumber(NpcConfig.FilmSeconds[1], NpcConfig.FilmSeconds[2]),
						"HoldItem"
					)
					Speech.Say(world, npc, "Film", now, true, nil, Lines.Icon.Phone)
					return true
				end
				Move.Stop(npc)
				Move.Face(npc, event.Position)
				local curious = npc.Traits.Chatty >= 0.5 and distance > NpcConfig.InvestigateStop
				if curious and not idleKinds[event.Kind] then
					npc.Home = event.Position + (at - event.Position).Unit * NpcConfig.InvestigateStop
					Brain.Enter(world, npc, "Investigate", "Wander", now, NpcConfig.InvestigateSeconds, nil)
					Speech.Say(world, npc, "Investigate", now)
				else
					Brain.Enter(
						world,
						npc,
						"Look",
						"Watch",
						now,
						random:NextNumber(NpcConfig.LookSeconds[1], NpcConfig.LookSeconds[2]),
						nil
					)
					local kind: string = event.Kind
					Speech.Say(world, npc, if kind == "Hurt" then "OhNo" else "Curious", now)
				end
				return true
			end
		end
	end
	return false
end

local function dangers(world: World, npc: Npc, now: number): boolean
	local at = npc.Rig.Root.Position
	local charge = Hazards.Charge(world, at, NpcConfig.ChargeKeep)
	local fear = Hazards.Inside(npc, now)
	local from = charge or (fear and fear.Position)
	if not from then
		return false
	end
	if npc.State ~= "Avoid" then
		Speech.Say(world, npc, if charge then "Warn" else "Fear", now)
	end
	npc.Home = Move.Away(npc, at, from, (if fear then fear.Radius else NpcConfig.ChargeKeep) + 6)
	Brain.Enter(world, npc, "Avoid", "Alert", now, 3, nil)
	return true
end

local function hurtWalk(world: World, npc: Npc, now: number): boolean
	local body = npc.Body
	local mood = Body.Mood(body)
	if mood == "" or mood == "Dizzy" then
		return false
	end
	Speech.Ambient(npc, mood, now)
	if body.Gut > 0 and not Brain.In(npc, "Doubled") then
		Move.Stop(npc)
		Brain.Enter(world, npc, "Doubled", "Hurt", now, 5, "DoubleOver")
		return true
	end
	if body.Poison > 20 and not Brain.In(npc, "Gag") then
		Move.Stop(npc)
		Brain.Enter(world, npc, "Gag", "Hurt", now, 8, "Gag")
		return true
	end
	if body.Frost >= 20 and not Brain.In(npc, "Shiver") then
		Move.Stop(npc)
		Brain.Enter(world, npc, "Shiver", "Hurt", now, 4, "Shiver")
		return true
	end
	return false
end

local function wanderStep(world: World, npc: Npc, now: number)
	local goal = npc.Home
	if not goal or now >= npc.Until then
		npc.Home = nil
		calmIdle(world, npc, now)
		return
	end
	local speed = if (npc.Hits.ThighLimp or 0) > now
		then NpcConfig.ThighLimpSpeed
		elseif (npc.Hits.Limp or 0) > now then NpcConfig.LimpSpeed
		else NpcConfig.WalkSpeed
	if npc.State == "ToBench" then
		local result = Benches.Approach(npc, goal, speed, now)
		if result == "Seated" then
			npc.Home = nil
			Brain.Enter(
				world,
				npc,
				"Bench",
				"Idle",
				now,
				random:NextNumber(NpcConfig.SitSeconds[1], NpcConfig.SitSeconds[2]),
				"Sit"
			)
			Speech.Ambient(npc, "Sit", now)
		elseif result == "Failed" then
			npc.Home = nil
			calmIdle(world, npc, now)
		end
		return
	end
	if not Move.To(npc, goal, speed, now) then
		npc.Home = nil
		calmIdle(world, npc, now)
		return
	end
	if Move.Arrived(npc, 3) then
		Move.Stop(npc)
		npc.Home = nil
		if npc.State == "View" then
			Brain.Enter(world, npc, "Sit", "Idle", now, math.max(4, npc.Until - now), "SitGround")
		elseif npc.State == "Visit" then
			Brain.Enter(world, npc, "Mourn", "Idle", now, random:NextNumber(5, 9), "Mourn")
			Speech.Say(world, npc, "Grave", now, false, nil, Lines.Icon.Skull)
		elseif npc.State == "Attend" then
			local seconds = random:NextNumber(NpcConfig.ObserveSeconds[1], NpcConfig.ObserveSeconds[2])
			Brain.Enter(world, npc, "Observe", "Watch", now, seconds, nil)
			npc.StepAt = now + random:NextNumber(1, 6)
		elseif npc.State == "Gather" then
			Brain.Enter(world, npc, "Idle", "Idle", now, math.max(3, npc.Until - now), nil)
			chat(world, npc, now)
		else
			calmIdle(world, npc, now)
		end
	end
end

local function moving(world: World, npc: Npc, now: number): boolean
	local state = npc.State
	local goal = npc.Home
	if not goal then
		return false
	end
	if
		state == "Panic"
		or state == "BackOff"
		or state == "Avoid"
		or state == "StepAside"
		or state == "Shuffle"
	then
		local speed = if state == "Panic"
			then NpcConfig.PanicSpeed
			elseif state == "BackOff" or state == "Avoid" then NpcConfig.JogSpeed
			else NpcConfig.WalkSpeed
		if now >= npc.Until or not Move.To(npc, goal, speed, now) or Move.Arrived(npc, 2.5) then
			npc.Home = nil
			if state == "Panic" then
				Speech.Ambient(npc, "", now)
				Speech.Say(world, npc, "Relief", now)
			end
			calmIdle(world, npc, now)
		end
		return true
	end
	if
		state == "Wander"
		or state == "View"
		or state == "Gather"
		or state == "Attend"
		or state == "Visit"
		or state == "Investigate"
		or state == "ToBench"
	then
		wanderStep(world, npc, now)
		return true
	end
	return false
end

local function watching(world: World, npc: Npc, now: number): boolean
	if now >= npc.Until then
		return false
	end
	local at = npc.Rig.Root.Position
	Move.Face(npc, Vector3.new(npc.Hits.WatchX or at.X, at.Y, npc.Hits.WatchZ or at.Z))
	if now < npc.StepAt then
		return true
	end
	if npc.State == "Observe" then
		npc.StepAt = now + random:NextNumber(NpcConfig.ObserveFidget[1], NpcConfig.ObserveFidget[2])
		world.Act(npc, gazes[random:NextInteger(1, #gazes)])
	else
		npc.StepAt = now + random:NextNumber(NpcConfig.SpectateCheer[1], NpcConfig.SpectateCheer[2])
		Brain.Cheer(world, npc)
		Speech.Say(world, npc, "Cheer", now)
	end
	return true
end

local function holding(world: World, npc: Npc, now: number): boolean
	local state = npc.State
	if now < npc.Until and (state == "Hold" or state == "Dazed" or state == "Hop" or state == "Stumble") then
		return true
	end
	if
		now < npc.Until
		and (
			state == "Kneel"
			or state == "HandsUp"
			or state == "Look"
			or state == "Wave"
			or state == "Startled"
		)
	then
		return true
	end
	if now < npc.Until and (state == "Doubled" or state == "Gag" or state == "Shiver" or state == "Film") then
		return true
	end
	if state == "Sit" or state == "Mourn" or state == "Idle" or state == "Bench" then
		local waiting = now < npc.Until
		if waiting and state == "Idle" then
			Move.Spread(npc, now)
		end
		return waiting
	end
	if state == "Spectate" or state == "Observe" then
		return watching(world, npc, now)
	end
	if state == "Chat" then
		chatting(world, npc, now)
		return true
	end
	return false
end

local function trip(world: World, npc: Npc, now: number): boolean
	if now < (npc.Hits.Trip or 0) or npc.Rig.Humanoid.MoveDirection.Magnitude < 0.1 then
		return false
	end
	for _, other in world.Near(npc.Rig.Root.Position, 1.6, nearby) do
		if other ~= npc and (other.Mode == "Down" or other.Mode == "Dead") then
			npc.Hits.Trip = now + 6
			if random:NextNumber() < NpcConfig.TripChance then
				Speech.Say(world, npc, "Trip", now, true)
				world.Knock(npc, NpcConfig.TripDown, now)
				return true
			end
		end
	end
	return false
end

local function playDead(world: World, npc: Npc, viewer: Viewer?, distance: number, now: number): boolean
	local mood = Body.Mood(npc.Body)
	local weak = mood == "Dying" or mood == "Agony" or npc.Body.Weak > 0
	if not viewer or not weak or not viewer.Armed or distance > 20 or npc.Traits.Courage >= 0.5 then
		return false
	end
	if now < (npc.Hits.PlayDead or 0) then
		return false
	end
	npc.Hits.PlayDead = now + 40
	Speech.Say(world, npc, "PlayDead", now, true)
	world.Ragdoll(npc, now, random:NextNumber(4, 20))
	return true
end

local function social(world: World, npc: Npc, viewer: Viewer?, distance: number, now: number): boolean
	local cityIdle = npc.CityAway ~= nil and npc.State == "Idle"
	if cityIdle and chat(world, npc, now) then
		return true
	end
	if holding(world, npc, now) then
		glance(world, npc, viewer, distance, now)
		return true
	end
	if viewer and greet(world, npc, viewer, distance, now) then
		return true
	end
	return not cityIdle and chat(world, npc, now)
end

function Brain.Think(world: World, npc: Npc, now: number): boolean
	local at = npc.Rig.Root.Position
	local viewer, distance = Brain.Viewer(world, at, NpcConfig.LookRange)
	npc.Fear *= 0.5 ^ ((now - npc.Last) / NpcConfig.FearHalfLife)
	npc.Anger *= 0.5 ^ ((now - npc.Last) / NpcConfig.AngerHalfLife)
	local reacting = npc.State == "Hold"
		or npc.State == "Dazed"
		or npc.State == "Hop"
		or npc.State == "Stumble"
		or npc.State == "Startled"
	if reacting and now < npc.Until then
		return false
	end
	local menace = npc.Threat
	local threatRoot = menace and menace.Character and menace.Character.PrimaryPart
	if npc.Fear >= 40 and npc.State ~= "Panic" and threatRoot then
		Brain.Scare(world, npc, threatRoot.Position, 0, now)
		if npc.State == "Panic" then
			return false
		end
	end
	if trip(world, npc, now) or playDead(world, npc, viewer, distance, now) then
		return false
	end
	if npc.State ~= "Panic" and npc.State ~= "Avoid" and dangers(world, npc, now) then
		return false
	end
	if moving(world, npc, now) then
		if npc.State == "Wander" or npc.State == "Investigate" then
			glance(world, npc, viewer, distance, now)
		end
		return false
	end
	if npc.State == "Wave" and now < npc.Until then
		return false
	end
	if hurtWalk(world, npc, now) then
		return false
	end
	if npc.State ~= "HandsUp" and npc.State ~= "Chat" and alerts(world, npc, viewer, distance, now) then
		return false
	end
	if stimuli(world, npc, now) then
		return false
	end
	if npc.State ~= "Chat" and wary(world, npc, viewer, distance, now) then
		return false
	end
	if social(world, npc, viewer, distance, now) then
		return false
	end
	if npc.CityAway then
		glance(world, npc, viewer, distance, now)
		return true
	end
	local roll = random:NextNumber()
	local chance = if npc.Post and npc.Tour ~= 2
		then NpcConfig.LifeChance.Local
		else NpcConfig.LifeChance.Guest
	if roll < chance and life(world, npc, now) then
		return false
	end
	if roll < 0.7 then
		wander(world, npc, now)
	else
		calmIdle(world, npc, now)
		if random:NextNumber() < 0.3 then
			Brain.Pose(
				world,
				npc,
				if npc.Traits.Courage >= 0.8
					then "HandsOnHips"
					elseif npc.Traits.Courage < 0.125 then "CrossArms"
					else nil
			)
		end
	end
	glance(world, npc, viewer, distance, now)
	return false
end

return Brain
