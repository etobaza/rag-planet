--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ArmsData = require(ReplicatedStorage.Sandbox.Arms)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local Names = require(ReplicatedStorage.Sandbox.Names)
local Nav = require(ReplicatedStorage.Sandbox.Nav)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Shapes = require(ReplicatedStorage.Sandbox.Shapes)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Talk = require(ReplicatedStorage.Sandbox.Talk)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Packets = require(ReplicatedStorage.Packets)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local Innards = require(ReplicatedStorage.Sandbox.Innards)
local AnatomyModels = require(script.AnatomyModels)
local Arms = require(script.Arms)
local Benches = require(script.Benches)
local Brain = require(script.Brain)
local Care = require(script.Care)
local City = require(script.City)
local Cuts = require(script.Cuts)
local Fight = require(script.Fight)
local Ring = require(script.Ring)
local Graves = require(script.Graves)
local Grid = require(script.Grid)
local Haunts = require(script.Haunts)
local Law = require(script.Law)
local Medic = require(script.Medic)
local Hazards = require(script.Hazards)
local Memory = require(script.Memory)
local Move = require(script.Move)
local Orders = require(script.Orders)
local Prefs = require(script.Prefs)
local Restock = require(script.Restock)
local Speech = require(script.Speech)
local Types = require(script.Types)
local Alarm = require(script.Alarm)
local Recall = require(script.Recall)
local Senses = require(script.Senses)

type Npc = Types.Npc
type World = Types.World
type Summon = { Id: number, SpawnSpot: Vector3, Scale: number, Defib: boolean, Traits: Types.Traits }
type LostSummon = Summon & { LostAt: number, LostSpot: Vector3 }

local NpcService = {
	Name = "NpcService",
	Knocked = Signal.new(),
	Killed = Signal.new(),
	Saved = Signal.new(),
	Respawned = Signal.new(),
	Treated = Signal.new(),
	Struck = Signal.new(),
	Grabbed = Signal.new(),
	Stirred = Signal.new(),
	Talked = Signal.new(),
}
local byModel: { [Model]: Npc } = {}
local ordered: { Npc } = {}
local missing: { [Player]: { LostSummon } } = {}
local random = Random.new()
local template: Model? = nil
local folder: Folder? = nil
local rules: {
	[Player]: { HurtMe: boolean, FightBack: boolean, Fighters: boolean, Brawl: boolean, Helpers: boolean },
} =
	{}
local rulesAt = 0
local alwaysRevive = false
local standParams = RaycastParams.new()
standParams.RespectCanCollide = true
local sweepParams = RaycastParams.new()
sweepParams.RespectCanCollide = true
local nextId = 0
local alive = false
local connections: { any } = {}
local limbCodes = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local cursor = 1
local acts = 0
local viewersAt, gridAt, jobsAt, pilotsAt, chargesAt = 0, 0, 0, 0, 0
local talkLimit = RateLimit.new(3, 2)
local physical = { Down = true, Dead = true, Held = true, Frozen = true }
local nearby: { Npc } = {}
local tintKinds: { { any } } = {
	{ "Burn", Wire.Burn },
	{ "Frost", Wire.Chill },
	{ "Poison", Wire.Poison },
	{ "Scald", Wire.Scald },
	{ "Gas", Wire.Fumes },
	{ "Acid", Wire.Corrode },
}

local world: World

local function setAttribute(npc: Npc, name: string, value: any)
	if npc.Attrs[name] == value then
		return
	end
	npc.Attrs[name] = value
	npc.Rig.Model:SetAttribute(name, value)
end

local function fx(): any
	return world.Services.FxService
end

local function setOwner(npc: Npc, owner: Player?)
	for _, part in npc.Rig.Model:GetChildren() do
		if part:IsA("BasePart") and not part.Anchored then
			pcall(part.SetNetworkOwner, part, owner)
		end
	end
	npc.Owner = owner
end

local function autoOwner(npc: Npc)
	for _, part in npc.Rig.Model:GetChildren() do
		if part:IsA("BasePart") and not part.Anchored then
			pcall(part.SetNetworkOwnershipAuto, part)
		end
	end
	npc.Owner = nil
end

local function wake(npc: Npc): boolean
	if not npc.Asleep then
		return false
	end
	npc.Asleep, npc.Still = false, 0
	for _, part in npc.Rig.Model:GetChildren() do
		if part:IsA("BasePart") and not part:GetAttribute("Dissolved") then
			part.Anchored = false
		end
	end
	if npc.HeldBy == nil then
		autoOwner(npc)
	end
	return true
end

local function sleep(npc: Npc)
	local model = npc.Rig.Model
	if
		npc.Asleep
		or npc.HeldBy
		or npc.Holder
		or model:GetAttribute("Busy") ~= nil
		or model:GetAttribute("Riding") ~= nil
	then
		return
	end
	npc.Asleep = true
	for _, part in npc.Rig.Model:GetChildren() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
end

local function rounded(value: number, step: number): number
	return math.floor(value / step + 0.5) * step
end

local function summary(npc: Npc)
	local body = npc.Body
	local codes = table.create(6)
	for index, name in limbCodes do
		local limb = body.Limbs[name]
		codes[index] = if limb.Severed and limb.Prosthetic <= 0
			then "x"
			elseif limb.Broken and not limb.Splinted then "b"
			elseif limb.Bleed > 0.05 then "w"
			elseif limb.Health < 60 or limb.Wounds > 0 then "h"
			else "."
	end
	setAttribute(npc, "Limbs", table.concat(codes))
	setAttribute(npc, "Blood", math.round(body.Blood))
	setAttribute(npc, "Alive", body.Alive)
	setAttribute(npc, "Awake", body.Conscious)
	setAttribute(npc, "Burning", body.Burning > 0)
	setAttribute(npc, "Frozen", body.Frozen > 0)
	setAttribute(npc, "Shocked", body.Shocked > 0)
	setAttribute(npc, "Zombie", npc.Zombie)
	setAttribute(npc, "Mode", npc.Mode)
	setAttribute(npc, "Pain", rounded(body.Pain, 5))
	setAttribute(npc, "Oxygen", rounded(body.Oxygen, 5))
	setAttribute(npc, "Heart", rounded(body.Heart, 2))
	setAttribute(npc, "Poison", if body.Poison > 0 then rounded(body.Poison, 10) else nil)
	setAttribute(npc, "Scald", if body.Scald > 0 then rounded(body.Scald, 10) else nil)
	local posture = if npc.Mode == "Crawl" then "Crawling" elseif npc.Mode == "Down" then "Grounded" else nil
	setAttribute(npc, "Status", Body.Headline(body, posture))
	setAttribute(npc, "Note", Body.Note(body))
	setAttribute(npc, "Gait", Body.Gait(body))
	setAttribute(npc, "Anatomy", Innards.Encode(body :: any))
end

local function tints(npc: Npc)
	local torso = Ragdoll.Torso(npc.Rig)
	local body = npc.Body :: any
	for _, entry in tintKinds do
		local field = entry[1] :: string
		local level = math.floor(math.clamp((body[field] or 0) / 100, 0, 1) * 4 + 0.5)
		local key = "Tint" .. field
		if (npc.Attrs[key] or 0) ~= level then
			npc.Attrs[key] = level
			fx():Mark(torso, entry[2], Vector3.new(level * 25, 0, 0))
		end
	end
end

local function standUp(npc: Npc)
	local hip = npc.Attrs.HipHeight
	if type(hip) == "number" then
		Ragdoll.Crawl(npc.Rig, false)
		npc.Rig.Humanoid.HipHeight = hip
		npc.Attrs.HipHeight = nil
	end
end

local function hurtLegs(body: Body.State): boolean
	local left, right = body.Limbs.LeftLeg, body.Limbs.RightLeg
	return left.Severed
		or right.Severed
		or (left.Broken and not left.Splinted)
		or (right.Broken and not right.Splinted)
end

local function posture(npc: Npc)
	local rig = npc.Rig
	if not rig.Ragdolled then
		return
	end
	local body = npc.Body
	local tones = NpcConfig.Tone
	local tone, legs = 0, 1
	local pose: string? = nil
	if body.Alive and body.Conscious and body.Frozen <= 0 and not body.SpineUpper then
		local speed = Ragdoll.Torso(rig).AssemblyLinearVelocity.Magnitude
		if body.Shocked > 0 then
			tone, pose = tones.Shock, "Shake"
		elseif npc.Mode == "Held" then
			tone, pose = tones.Held, "Struggle"
		elseif speed > NpcConfig.FlailSpeed then
			tone, legs, pose = tones.Flail, tones.FlailLegs, "Flail"
		elseif body.Burning > 0 then
			tone, pose = tones.Burn, "FireRoll"
		elseif body.Pain >= NpcConfig.WrithePain then
			tone, pose = tones.Writhe, "Writhe"
		else
			tone = tones.Rest
		end
	end
	if npc.Mode ~= "Held" and hurtLegs(body) then
		legs = 0
	end
	Ragdoll.Tone(rig, tone, legs)
	setAttribute(npc, "Pose", pose)
end

local function ragdoll(npc: Npc, now: number, seconds: number?)
	if seconds then
		npc.Body.Down = math.max(npc.Body.Down, seconds)
	end
	if npc.Mode == "Down" or npc.Mode == "Dead" or npc.Mode == "Held" then
		return
	end
	npc.Hold = nil
	wake(npc)
	Care.Release(world, npc)
	local finish = npc.Errand
	if finish then
		npc.Errand = nil
		task.spawn(finish, false)
	end
	Brain.LeaveChat(world, npc)
	standUp(npc)
	npc.Mode, npc.State, npc.DownSince, npc.Settled = "Down", "Down", now, 0
	Move.Stop(npc)
	local rig = npc.Rig
	local grounded = rig.Humanoid.FloorMaterial ~= Enum.Material.Air
	Benches.Leave(world, npc, true)
	Ragdoll.Set(rig, true)
	if grounded and not hurtLegs(npc.Body) then
		Ragdoll.Buckle(rig, true)
		task.delay(Ragdoll.BuckleSeconds, function()
			if byModel[rig.Model] == npc then
				Ragdoll.Buckle(rig, false)
			end
		end)
	end
	setAttribute(npc, "Mode", "Down")
	setAttribute(npc, "State", "Down")
	setAttribute(npc, "Look", 0)
	posture(npc)
end

local function standFrame(npc: Npc, hipHeight: number?): CFrame?
	local rig = npc.Rig
	local torso = Ragdoll.Torso(rig)
	local toHead = torso.CFrame.UpVector
	local flat = Vector3.new(toHead.X, 0, toHead.Z)
	if flat.Magnitude < 0.1 then
		local look = rig.Root.CFrame.LookVector
		flat = Vector3.new(look.X, 0, look.Z)
	end
	local head = if flat.Magnitude < 0.01 then Vector3.zAxis else flat.Unit
	local facing = if Ragdoll.FaceUp(rig) then -head else head
	local from = torso.Position - head * (Ragdoll.RiseOffset * rig.Model:GetScale())
	local hip = npc.Attrs.HipHeight
	local spot =
		Ragdoll.StandSpot(rig, from, standParams, hipHeight or (if type(hip) == "number" then hip else nil))
	return if spot then CFrame.lookAt(spot, spot + facing) else nil
end

local function placeRoot(rig: Ragdoll.Rig, frame: CFrame)
	rig.Root.CFrame = frame
	for _, limb in rig.Limbs do
		if limb.Parent and not rig.Loose[limb] then
			limb.AssemblyLinearVelocity = Vector3.zero
			limb.AssemblyAngularVelocity = Vector3.zero
		end
	end
	rig.Root.AssemblyLinearVelocity, rig.Root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
end

local function getUp(npc: Npc, now: number): boolean
	local rig = npc.Rig
	local city = rig.Model:GetAttribute("City") ~= nil
	local stand = standFrame(npc)
	if not city and not stand then
		npc.Body.Down = math.max(npc.Body.Down, NpcConfig.GetUpRetry)
		return false
	end
	wake(npc)
	if not city then
		setOwner(npc, nil)
	end
	Ragdoll.Set(rig, false)
	standUp(npc)
	if stand then
		placeRoot(rig, stand)
		rig.Root.Anchored = true
	end
	setAttribute(npc, "Pose", nil)
	rig.Humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	npc.LastVelocity = Vector3.zero
	npc.Goal = nil
	Brain.Enter(world, npc, "GetUp", "Idle", now, NpcConfig.GetUpSeconds, nil)
	local count = (npc.Attrs.GetUp or 0) + 1
	setAttribute(npc, "GetUp", count)
	if stand then
		task.delay(NpcConfig.GetUpSeconds, function()
			if byModel[rig.Model] == npc and npc.Attrs.GetUp == count and npc.State ~= "Bench" then
				rig.Root.Anchored = false
			end
		end)
	end
	if npc.Zombie then
		Speech.Say(world, npc, "Rise", now, true)
	elseif Body.Limping(npc.Body) then
		Speech.Say(world, npc, "Hurt", now)
	elseif random:NextNumber() < NpcConfig.DizzyChance then
		Speech.Say(world, npc, "Dizzy", now)
	end
	task.delay(Sandbox.OwnershipSeconds, function()
		if byModel[rig.Model] == npc and npc.Mode ~= "Held" and not rig.Model:GetAttribute("City") then
			autoOwner(npc)
		end
	end)
	return true
end

local function crawl(npc: Npc, now: number)
	local rig = npc.Rig
	local hipHeight = NpcConfig.CrawlHipHeight * npc.Scale
	local stand = standFrame(npc, hipHeight)
	if not stand then
		ragdoll(npc, now, NpcConfig.GetUpRetry)
		return
	end
	wake(npc)
	Ragdoll.Set(rig, false)
	if npc.Attrs.HipHeight == nil then
		npc.Attrs.HipHeight = rig.Humanoid.HipHeight
	end
	rig.Humanoid.HipHeight = hipHeight
	Ragdoll.Crawl(rig, true)
	placeRoot(rig, stand)
	npc.LastVelocity = Vector3.zero
	Move.Stop(npc)
	local worm = Body.Gait(npc.Body) == "Worm"
	Brain.Enter(world, npc, "Crawl", "Crawl", now, nil, if worm then "Worm" else "Crawl")
	Speech.Ambient(npc, "Crawl", now)
end

local function despawn(model: Model)
	model:SetAttribute("Despawn", true)
	task.delay(0.3, function()
		model:Destroy()
	end)
end

local function detach(npc: Npc, replacing: boolean?)
	Brain.LeaveChat(world, npc)
	for _, other in ordered do
		if other.Patient == npc and (replacing or other.Task ~= "Bury") then
			Care.Release(world, other)
		end
		if other.Grudge == npc then
			other.Grudge = nil
		end
	end
end

local function release(npc: Npc, replacing: boolean)
	Care.Release(world, npc)
	local holder = npc.Holder
	if holder then
		Care.Release(world, holder)
	end
	detach(npc, replacing)
	local finish = npc.Errand
	if finish then
		npc.Errand = nil
		task.spawn(finish, false)
	end
end

local function remove(npc: Npc, reason: ("Replace" | "Lost")?)
	local model = npc.Rig.Model
	if byModel[model] ~= npc then
		return
	end
	local spawner = npc.Spawner
	if reason == "Lost" and spawner and spawner.Parent == Players and not model:GetAttribute("City") then
		local slots = missing[spawner] or {}
		missing[spawner] = slots
		table.insert(slots, {
			LostAt = os.clock(),
			LostSpot = Ragdoll.Torso(npc.Rig).Position,
			Id = npc.Id,
			SpawnSpot = npc.SpawnSpot,
			Scale = npc.Scale,
			Defib = npc.Defib,
			Traits = npc.Traits,
		})
	end
	local replacing = reason == "Replace"
	Alarm.Forget(npc)
	Arms.Forget(npc)
	if reason == nil then
		world.Minds[npc.Id] = nil
	end
	Benches.Leave(world, npc, true)
	Ring.Forget(world, npc)
	byModel[model] = nil
	local index = table.find(ordered, npc)
	if index then
		table.remove(ordered, index)
	end
	release(npc, replacing)
	if replacing then
		model:Destroy()
	else
		despawn(model)
	end
	if npc.Ambient and alive and not replacing then
		task.delay(Sandbox.NpcRespawnSeconds, function()
			if alive then
				NpcService:Spawn(nil, nil, true)
			end
		end)
	end
end

local steer: (npc: Npc, now: number, route: boolean) -> ()
local lawThink: (npc: Npc, now: number) -> ()
local lawStep: (now: number) -> ()
local medicThink: (npc: Npc, now: number) -> ()
local enlist: (spot: Vector3, prepare: (npc: Npc) -> ()) -> Model?

local function stimulus(
	kind: string,
	position: Vector3,
	radius: number,
	by: Player?,
	victim: any,
	loud: number?,
	source: Instance?,
	deed: string?
)
	local now = os.clock()
	local list = world.Stimuli
	local merge = NpcConfig.StimulusMerge
	for _, event in list do
		if
			event.Kind == kind
			and now - event.At < merge[1]
			and (event.Position - position).Magnitude < merge[2]
		then
			return
		end
	end
	if #list >= NpcConfig.Stimuli then
		table.remove(list, 1)
	end
	local event: Types.Stimulus = {
		Kind = kind,
		Position = position,
		At = now,
		By = by,
		Victim = victim,
		Radius = radius,
		Loud = Senses.Loudness(kind, loud, NpcConfig.Minds),
		Source = source,
		Deed = deed,
	}
	table.insert(list, event)
	Alarm.Raise(world, event, now)
	NpcService.Stirred:Fire(kind, position, event.Loud, source, by)
end

local function killed(npc: Npc, by: Player?, now: number)
	ragdoll(npc, now)
	npc.Mode, npc.State = "Dead", "Dead"
	npc.Zombie = false
	npc.Follow, npc.AngryAt, npc.Grudge = nil, nil, nil
	Care.Release(world, npc)
	setAttribute(npc, "Mode", "Dead")
	setAttribute(npc, "State", "Dead")
	setAttribute(npc, "Zombie", false)
	setAttribute(npc, "Pose", nil)
	Ragdoll.Tone(npc.Rig, 0)
	setAttribute(npc, "DiedAt", workspace:GetServerTimeNow())
	npc.Since = now
	Speech.Ambient(npc, "", now)
	local killer = by or npc.LastHurtBy
	if killer then
		Memory.Deed(world, npc, killer, "Killed", 1, now)
	end
	stimulus("Kill", Ragdoll.Torso(npc.Rig).Position, 40, killer, npc, nil, nil, "Killed")
	NpcService.Killed:Fire(npc.Rig.Model, by or npc.LastHurtBy)
end

local function sever(npc: Npc, partName: string, impulse: Vector3)
	local part, parent, outer, inner = Ragdoll.Sever(npc.Rig, partName)
	if not part then
		return
	end
	local fxService = fx()
	local direction = if impulse.Magnitude > 0 then impulse.Unit else Vector3.yAxis
	fxService:Emit(Wire.Gush, part.Position, direction, 3)
	fxService:Mark(part, Wire.Stump, outer)
	if parent then
		fxService:Mark(parent, Wire.Stump, inner)
	end
	part:SetAttribute("Severed", true)
	part.Anchored = false
	if impulse.Magnitude > 0 then
		part:ApplyImpulse(impulse * 0.12)
	end
end

local function crack(npc: Npc, partName: string, impulse: Vector3)
	local part = npc.Rig.Model:FindFirstChild(partName)
	if not part or not part:IsA("BasePart") then
		return
	end
	local at = part.Position
	local pop = Vector3.new(random:NextNumber(-1, 1), 1.5, random:NextNumber(-1, 1)) * NpcConfig.HeadPop
	sever(npc, partName, pop)
	local direction = if impulse.Magnitude > 0 then impulse.Unit else Vector3.yAxis
	fx():Emit(Wire.Shards, at, direction, math.clamp(impulse.Magnitude / 40, 4, 60))
end

local function gib(npc: Npc, point: Vector3)
	local fxService = fx()
	fxService:Emit(Wire.Gibs, point, Vector3.yAxis, 18)
	fxService:Emit(Wire.Gush, point, Vector3.yAxis, 6)
	setAttribute(npc, "Gibbed", true)
	stimulus("Spectacle", point, 80, nil, npc)
end

local function rise(npc: Npc, now: number)
	npc.Zombie = true
	npc.Runner = npc.Id % NpcConfig.RunnerEvery == 0
	setAttribute(npc, "Zombie", true)
	setAttribute(npc, "Runner", npc.Runner)
	if not getUp(npc, now) then
		return
	end
	Brain.Enter(world, npc, "Rise", "Chase", now, NpcConfig.ZombieRise, nil)
	stimulus("Blast", Ragdoll.Torso(npc.Rig).Position, 30, nil, npc)
end

local function react(npc: Npc, outcome: Body.Outcome, point: Vector3, impulse: Vector3, now: number)
	for _, partName in outcome.Severs do
		local fling = Vector3.new(random:NextNumber(-1, 1), 1, random:NextNumber(-1, 1)) * 300
		if outcome.Burst and partName == "Head" then
			crack(npc, partName, impulse + fling)
		else
			sever(npc, partName, impulse + fling)
		end
	end
	if outcome.Gibbed then
		gib(npc, point)
	end
	if outcome.Rose then
		rise(npc, now)
		return
	end
	if outcome.Killed then
		killed(npc, npc.LastHurtBy, now)
		return
	end
	if outcome.Knocked and npc.Body.Alive then
		local wasUp = not physical[npc.Mode]
		ragdoll(npc, now, outcome.Down)
		if wasUp then
			NpcService.Knocked:Fire(npc.Rig.Model, npc.LastHurtBy)
		end
	end
	if outcome.Severed and npc.Body.Alive and npc.Body.Conscious then
		Speech.Say(world, npc, "LimbLost", now, true, nil, Lines.Icon.Scream)
	end
	if not physical[npc.Mode] and npc.Mode ~= "Crawl" and npc.Body.Alive and not Body.Standing(npc.Body) then
		ragdoll(npc, now, NpcConfig.TripDown)
	end
end

local function localDetail(
	part: BasePart,
	point: Vector3,
	impulse: Vector3,
	detail: Body.Detail?
): Body.Detail
	local result: Body.Detail = detail or {}
	if result.X == nil then
		local half = part.Size / 2
		local offset = part.CFrame:PointToObjectSpace(point)
		result.X = math.clamp(offset.X / math.max(half.X, 0.05), -1, 1)
		result.Y = math.clamp(offset.Y / math.max(half.Y, 0.05), -1, 1)
		result.Z = math.clamp(offset.Z / math.max(half.Z, 0.05), -1, 1)
	end
	if result.DX == nil and impulse.Magnitude > 0.01 then
		local direction = part.CFrame:VectorToObjectSpace(impulse.Unit)
		result.DX, result.DY, result.DZ = direction.X, direction.Y, direction.Z
	end
	return result
end

local function through(part: BasePart, offset: Vector3, impulse: Vector3): Vector3
	if impulse.Magnitude < 0.01 then
		return -offset
	end
	local along = part.CFrame:VectorToObjectSpace(impulse.Unit)
	local half = part.Size / 2
	local reach = math.huge
	for _, axis in { "X", "Y", "Z" } do
		local step = (along :: any)[axis] :: number
		if math.abs(step) > 1e-4 then
			local wall = if step > 0 then (half :: any)[axis] else -(half :: any)[axis]
			reach = math.min(reach, (wall - (offset :: any)[axis]) / step)
		end
	end
	if reach == math.huge or reach <= 0.05 then
		return -offset
	end
	return offset + along * reach
end

local function marks(
	npc: Npc,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3,
	impulse: Vector3,
	outcome: Body.Outcome
)
	local bruising = kind == Body.Blunt or kind == Body.Fall or kind == Body.Crush
	if not outcome.Wounded and not bruising then
		return
	end
	local fxService = fx()
	local offset = part.CFrame:PointToObjectSpace(point)
	if kind == Body.Sharp then
		fxService:Mark(part, Wire.Slash, offset)
	elseif kind == Body.Bullet then
		fxService:Mark(part, Wire.Wound, offset)
		if outcome.Exit then
			fxService:Mark(part, Wire.Exit, through(part, offset, impulse))
		end
	elseif bruising then
		local key = "Bruise" .. part.Name
		local total = (npc.Attrs[key] or 0) + amount
		npc.Attrs[key] = total
		local level = 0
		for step, threshold in NpcConfig.BruiseSteps do
			if total >= threshold then
				level = step
			end
		end
		local shown = "Shown" .. key
		if level > (npc.Attrs[shown] or 0) then
			npc.Attrs[shown] = level
			fxService:Mark(part, Wire.Bruise, Vector3.new(math.min(total, 400), 0, 0))
		end
	end
end

local function damage(
	npc: Npc,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3,
	impulse: Vector3,
	now: number,
	detail: Body.Detail?
): Body.Outcome?
	if part:GetAttribute("Severed") then
		return nil
	end
	local outcome =
		Body.Hit(npc.Body, part.Name, kind, amount, now, localDetail(part, point, impulse, detail))
	local law = npc.Law
	if law and amount > 0 then
		law.Hp -= amount
		if law.Hp <= 0 and npc.Body.Alive then
			outcome.Killed = Body.Die(npc.Body, "Trauma").Killed or outcome.Killed
		end
	end
	marks(npc, part, kind, amount, point, impulse, outcome)
	react(npc, outcome, point, impulse, now)
	if outcome.Reaction ~= "" and not physical[npc.Mode] and npc.Body.Conscious and not outcome.Knocked then
		Brain.React(world, npc, outcome.Reaction, part.Name, amount, now)
	elseif outcome.Line ~= "" and npc.Body.Alive and npc.Body.Conscious then
		Speech.Say(world, npc, outcome.Line, now)
	end
	tints(npc)
	return outcome
end

local function statuses(body: Body.State): { [string]: number }
	return { Burning = body.Burning, Poison = body.Poison, Shocked = body.Shocked, Frost = body.Frost }
end

local function impact(npc: Npc, change: number, now: number)
	if npc.Rig.Model:GetAttribute("Wrapped") then
		return
	end
	local torso = Ragdoll.Torso(npc.Rig)
	if change >= 45 then
		damage(npc, torso, Body.Fall, change, torso.Position, Vector3.zero, now, nil)
		fx():Emit(Wire.Thud, torso.Position, Vector3.yAxis, math.min(change - 40, 60))
		stimulus("Thud", torso.Position, 20, nil, npc, math.min(change / 150, 0.6))
		if change > 65 then
			fx():Emit(Wire.Goo, torso.Position, Vector3.yAxis, math.min((change - 60) / 4, 12))
		end
	end
	if change > Sandbox.RagdollSpeed then
		ragdoll(npc, now)
	end
end

local function freeze(npc: Npc, on: boolean, now: number)
	if (npc.Mode == "Frozen") == on then
		return
	end
	wake(npc)
	if on then
		Benches.Leave(world, npc, true)
		Brain.LeaveChat(world, npc)
		Care.Release(world, npc)
		if npc.Rig.Ragdolled then
			Ragdoll.Set(npc.Rig, false)
		end
		Move.Stop(npc)
		npc.Rig.Humanoid.PlatformStand = true
		npc.Mode, npc.State = "Frozen", "Frozen"
		setAttribute(npc, "Mode", "Frozen")
		setAttribute(npc, "State", "Frozen")
		setAttribute(npc, "Pose", nil)
	else
		npc.Rig.Humanoid.PlatformStand = false
		npc.Mode = "Idle"
		ragdoll(npc, now, 2)
		Speech.Say(world, npc, "Frozen", now, true)
	end
end

local function settle(npc: Npc, dt: number, now: number)
	if npc.Asleep then
		return
	end
	local torso = Ragdoll.Torso(npc.Rig)
	local speed = torso.AssemblyLinearVelocity.Magnitude
	local spin = torso.AssemblyAngularVelocity.Magnitude
	npc.Settled = if speed < NpcConfig.SettleSpeed and spin < NpcConfig.SleepSpin then npc.Settled + dt else 0
	if
		speed < NpcConfig.SleepSpeed
		and spin < NpcConfig.SleepSpin
		and npc.HeldBy == nil
		and npc.Holder == nil
	then
		npc.Still += dt
		if npc.Still >= NpcConfig.SleepSeconds and now - npc.TouchedAt > 1 then
			sleep(npc)
		end
	else
		npc.Still = 0
	end
end

local function down(npc: Npc, dt: number, now: number)
	local body = npc.Body
	settle(npc, dt, now)
	if not body.Alive or npc.HeldBy or npc.Holder then
		return
	end
	local stranded = not Body.CanRise(body) or now - npc.DownSince > NpcConfig.HelpAfter
	Speech.Ambient(
		npc,
		if not body.Conscious
			then ""
			elseif Body.Mood(body) == "Dying" then "Dying"
			elseif stranded then "Help"
			else "",
		now
	)
	local model = npc.Rig.Model
	if model:GetAttribute("Pinned") or Move.Held(npc) then
		return
	end
	local legs = body.Limbs.LeftLeg.Broken or body.Limbs.RightLeg.Broken
	if body.Down > 0 or npc.Settled < 0.5 or (legs and now - npc.DownSince < 12) then
		return
	end
	if Body.CanRise(body) then
		getUp(npc, now)
		return
	end
	local gait = Body.Gait(body)
	local able = body.Conscious and body.Frozen <= 0 and not body.SpineUpper and not body.SpineLower
	if able and (gait == "Crawl" or gait == "Worm") then
		crawl(npc, now)
	end
end

local function crawlStep(npc: Npc, now: number)
	if Body.Standing(npc.Body) then
		getUp(npc, now)
		return
	end
	if now >= npc.StepAt then
		npc.Step += 1
		local resting = npc.Step % 2 == 1
		npc.StepAt = now + (if resting then random:NextNumber(2, 3.5) else random:NextNumber(5, 8))
		if resting then
			npc.Home = nil
			Move.Stop(npc)
		else
			local goal = Move.Near(npc.Rig.Root.Position, 12)
			for _, viewer in world.Viewers do
				if viewer.Medic and (viewer.Position - npc.Rig.Root.Position).Magnitude < 60 then
					goal = viewer.Position
				end
			end
			npc.Home = goal
		end
	end
	local goal = npc.Home
	if goal then
		Move.To(npc, goal, NpcConfig.CrawlSpeed, now)
	end
end

local function struggle(npc: Npc, now: number): boolean
	local model = npc.Rig.Model
	local bound = model:GetAttribute("Cuffed") or model:GetAttribute("Chained")
	local pinned = model:GetAttribute("Pinned")
	local stuck = npc.State == "Stuck" and now < npc.Until
	if not bound and not pinned and not stuck then
		if npc.State == "Struggle" then
			Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
			Speech.Say(world, npc, "Relief", now)
		end
		return false
	end
	Move.Stop(npc)
	if npc.State ~= "Struggle" and not stuck then
		Brain.Enter(world, npc, "Struggle", "Stuck", now, nil, "Struggle")
	end
	Speech.Ambient(npc, if stuck then "Stuck" else "Effort", now)
	if bound then
		for _, other in Grid.Near(npc.Rig.Root.Position, 7, nearby) do
			if other ~= npc and Brain.Calm(other) then
				other.Fear = math.min(100, other.Fear + 8)
			end
		end
	end
	return true
end

local function burning(npc: Npc, now: number): boolean
	if npc.Body.Burning <= 0 then
		return false
	end
	if npc.State ~= "FireRun" then
		npc.Home = Move.Near(npc.Rig.Root.Position, 30)
		Brain.Enter(world, npc, "FireRun", "Flee", now, 3.2, "Burning")
		Speech.Ambient(npc, "Fire", now)
	elseif now >= npc.Until then
		ragdoll(npc, now, 1.6)
		return true
	end
	Move.To(npc, npc.Home or npc.Rig.Root.Position, NpcConfig.PanicSpeed, now)
	return true
end

local function errand(npc: Npc, now: number): boolean
	local finish = npc.Errand
	if not finish then
		return false
	end
	local goal = npc.Home
	local zone: string? = nil
	if goal and Site.Inside(goal, 0) then
		local inside = Site.Local(goal)
		local found = Nav.Zone(inside.X, inside.Z)
		zone = if found then found.Name else nil
	end
	local reach = npc.ErrandReach or 5
	local done = goal ~= nil
		and (
			Move.Distance(npc.Rig.Root.Position, goal) < reach
			or (npc.Goal == goal and Move.Arrived(npc, reach))
		)
	if
		not goal
		or done
		or now >= npc.Until
		or not Move.To(npc, goal, NpcConfig.ErrandSpeed, now, zone, npc.ErrandReach)
	then
		npc.Errand = nil
		Move.Stop(npc)
		Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
		task.spawn(finish, done)
	end
	return true
end

local function cape(npc: Npc, now: number): boolean
	if not npc.Rig.Model:GetAttribute("Cape") or not Brain.Calm(npc) then
		return false
	end
	if npc.State ~= "Hero" then
		npc.Home = Move.Near(npc.Rig.Root.Position, 20)
		Brain.Enter(world, npc, "Hero", "Wander", now, 8, nil)
		Speech.Say(world, npc, "Sidekick", now)
		return true
	end
	local goal = npc.Home or npc.Rig.Root.Position
	if now >= npc.Until or not Move.To(npc, goal, NpcConfig.JogSpeed, now) or Move.Arrived(npc, 3) then
		npc.Rig.Humanoid.Jump = true
		npc.Air = -2
		npc.Home = Move.Near(npc.Rig.Root.Position, 20)
		npc.Until = now + 8
	end
	return true
end

local function kickMe(npc: Npc, now: number)
	if not npc.Rig.Model:GetAttribute("KickMe") or now < npc.Swing then
		return
	end
	for _, other in Grid.Near(npc.Rig.Root.Position, 6, nearby) do
		if other ~= npc and Brain.Calm(other) and other.Body.Alive and random:NextNumber() < 0.3 then
			other.Swing = now + 8
			Brain.Enter(world, other, "Prank", "Idle", now, 1.5, "Kick")
			Speech.Say(world, other, "Prank", now)
			local torso = Ragdoll.Torso(npc.Rig)
			NpcService:Hit(torso, Body.Blunt, 3, torso.Position, other.Rig.Root.CFrame.LookVector * 700, nil)
			npc.Swing = now + 4
			return
		end
	end
end

local function order(npc: Npc, now: number)
	local model = npc.Rig.Model
	local stamp = model:GetAttribute("OrderAt")
	if type(stamp) ~= "number" or stamp == npc.Attrs.OrderAt then
		return
	end
	npc.Attrs.OrderAt = stamp
	local name = model:GetAttribute("Order")
	local code = if type(name) == "string" then Talk.Order[name] else nil
	local by = model:GetAttribute("OrderBy")
	local player = if type(by) == "number" then Players:GetPlayerByUserId(by) else nil
	if code and player then
		local intent: Talk.Intent = {
			Kind = Talk.Kinds.Order,
			Code = code,
			Words = 2,
			Polite = false,
			Group = false,
			Rude = false,
		}
		local reply = Orders.Answer(world, npc, player, intent, now)
		if reply then
			Speech.Say(world, npc, reply, now, true)
		end
	end
end

local function sleepwalk(npc: Npc, now: number): boolean
	if npc.Sleepwalk <= now or npc.Body.Daze > 0 then
		return false
	end
	if npc.State ~= "Sleepwalk" then
		local edge = Site.Local(npc.Rig.Root.Position)
		local half = Site.Size / 2
		local goal = if math.abs(edge.X) / half.X > math.abs(edge.Z) / half.Y
			then Site.World(math.sign(edge.X) * (half.X - 6), edge.Z, 0)
			else Site.World(edge.X, math.sign(edge.Z) * (half.Y - 6), 0)
		npc.Home = goal
		Brain.Enter(world, npc, "Sleepwalk", "Wander", now, npc.Sleepwalk - now, "Sway")
		Speech.Ambient(npc, "Sleepwalk", now)
	end
	if
		not Move.To(npc, npc.Home or npc.Rig.Root.Position, NpcConfig.SleepwalkSpeed, now)
		or Move.Arrived(npc, 3)
	then
		npc.Sleepwalk = 0
		Move.Stop(npc)
		if random:NextNumber() < 0.5 then
			ragdoll(npc, now, 3)
		end
	end
	return true
end

local function external(npc: Npc): boolean
	local model = npc.Rig.Model
	local dodge = model:GetAttribute("Dodge")
	if type(dodge) == "number" and workspace:GetServerTimeNow() >= dodge then
		model:SetAttribute("Dodge", nil)
		dodge = nil
	end
	return model:GetAttribute("Riding") ~= nil or dodge ~= nil or model:GetAttribute("Task") ~= nil
end

local function mind(npc: Npc, now: number): boolean
	Speech.Step(world, npc, now)
	if external(npc) or (npc.CityAway and npc.Seat and npc.Seat.Leaving) then
		return false
	end
	order(npc, now)
	kickMe(npc, now)
	if npc.Task ~= "" and npc.Rig.Model:GetAttribute("Hazard") == "Water" then
		Care.Release(world, npc)
	end
	if errand(npc, now) or Brain.Swim(world, npc, now) then
		return false
	end
	if npc.Zombie then
		if npc.State ~= "Rise" or now >= npc.Until then
			Fight.Zombie(world, npc, now)
		end
		return false
	end
	if struggle(npc, now) or burning(npc, now) then
		return false
	end
	if npc.Mode == "Crawl" then
		crawlStep(npc, now)
		return false
	end
	if npc.Body.Shocked > 0 then
		Move.Stop(npc)
		return false
	end
	if (npc.State == "GetUp" or npc.State == "Prank") and now < npc.Until then
		return false
	end
	if npc.Law then
		lawThink(npc, now)
		return false
	end
	if npc.Medic then
		medicThink(npc, now)
		return false
	end
	if Ring.Think(world, npc, now) then
		return false
	end
	if Care.StepPlayer(world, npc, now) or Care.Step(world, npc, now) then
		return false
	end
	if Fight.Step(world, npc, now) or Orders.Step(world, npc, now) or sleepwalk(npc, now) then
		return false
	end
	if cape(npc, now) or Care.SelfCare(world, npc, now) or Care.Seek(world, npc, now) then
		return false
	end
	if npc.State == "WalkHome" and npc.Home and now < npc.Until then
		if not Move.To(npc, npc.Home, NpcConfig.ShameSpeed, now) or Move.Arrived(npc, 4) then
			Move.Stop(npc)
			Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
		end
		return false
	end
	return Brain.Think(world, npc, now)
end

local function lod(npc: Npc): number
	local at = npc.Rig.Root.Position
	local best = math.huge
	for _, viewer in world.Viewers do
		best = math.min(best, (viewer.Position - at).Magnitude)
	end
	if best < NpcConfig.NearRange then
		return NpcConfig.ThinkNear
	elseif best < NpcConfig.FarRange then
		return NpcConfig.ThinkMid
	end
	return NpcConfig.ThinkFar
end

local function bleed(npc: Npc, dt: number)
	local bleeding = Body.Bleeding(npc.Body)
	if bleeding > 0.25 and not npc.Asleep and random:NextNumber() < math.min(0.8, bleeding * dt) then
		local torso = Ragdoll.Torso(npc.Rig)
		fx():Emit(Wire.Goo, torso.Position, -Vector3.yAxis, math.clamp(bleeding * 2, 1, 6))
	end
end

local function think(npc: Npc, now: number)
	local dt = math.clamp(now - npc.Last, 0, 2)
	local body = npc.Body
	local outcome = Body.Step(body, dt, now)
	react(npc, outcome, Ragdoll.Torso(npc.Rig).Position, Vector3.zero, now)
	if outcome.Woke and npc.Mode == "Held" and npc.HeldBy then
		Speech.Say(world, npc, "Held", now, true)
	end
	if body.Alive and (body.Frozen > 0) ~= (npc.Mode == "Frozen") then
		freeze(npc, body.Frozen > 0, now)
	end
	bleed(npc, dt)
	local scale = npc.Rig.Model:GetScale()
	if math.abs(scale - npc.Scale) > 0.01 then
		npc.Scale = scale
		Body.Resize(body, scale)
		setAttribute(npc, "Scale", scale)
	end
	local mode = npc.Mode
	posture(npc)
	if mode == "Down" then
		down(npc, dt, now)
		Arms.Fall(world, npc, now)
	elseif mode == "Dead" then
		settle(npc, dt, now)
		Arms.Fall(world, npc, now)
	elseif mode ~= "Held" and mode ~= "Frozen" and body.Alive then
		local route = mind(npc, now)
		steer(npc, now, route)
	end
	if npc.Attrs.HipHeight ~= nil and npc.Mode ~= "Crawl" and not physical[npc.Mode] then
		if Body.Standing(body) then
			standUp(npc)
		else
			crawl(npc, now)
		end
	end
	npc.Last = now
	npc.Lod = lod(npc)
	npc.Think = now + npc.Lod * random:NextNumber(0.9, 1.1)
	summary(npc)
	tints(npc)
end

local function refreshRules(now: number)
	rulesAt = now + 1
	local progress = world.Services.ProgressService
	local players = Players:GetPlayers()
	alwaysRevive = #players >= 2
	table.clear(rules)
	if progress then
		for _, player in players do
			alwaysRevive = alwaysRevive or progress:Setting(player, "AlwaysRevive") == true
			rules[player] = {
				HurtMe = progress:Setting(player, "HurtMe") == true,
				FightBack = progress:Setting(player, "FightBack") == true,
				Fighters = progress:Setting(player, "Fighters") == true,
				Brawl = progress:Setting(player, "Brawl") == true,
				Helpers = progress:Setting(player, "Helpers") ~= false,
			}
		end
	end
	table.clear(world.Brawlers)
	for player, rule in rules do
		world.Brawlers[player] = rule.Brawl
	end
end

local drawn: { [Player]: { Id: number, At: number } } = {}

local function draw(player: Player, tool: Tools.Tool?, root: BasePart, now: number)
	local id = if tool then tool.Id else 0
	local last = drawn[player]
	if last and last.Id == id then
		return
	end
	local bearing = Senses.Bearing(if tool then tool.Family else nil, NpcConfig.Minds)
	local quiet = last and now - last.At < NpcConfig.Minds.WeaponEvery
	drawn[player] = { Id = id, At = if quiet and last then last.At else now }
	if bearing ~= "Plain" and bearing ~= "Medic" and not quiet then
		stimulus("Weapon", root.Position, 16, player, nil, nil, root)
	end
end

local function refreshViewers(now: number)
	viewersAt = now + 0.1
	if now >= rulesAt then
		refreshRules(now)
	end
	table.clear(world.Viewers)
	for _, player in Players:GetPlayers() do
		local rule = rules[player]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") then
			local id = character:GetAttribute("Tool")
			local tool = if type(id) == "number" then Tools.Get(id) else nil
			local family = if tool then tool.Family else ""
			local calmFamily = family == "" or family == "Hand" or family == "Medic" or family == "Gadget"
			draw(player, tool, root, now)
			table.insert(world.Viewers, {
				Player = player,
				Root = root,
				Position = root.Position,
				Velocity = root.AssemblyLinearVelocity,
				Look = root.CFrame.LookVector,
				Tool = tool,
				Down = character:GetAttribute("Ragdoll") == true,
				Medic = family == "Medic",
				Armed = not calmFamily,
				Blade = tool ~= nil and tool.Kind == Body.Sharp and family == "Melee",
				HurtMe = rule ~= nil and rule.HurtMe,
				FightBack = rule ~= nil and rule.FightBack,
				Fighters = rule ~= nil and rule.Fighters,
				Brawl = rule ~= nil and rule.Brawl,
				Helpers = rule == nil or rule.Helpers,
			})
		end
	end
end

local function watched(point: Vector3, automatic: boolean): boolean
	for _, viewer in world.Viewers do
		local offset = point - viewer.Position
		if Restock.Watched(offset.Magnitude, offset:Dot(viewer.Look), automatic) then
			return true
		end
	end
	return false
end

local function recycle(npc: Npc, now: number): boolean
	if npc.Mode ~= "Dead" or npc.Keep or npc.HeldBy or npc.Holder or npc.Rig.Model:GetAttribute("City") then
		return false
	end
	for _, other in ordered do
		if other.Patient == npc then
			return false
		end
	end
	local torso = Ragdoll.Torso(npc.Rig)
	return Restock.Eligible(
		alwaysRevive,
		now - npc.Since,
		now - npc.TouchedAt,
		torso.AssemblyLinearVelocity.Magnitude,
		watched(torso.Position, alwaysRevive)
	)
end

local function roam(npc: Npc, now: number)
	if npc.Rig.Model:GetAttribute("City") or npc.HeldBy or npc.Holder then
		return
	end
	local at = npc.Rig.Root.Position
	if at.Y < Site.Floor - 400 then
		wake(npc)
		npc.Rig.Model:PivotTo(CFrame.new(Move.Clamp(at, 30) + Vector3.new(0, 4, 0)))
		npc.LastVelocity = Vector3.zero
		ragdoll(npc, now, 3)
		Speech.Say(world, npc, "WalkHome", now, true)
		return
	end
	if Site.Inside(at, 30) or not npc.Body.Alive then
		return
	end
	if physical[npc.Mode] then
		if npc.Asleep or npc.Settled > 2 then
			wake(npc)
			npc.Rig.Model:PivotTo(CFrame.new(Move.Clamp(at, 20) + Vector3.new(0, 4, 0)))
		end
		return
	end
	npc.Home = Move.Clamp(at, 20)
	Brain.Enter(world, npc, "WalkHome", "Wander", now, 30, "Limp")
	Speech.Ambient(npc, "WalkHome", now)
end

local function tourGuide(): Npc?
	for _, npc in ordered do
		if npc.Guide and npc.Body.Alive then
			return npc
		end
	end
	for _, npc in ordered do
		if npc.Ambient and npc.Body.Alive and Brain.Calm(npc) and npc.Tour == 0 and npc.Role == "" then
			npc.Guide, npc.Tour = true, 1
			setAttribute(npc, "Role", "Guide")
			return npc
		end
	end
	return nil
end

local function follow(npc: Npc, flag: Vector3, now: number)
	local goal = npc.Home
	if goal and npc.State == "Wander" and Move.Distance(goal, flag) < NpcConfig.TourGap then
		return
	end
	local spot = Haunts.Beside(ordered, npc, flag)
	if spot then
		npc.Home = spot
		Brain.Enter(world, npc, "Wander", "Wander", now, NpcConfig.TourWander, nil)
		if random:NextNumber() < 0.08 then
			Speech.Say(world, npc, "Tour", now, false, nil, Lines.Icon.Flag)
		end
	end
end

local function tour(now: number)
	local guide = tourGuide()
	if not guide then
		return
	end
	local flag = Ragdoll.Torso(guide.Rig).Position
	local holder = guide.HeldBy
	local held = holder and holder.Character and holder.Character.PrimaryPart
	if held then
		flag = held.Position
	end
	local followers = 0
	local recruit, gap = nil, math.huge
	for _, npc in ordered do
		local distance = Move.Distance(npc.Rig.Root.Position, flag)
		if npc.Tour == 2 then
			followers += 1
			if distance > NpcConfig.TourGap and npc.Body.Alive and Brain.Calm(npc) then
				follow(npc, flag, now)
			end
		elseif
			distance < gap
			and npc.Tour == 0
			and npc.Ambient
			and not npc.Guide
			and npc.Body.Alive
			and npc.Role == ""
		then
			recruit, gap = npc, distance
		end
	end
	if recruit and followers < NpcConfig.TourSize - 1 then
		recruit.Tour = 2
		setAttribute(recruit, "Role", "Tourist")
	end
	if Brain.Calm(guide) and random:NextNumber() < 0.1 then
		Speech.Say(world, guide, "Guide", now, false, nil, Lines.Icon.Flag)
	end
end

local function wakeOf(position: Vector3, velocity: Vector3, now: number)
	local speed = velocity.Magnitude
	local direction = velocity.Unit
	local back = position - velocity * 0.25
	for _, npc in Grid.Near(position, NpcConfig.WakeStumble + speed * 0.25, nearby) do
		local at = npc.Rig.Root.Position
		local along = math.clamp((at - back):Dot(direction), 0, speed * 0.25)
		local gap = (at - (back + direction * along)).Magnitude
		if gap < NpcConfig.WakeRadius and npc.Body.Alive then
			ragdoll(npc, now, 2)
			world.Push(
				npc,
				Ragdoll.Torso(npc.Rig),
				direction * math.min(speed / 8, 140) + Vector3.new(0, 12, 0)
			)
			Speech.Say(world, npc, "Wake", now)
		elseif gap < NpcConfig.WakeStumble and Brain.Calm(npc) then
			Move.Stop(npc)
			Brain.Enter(world, npc, "Look", "Watch", now, 1.5, "Startle")
			Speech.Say(world, npc, "Wake", now)
		end
	end
end

local function slipstream(now: number)
	local flight = world.Services.FlightService
	if not flight or not flight.Pilots then
		return
	end
	for _, pilot in flight:Pilots() do
		local position: Vector3, velocity: Vector3 = pilot.Position, pilot.Velocity
		if velocity.Magnitude > NpcConfig.WakeSpeed and position.Y - Site.Floor < NpcConfig.WakeHeight then
			wakeOf(position, velocity, now)
		end
	end
end

local function jobs(now: number)
	jobsAt = now + 1
	Care.Assign(world, now)
	Care.HelpPlayer(world, now)
	tour(now)
	local oldest: Npc? = nil
	for index = #ordered, 1, -1 do
		local npc = ordered[index]
		if npc and recycle(npc, now) then
			if alwaysRevive then
				if not oldest or npc.Since < oldest.Since then
					oldest = npc
				end
			else
				remove(npc, "Lost")
			end
		elseif npc then
			roam(npc, now)
		end
	end
	if oldest then
		NpcService:Respawn(oldest.Rig.Model)
	elseif alwaysRevive then
		for player in missing do
			if NpcService:RespawnMissing(player, now) then
				break
			end
		end
	end
	local stimuli = world.Stimuli
	for index = #stimuli, 1, -1 do
		if now - stimuli[index].At > NpcConfig.StimulusLife then
			table.remove(stimuli, index)
		end
	end
end

local function rescue(npc: Npc, now: number)
	local rig = npc.Rig
	wake(npc)
	setOwner(npc, nil)
	local spot = Move.Clamp(npc.LastSpot, 30)
	for _, limb in rig.Limbs do
		limb.AssemblyLinearVelocity = Vector3.zero
		limb.AssemblyAngularVelocity = Vector3.zero
	end
	rig.Root.AssemblyLinearVelocity, rig.Root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	rig.Model:PivotTo(CFrame.new(spot + Vector3.new(0, 4, 0)))
	npc.LastVelocity = Vector3.zero
	ragdoll(npc, now, 2)
	task.delay(Sandbox.OwnershipSeconds, function()
		if byModel[rig.Model] == npc and npc.HeldBy == nil then
			autoOwner(npc)
		end
	end)
end

local function physics(dt: number, now: number)
	for _, npc in ordered do
		if not npc.Asleep then
			local torso = Ragdoll.Torso(npc.Rig)
			local velocity = torso.AssemblyLinearVelocity
			local at = torso.Position
			local height = at.Y - Site.Floor
			local lost = at.X ~= at.X
				or velocity.X ~= velocity.X
				or height < -NpcConfig.LostDepth
				or height > NpcConfig.LostHeight
			if lost and npc.HeldBy == nil and not npc.Rig.Model:GetAttribute("City") then
				rescue(npc, now)
				continue
			end
			if npc.Rig.Ragdolled and torso.ReceiveAge == 0 then
				if Ragdoll.Calm(npc.Rig.Limbs) then
					velocity = torso.AssemblyLinearVelocity
				end
				Ragdoll.Sweep(npc.Rig.Limbs, dt, sweepParams)
			end
			local change = (velocity - npc.LastVelocity).Magnitude
			npc.LastVelocity = velocity
			if
				change > 45
				and npc.Mode ~= "Held"
				and npc.Holder == nil
				and npc.Hold == nil
				and now >= npc.Thrown
			then
				impact(npc, change, now)
			end
			if
				not physical[npc.Mode]
				and npc.Mode ~= "Crawl"
				and not npc.Zombie
				and npc.Hold == nil
				and not npc.Rig.Root.Anchored
			then
				local humanoid = npc.Rig.Humanoid
				local state = humanoid:GetState()
				if
					state == Enum.HumanoidStateType.Swimming
					or state == Enum.HumanoidStateType.Climbing
					or state == Enum.HumanoidStateType.Seated
					or npc.Rig.Model:GetAttribute("Hazard") == "Water"
				then
					npc.Air = 0
					continue
				end
				local airborne = humanoid.FloorMaterial == Enum.Material.Air
				if npc.Air < 0 then
					npc.Air = math.min(0, npc.Air + dt)
				else
					npc.Air = if airborne then npc.Air + dt else 0
				end
				local falling = npc.Air > NpcConfig.FallAirSeconds or velocity.Y < -NpcConfig.FallSpeed
				if npc.Air >= 0 and falling then
					npc.Air = 0
					ragdoll(npc, now, NpcConfig.FallDown)
					Speech.Say(world, npc, "Flying", now, true)
				end
			end
		end
	end
end

local function thinks(now: number)
	local count = #ordered
	local budget = NpcConfig.ThinksPerFrame
	for _ = 1, count do
		if budget <= 0 then
			break
		end
		if cursor > count then
			cursor = 1
		end
		local npc = ordered[cursor]
		cursor += 1
		if npc and now >= npc.Think then
			budget -= 1
			think(npc, now)
		end
	end
end

local function frame(dt: number)
	debug.profilebegin("Sandbox Npc Frame")
	local now = os.clock()
	if now >= viewersAt then
		refreshViewers(now)
	end
	if now >= gridAt then
		gridAt = now + NpcConfig.GridSeconds
		Grid.Rebuild(ordered)
	end
	if now >= chargesAt then
		chargesAt = now + 1
		Hazards.Refresh(world)
	end
	if now >= jobsAt then
		debug.profilebegin("Sandbox Npc Jobs")
		jobs(now)
		debug.profileend()
	end
	if now >= pilotsAt then
		pilotsAt = now + 0.33
		slipstream(now)
	end
	debug.profilebegin("Sandbox Npc Physics")
	physics(math.min(dt, 0.1), now)
	Ring.Step(world, now)
	lawStep(now)
	debug.profileend()
	debug.profilebegin("Sandbox Npc Think")
	Alarm.Step(world, now, think)
	thinks(now)
	debug.profileend()
	debug.profileend()
end

local function traits(id: number): Types.Traits
	local personas = NpcConfig.Personas
	return {
		Courage = random:NextNumber(),
		Kindness = random:NextNumber(),
		Chatty = random:NextNumber(),
		Swim = random:NextNumber(),
		Persona = personas[id % #personas + 1],
	}
end

local function role(id: number): string
	if id % NpcConfig.Roles.Brute == 0 then
		return "Brute"
	elseif (id + 3) % NpcConfig.Roles.Puncher == 0 then
		return "Puncher"
	end
	return ""
end

local function eligible(npc: Npc): boolean
	if npc.Keep or npc.HeldBy or npc.Holder or npc.Rig.Model:GetAttribute("City") then
		return false
	end
	if npc.Mode ~= "Down" and npc.Mode ~= "Dead" then
		return false
	end
	local at = npc.Rig.Root.Position
	for _, viewer in world.Viewers do
		if (viewer.Position - at).Magnitude < 30 then
			return false
		end
	end
	return true
end

local function makeRoom(): boolean
	local best: Npc? = nil
	local bestScore = -math.huge
	for _, npc in ordered do
		if eligible(npc) then
			local at = npc.Rig.Root.Position
			local near = math.huge
			for _, viewer in world.Viewers do
				near = math.min(near, (viewer.Position - at).Magnitude)
			end
			local score = math.min(near, 1000) + (if npc.Mode == "Dead" then 10000 else 0)
			if score > bestScore then
				best, bestScore = npc, score
			end
		end
	end
	if best then
		best.Ambient = false
		remove(best)
		return true
	end
	return false
end

local function create(rig: Ragdoll.Rig, id: number, by: Player?, ambient: boolean, spot: Vector3): Npc
	local name, female = Names.Get(id)
	local now = os.clock()
	local identity = Recall.Claim(world.Minds, id, now, NpcConfig.Minds)
	local npc: Npc = {
		Id = id,
		Rig = rig,
		Body = Body.New(id * 7919 + 17, 1),
		Mode = "Idle",
		State = "Idle",
		Since = now,
		Until = now + random:NextNumber(1, 4),
		Goal = nil,
		GoalSpeed = 0,
		GoalAt = 0,
		Path = nil,
		Waypoint = 1,
		Progress = now,
		PathAsked = 0,
		LastSpot = spot,
		SpawnSpot = spot,
		Threat = nil,
		Fear = 0,
		Anger = 0,
		Pride = random:NextNumber(0, 0.4),
		Think = now + random:NextNumber(0.2, 1.5),
		Last = now,
		Lod = NpcConfig.ThinkMid,
		Delay = random:NextNumber(NpcConfig.ReactDelay[1], NpcConfig.ReactDelay[2]),
		Said = 0,
		Speech = "",
		SpeechAt = 0,
		Run = 0,
		Quiet = 0,
		DownSince = 0,
		DownFor = 0,
		Settled = 0,
		Still = 0,
		Asleep = false,
		Air = 0,
		LastVelocity = Vector3.zero,
		Owner = nil,
		OwnerUntil = 0,
		HeldBy = nil,
		Spawner = by,
		Ambient = ambient,
		Undying = false,
		Keep = false,
		Grave = true,
		Bystander = true,
		Zombie = false,
		Runner = false,
		Pounce = 0,
		Bite = 0,
		Stuck = 0,
		Moved = 0,
		LastHurtBy = nil,
		HurtAt = 0,
		Tint = Sandbox.SkinColor,
		Scale = 1,
		Name = name,
		Female = female,
		Traits = traits(id),
		Memory = identity.Memory,
		Fears = identity.Fears,
		Heard = 0,
		Listener = nil,
		Phoned = -1000,
		Attrs = {},
		Partner = nil,
		Patient = nil,
		Target = nil,
		Task = "",
		Step = 0,
		StepAt = 0,
		Role = role(id),
		Kit = id % NpcConfig.FirstAidEvery == 0,
		Defib = random:NextNumber() < NpcConfig.DefibChance,
		Grudge = nil,
		GrudgeUntil = 0,
		AngryAt = nil,
		AngryUntil = 0,
		Strikes = 0,
		Swing = 0,
		Hits = {},
		HitAt = -100,
		Born = now,
		TouchedAt = now,
		Errand = nil,
		Emote = "",
		EmoteUntil = 0,
		Hold = nil,
		Thrown = 0,
		Follow = nil,
		FollowUntil = 0,
		OrderBy = nil,
		Hush = 0,
		ChatAt = now + random:NextNumber(5, 30),
		SeekAt = 0,
		HandsUpAt = 0,
		GlanceAt = 0,
		LookAt = 0,
		Reacting = 0,
		Home = nil,
		Tour = 0,
		Guide = false,
		Carried = nil,
		Holder = nil,
		Constraint = nil,
		Hauling = false,
		Treated = 0,
		Rounds = 0,
		Shocks = 0,
		Sleepwalk = 0,
		Filming = 0,
		Prank = 0,
		AskedAt = 0,
	}
	npc.Body.Immortal = world.NoDeath
	return npc
end

function NpcService.Init(_self: any, registry: { [string]: any })
	world = {
		Services = registry,
		Npcs = ordered,
		ByModel = byModel,
		Viewers = {},
		Random = random,
		Stimuli = {},
		Charges = {},
		Reputation = {},
		Chats = 0,
		Chatter = 0,
		NoDeath = false,
		Brawlers = {},
		Graveyard = CFrame.new(Site.World(-Site.Size.X / 2 + 30, Site.Size.Y / 2 - 50, 0)),
		Near = Grid.Near,
		Say = function(npc: Npc, key: string, now: number, force: boolean?)
			Speech.Say(world, npc, key, now, force)
		end,
		Knock = function(npc: Npc, seconds: number, now: number)
			ragdoll(npc, now, Body.Knock(npc.Body, seconds))
		end,
		Ragdoll = ragdoll,
		GetUp = function(npc: Npc, now: number)
			getUp(npc, now)
		end,
		Remove = function(npc: Npc)
			remove(npc, "Lost")
		end,
		Hit = function(_npc: Npc, part: BasePart, kind: number, power: number, impulse: Vector3, by: Player?)
			NpcService:Hit(part, kind, power, part.Position, impulse, by)
		end,
		Push = function(npc: Npc, part: BasePart, velocity: Vector3)
			wake(npc)
			NpcService:Push(npc.Rig.Model, part, velocity * Ragdoll.Mass(npc.Rig.Model), nil)
		end,
		Treat = function(npc: Npc, key: string, part: BasePart?, by: Player?, _helper: Npc?): boolean
			return NpcService:Treat(npc.Rig.Model, key, part, by)
		end,
		Wake = wake,
		Set = setAttribute,
		Act = function(npc: Npc, name: string)
			acts = acts % 999 + 1
			setAttribute(npc, "Act", name .. "#" .. acts)
		end,
		Seats = {},
		Minds = {},
	}
	steer = City.Extend(NpcService, byModel, world)
	lawThink, lawStep = Law.Extend(
		NpcService,
		byModel,
		world,
		function(spot: Vector3, prepare: (npc: Npc) -> ())
			return enlist(spot, prepare)
		end
	)
	medicThink = Medic.Extend(NpcService, byModel, world, function(spot: Vector3, prepare: (npc: Npc) -> ())
		return enlist(spot, prepare)
	end)
end

function NpcService.Start(_self: any)
	alive = true
	folder = Folders.Get("Npcs")
	standParams.FilterDescendantsInstances = { folder :: Folder }
	sweepParams.FilterDescendantsInstances = { folder :: Folder }
	Folders.Get("Graves")
	for _, name in
		{
			Ragdoll.DownGroup,
			Ragdoll.WalkGroup,
			Ragdoll.LooseGroup,
			Ragdoll.CrawlGroup,
			"Pilots",
			"SandboxDebris",
		}
	do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.DownGroup, "Pilots", false)
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.DownGroup, "SandboxDebris", false)
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.WalkGroup, Ragdoll.DownGroup, false)
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.WalkGroup, Ragdoll.WalkGroup, false)
	for _, name in { Ragdoll.WalkGroup, Ragdoll.DownGroup, "Pilots", "SandboxDebris" } do
		PhysicsService:CollisionGroupSetCollidable(Ragdoll.LooseGroup, name, false)
	end
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(Ragdoll.CrawlGroup, group.name, false)
	end
	if not PhysicsService:IsCollisionGroupRegistered(Ragdoll.HitGroup) then
		PhysicsService:RegisterCollisionGroup(Ragdoll.HitGroup)
	end
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		local seen = PhysicsService:CollisionGroupsAreCollidable("Default", group.name)
		PhysicsService:CollisionGroupSetCollidable(Ragdoll.HitGroup, group.name, seen)
	end
	PhysicsService:CollisionGroupSetCollidable(Ragdoll.HitGroup, Ragdoll.CrawlGroup, true)
	task.spawn(AnatomyModels.Preload)
	table.insert(connections, RunService.Heartbeat:Connect(frame))
	table.insert(
		connections,
		Packets.NpcTalk.OnServerEvent:Connect(
			function(player: Player, model: any, kind: any, code: any, flags: any)
				NpcService:Talk(player, model, kind, code, flags)
			end
		)
	)
	local combat, traffic, vehicles =
		world.Services.CombatService, world.Services.TrafficService, world.Services.VehicleService
	if combat and combat.Fired then
		table.insert(
			connections,
			combat.Fired:Connect(function(player: Player, tool: Tools.Tool, origin: Vector3)
				if tool.Family == "Gun" or tool.Family == "Launcher" then
					stimulus("Shot", origin, 12, player, nil)
				end
			end)
		)
	end
	if traffic and traffic.Crashed then
		table.insert(
			connections,
			traffic.Crashed:Connect(function(player: Player, position: Vector3, harm: number)
				stimulus("Crash", position, 30, player, nil, math.min(0.6 + harm * 0.1, 1))
			end)
		)
	end
	if vehicles and vehicles.Struck then
		local function crash(model: Model, by: Player?, loud: number)
			stimulus("Crash", model:GetPivot().Position, 30, by, nil, loud, model)
		end
		table.insert(
			connections,
			vehicles.Struck:Connect(function(model: Model, by: Player?, amount: number)
				crash(model, by, math.clamp(amount / 100, 0.3, 0.8))
			end)
		)
		table.insert(
			connections,
			vehicles.Wrecked:Connect(function(model: Model, by: Player?)
				crash(model, by, 1)
			end)
		)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			talkLimit:Remove(player)
			drawn[player] = nil
			NpcService:Clear(player)
		end)
	)
	task.spawn(function()
		local rigs = ReplicatedStorage:WaitForChild("Rigs", 60)
		local found = rigs and rigs:WaitForChild("Dummy", 10)
		if not found or not found:IsA("Model") then
			warn("[NpcService] ReplicatedStorage.Rigs.Dummy is missing; no NPCs will spawn")
			return
		end
		template = found
		for _ = 1, Sandbox.NpcCount do
			if not alive then
				return
			end
			NpcService:Spawn(nil, nil, true)
			task.wait(0.15)
		end
	end)
end

function NpcService.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, npc in table.clone(ordered) do
		Benches.Leave(world, npc, true)
		npc.Rig.Model:Destroy()
	end
	table.clear(ordered)
	table.clear(byModel)
	table.clear(missing)
	Grid.Clear()
	Graves.Clear()
end

local function dress(npc: Npc, prefs: Prefs.Prefs, by: Player?)
	local model = npc.Rig.Model
	npc.Undying, npc.Keep, npc.Grave, npc.Bystander = prefs.Undying, prefs.Keep, prefs.Grave, prefs.Bystander
	npc.Body.Immortal = world.NoDeath or prefs.Undying
	npc.Body.Severing = false
	Arms.Dress(world, npc, prefs, by)
	model:SetAttribute("Face", prefs.Face)
	Prefs.Paint(model, prefs)
end

local function spawnAt(
	spot: Vector3,
	by: Player?,
	ambient: boolean,
	quiet: boolean?,
	slot: Summon?,
	previous: Npc?,
	prepare: ((npc: Npc) -> ())?
): Model?
	local source, parent = template, folder
	if not source or not parent then
		return nil
	end
	local id = if slot then slot.Id else nextId + 1
	local prefs = Prefs.Read(world.Services.ProgressService, by, id)
	local model = source:Clone()
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	Shapes.Apply(model, prefs.Shape)
	local rig = Ragdoll.Build(model)
	if not rig then
		model:Destroy()
		return nil
	end
	if not slot then
		nextId = id
	end
	model.Name = "Npc" .. id
	local humanoid = rig.Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.WalkSpeed = NpcConfig.WalkSpeed
	humanoid.UseJumpPower = true
	humanoid.JumpPower = NpcConfig.JumpPower
	for _, state in Ragdoll.QuietStates do
		humanoid:SetStateEnabled(state, false)
	end
	rig.Group = Ragdoll.DownGroup
	rig.Root.CollisionGroup = Ragdoll.WalkGroup
	rig.Root.CustomPhysicalProperties = PhysicalProperties.new(0.01, 0, 0, 1, 1)
	for _, part in rig.Limbs do
		part.CollisionGroup = Ragdoll.WalkGroup
		part.CanTouch = part == rig.Parts.UpperTorso
			or part == rig.Parts.LeftFoot
			or part == rig.Parts.RightFoot
		local density = part.CurrentPhysicalProperties.Density
		part.CustomPhysicalProperties = PhysicalProperties.new(density, 0.45, 0, 20, 20)
	end
	model:PivotTo(
		CFrame.new(spot + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
	)
	local npc = create(rig, id, by, ambient, spot)
	if slot then
		npc.Traits, npc.Defib = slot.Traits, slot.Defib
	end
	dress(npc, prefs, by)
	if prepare then
		prepare(npc)
	end
	if previous then
		npc.Post = previous.Post
		model:SetAttribute("City", previous.Rig.Model:GetAttribute("City"))
		remove(previous, "Replace")
	end
	model:SetAttribute("Npc", id)
	model:SetAttribute("Line", 0)
	model:SetAttribute("Look", 0)
	model:SetAttribute("Nickname", npc.Name)
	if npc.Role ~= "" then
		setAttribute(npc, "Role", npc.Role)
	end
	if npc.Kit then
		setAttribute(npc, "Kit", if npc.Defib then "Defib" else "Medic")
	end
	byModel[model] = npc
	table.insert(ordered, npc)
	summary(npc)
	model.Parent = parent
	local scale = if slot
		then slot.Scale
		elseif npc.Role == "Brute" then NpcConfig.BruteScale
		else prefs.Shape.Scale
	if scale ~= 1 then
		NpcService:Resize(model, scale)
	end
	if not quiet then
		fx():Emit(Wire.Pop, spot + Vector3.new(0, 3, 0), Vector3.yAxis, 1)
	end
	return model
end

function enlist(spot: Vector3, prepare: (npc: Npc) -> ()): Model?
	if #ordered >= math.min(Sandbox.NpcLimit, NpcConfig.Cap) and not makeRoom() then
		return nil
	end
	return spawnAt(spot, nil, false, true, nil, nil, prepare)
end

function NpcService.Spawn(_self: any, at: Vector3?, by: Player?, quiet: boolean?): Model?
	local available = if by then missing[by] else nil
	local useMissing = false
	local mine: { Npc } = {}
	if by then
		for _, npc in ordered do
			if npc.Spawner == by then
				table.insert(mine, npc)
			end
		end
		if available and #available > 0 and #mine + #available >= Sandbox.NpcPerPlayer then
			useMissing = true
		elseif #mine >= Sandbox.NpcPerPlayer then
			remove(table.remove(mine, 1) :: Npc)
		end
	end
	if #ordered >= math.min(Sandbox.NpcLimit, NpcConfig.Cap) and not makeRoom() then
		local oldest = table.remove(mine, 1)
		if not oldest then
			return nil
		end
		remove(oldest)
	end
	local post = if by == nil and at == nil then Haunts.Post(ordered) else nil
	local spot = at or Haunts.Arrive(ordered, post)
	local model = spawnAt(spot, by, post ~= nil, quiet, nil, nil)
	if model and post then
		byModel[model].Post = post
	end
	if model and useMissing and available then
		table.remove(available, 1)
	end
	return model
end

local function safeGround(spot: Vector3): Vector3
	local playground = world.Services.PlaygroundService
	if Site.Inside(spot) and playground:HazardAt(spot, 2) then
		local at = Site.Local(spot)
		local x, z = Nav.Nearest(at.X, at.Z)
		local nearbySpot = if x and z then Site.World(x, z) else nil
		return if nearbySpot and not playground:HazardAt(nearbySpot, 2)
			then nearbySpot
			else Haunts.Arrive(ordered)
	end
	return spot
end

function NpcService.RespawnMissing(_self: any, by: Player, now: number?): Model?
	local slots = missing[by]
	if not slots or #slots == 0 or #ordered >= math.min(Sandbox.NpcLimit, NpcConfig.Cap) then
		return nil
	end
	for index, slot in slots do
		if now and (now - slot.LostAt <= Restock.Delay or watched(slot.LostSpot, true)) then
			continue
		end
		local spot = safeGround(slot.SpawnSpot)
		if now and watched(spot, true) then
			continue
		end
		local model = spawnAt(spot, by, false, true, slot, nil)
		if model then
			table.remove(slots, index)
			if #slots == 0 then
				missing[by] = nil
			end
			fx():Emit(Wire.Revive, spot, Vector3.yAxis, 1)
		end
		return model
	end
	return nil
end

function NpcService.Respawn(_self: any, model: Model): Model?
	local npc = byModel[model]
	if not npc then
		return nil
	end
	local rig = npc.Rig
	local spot = npc.SpawnSpot
	local hip = npc.Attrs.HipHeight or rig.Humanoid.HipHeight
	local stand = standFrame(npc, hip)
	if stand then
		spot = stand.Position - Vector3.yAxis * (hip + rig.Root.Size.Y / 2)
	end
	spot = safeGround(spot)
	local fresh = spawnAt(spot, npc.Spawner, npc.Ambient, true, npc, npc)
	if fresh then
		NpcService.Respawned:Fire(model, fresh)
		fx():Emit(Wire.Revive, spot, Vector3.yAxis, 1)
	end
	return fresh
end

function NpcService.Find(_self: any, item: Instance?): Model?
	local current = item
	while current and current ~= workspace do
		if current:IsA("Model") and byModel[current] then
			return current
		end
		current = current.Parent
	end
	return nil
end

function NpcService.Culprit(_self: any, model: Model, seconds: number): Player?
	local npc = byModel[model]
	if not npc then
		return nil
	elseif npc.HeldBy then
		return npc.HeldBy
	elseif os.clock() - npc.HurtAt > seconds then
		npc.LastHurtBy = nil
	end
	return npc.LastHurtBy
end

function NpcService.Count(_self: any): number
	return #ordered
end

local function blame(npc: Npc, by: Player)
	npc.LastHurtBy, npc.HurtAt = by, os.clock()
end

local function hitMarks(npc: Npc, part: BasePart, amount: number, impulse: Vector3, by: Player?)
	setAttribute(npc, "HitPart", part.Name)
	setAttribute(npc, "HitPower", math.clamp(math.round(amount), 0, 100))
	setAttribute(npc, "HitFrom", if impulse.Magnitude > 0 then impulse.Unit else Vector3.zero)
	setAttribute(npc, "HitBy", if by then by.UserId else 0)
end

function NpcService.Hit(
	_self: any,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3,
	impulse: Vector3,
	by: Player?,
	predicted: boolean?,
	detail: Body.Detail?
): boolean
	local model = NpcService:Find(part)
	local npc = model and byModel[model]
	if not npc or not model then
		return false
	end
	if npc.Rig.Loose[part] then
		NpcService:Push(model, part, impulse * Sandbox.ImpulseScale * part.Mass, by, predicted)
		return true
	end
	local now = os.clock()
	local woke = wake(npc)
	npc.TouchedAt = now
	local wrapped = model:GetAttribute("Wrapped") ~= nil
	local outcome: Body.Outcome? = nil
	if by then
		blame(npc, by)
		npc.Threat = by
		if amount > 0 then
			local deed, tool = Memory.Classify(kind, by)
			Memory.Deed(world, npc, by, deed, 1, now, tool)
			Hazards.Remember(
				npc,
				npc.Rig.Root.Position,
				NpcConfig.Minds.FearRadius,
				NpcConfig.Minds.FearSeconds,
				now
			)
			stimulus("Hurt", part.Position, NpcConfig.WitnessRange, by, npc, nil, nil, deed)
		end
	end
	if amount > 0 and not wrapped then
		hitMarks(npc, part, amount, impulse, by)
		local scaled = if npc.Role == "Brute" then amount * 0.5 else amount
		local before = if by then statuses(npc.Body) else nil
		outcome = damage(npc, part, kind, scaled, point, impulse, now, detail)
		local root = by and by.Character and by.Character.PrimaryPart
		local calm = npc.Law == nil and npc.Body.Alive and npc.Body.Conscious and not physical[npc.Mode]
		if by and root and calm then
			Fight.Provoke(world, npc, by, now)
			if npc.State ~= "Fight" then
				Brain.Scare(world, npc, root.Position, amount * 1.5, now)
			end
		end
		setAttribute(npc, "Hit", (npc.Attrs.Hit or 0) + 1)
		Arms.Struck(world, npc, part, amount, now)
		if by and outcome then
			NpcService.Struck:Fire(model, by, outcome, before)
		end
	end
	local speed = impulse.Magnitude * Sandbox.ImpulseScale
	local sturdy = npc.Role == "Brute" and speed < 80
	if (speed > Sandbox.RagdollSpeed or kind == Body.Blast) and not sturdy then
		ragdoll(npc, now)
	end
	if speed > 0 then
		local quiet = predicted and not woke
		local push = impulse * Sandbox.ImpulseScale
		local body = if npc.Rig.Loose[part] then Ragdoll.Torso(npc.Rig) else part
		NpcService:Push(model, body, push * Ragdoll.Mass(model), by, quiet)
		local severs: { string } = if outcome then outcome.Severs else {}
		for _, name in severs do
			local cut = npc.Rig.Parts[name]
			if cut and npc.Rig.Loose[cut] and not cut.Anchored then
				NpcService:Push(model, cut, push * cut.AssemblyMass, by, quiet)
			end
		end
	end
	summary(npc)
	return true
end

local function claim(npc: Npc, part: BasePart, by: Player): boolean
	local root = by.Character and by.Character.PrimaryPart
	if
		not root
		or (root.Position - part.Position).Magnitude > Sandbox.OwnerReach
		or not part:GetNetworkOwnershipAuto()
	then
		return false
	end
	setOwner(npc, by)
	task.delay(Sandbox.OwnershipSeconds, function()
		if byModel[npc.Rig.Model] == npc and npc.HeldBy == nil and npc.Owner == by then
			autoOwner(npc)
		end
	end)
	return true
end

function NpcService.Push(
	_self: any,
	model: Model,
	part: BasePart,
	impulse: Vector3,
	by: Player?,
	predicted: boolean?
)
	local npc = byModel[model]
	if npc and not npc.Rig.Loose[part] then
		if wake(npc) then
			predicted = false
		end
		npc.TouchedAt = os.clock()
		if by then
			blame(npc, by)
		end
	end
	local settable = part:CanSetNetworkOwnership()
	local owner = if settable then part:GetNetworkOwner() else nil
	if owner == nil and settable and by and npc and not npc.Rig.Loose[part] and claim(npc, part, by) then
		Packets.SandboxPush:FireClient(by, part, impulse)
	elseif owner == nil then
		Ragdoll.Shove(model, part, impulse)
	elseif not (predicted and owner == by) then
		Packets.SandboxPush:FireClient(owner, part, impulse)
	end
end

function NpcService.Ragdoll(_self: any, model: Model, seconds: number?)
	local npc = byModel[model]
	if npc then
		wake(npc)
		npc.TouchedAt = os.clock()
		ragdoll(npc, os.clock(), seconds)
	end
end

function NpcService.Ride(_self: any, model: Model, group: string?)
	local npc = byModel[model]
	if npc then
		if group then
			wake(npc)
		end
		Ragdoll.Ride(npc.Rig, group)
	end
end

function NpcService.Grab(_self: any, model: Model, player: Player): boolean
	local npc = byModel[model]
	if not npc or (npc.HeldBy and npc.HeldBy ~= player) then
		return false
	end
	local now = os.clock()
	local holder = npc.Holder
	if holder then
		Care.Release(world, holder)
	end
	if npc.Mode == "Frozen" then
		npc.Rig.Humanoid.PlatformStand = false
		npc.Mode = "Idle"
	end
	local was = npc.Mode
	ragdoll(npc, now)
	wake(npc)
	npc.TouchedAt = now
	npc.Mode, npc.State, npc.HeldBy = "Held", "Held", player
	setAttribute(npc, "Mode", "Held")
	setAttribute(npc, "State", "Held")
	setOwner(npc, player)
	if npc.Body.Conscious then
		Speech.Say(world, npc, if Memory.Wary(npc, player) then "Held" else "Flying", now, true)
		Speech.Ambient(npc, "Held", now)
	end
	if (was == "Down" or was == "Stuck") and Hazards.Inside(npc, now) then
		Memory.Helped(world, npc, player, now)
	end
	NpcService.Grabbed:Fire(model, player, was)
	return true
end

function NpcService.Lease(_self: any, model: Model, player: Player?)
	local npc = byModel[model]
	if not npc or npc.HeldBy or npc.Mode == "Held" then
		return
	end
	if player then
		setOwner(npc, player)
	else
		autoOwner(npc)
	end
end

function NpcService.Release(_self: any, model: Model, player: Player)
	local npc = byModel[model]
	if not npc or npc.HeldBy ~= player then
		return
	end
	local now = os.clock()
	npc.HeldBy = nil
	npc.TouchedAt = now
	blame(npc, player)
	npc.Mode = if npc.Body.Alive then "Down" else "Dead"
	npc.State = npc.Mode
	setAttribute(npc, "Mode", npc.Mode)
	setAttribute(npc, "State", npc.Mode)
	npc.DownSince, npc.Settled = now, 0
	Speech.Ambient(npc, "", now)
	task.delay(Sandbox.OwnershipSeconds, function()
		if byModel[model] == npc and npc.HeldBy == nil and not model:GetAttribute("City") then
			autoOwner(npc)
		end
	end)
end

function NpcService.Body(_self: any, model: Model): Body.State?
	local npc = byModel[model]
	return if npc then npc.Body else nil
end

local function revived(npc: Npc, by: Player?, now: number)
	local state = if npc.HeldBy then "Held" else "Down"
	Brain.Enter(world, npc, state, state, now, nil, nil)
	npc.DownSince, npc.Settled = now, 0
	npc.Zombie = false
	setAttribute(npc, "DiedAt", nil)
	setAttribute(npc, "Gibbed", nil)
	fx():Emit(Wire.Revive, Ragdoll.Torso(npc.Rig).Position, Vector3.yAxis, 1)
	Speech.Say(world, npc, "Revived", now, true)
	if by then
		Memory.Deed(world, npc, by, "Saved", 1, now)
		stimulus("Help", Ragdoll.Torso(npc.Rig).Position, NpcConfig.WitnessRange, by, npc, nil, nil, "Saved")
	end
	NpcService.Saved:Fire(npc.Rig.Model, by)
end

local function restore(npc: Npc, now: number)
	if npc.Holder then
		Care.Release(world, npc.Holder)
	end
	local rig = npc.Rig
	for _, joint in rig.Joints do
		if joint.Detached then
			ragdoll(npc, now)
			break
		end
	end
	Ragdoll.Repair(rig)
	for _, limb in rig.Limbs do
		npc.Attrs["Bruise" .. limb.Name] = nil
		npc.Attrs["ShownBruise" .. limb.Name] = nil
	end
	for _, entry in tintKinds do
		npc.Attrs["Tint" .. entry[1]] = nil
	end
	npc.Hits.Limp, npc.Hits.ThighLimp = nil, nil
	rig.Model:SetAttribute("Char", nil)
	rig.Model:SetAttribute("Acid", nil)
	setAttribute(npc, "Restored", (npc.Attrs.Restored or 0) + 1)
end

local function special(npc: Npc, key: string, now: number): (boolean?, string?)
	local body = npc.Body
	if key == "Revive" then
		local was = body.Alive and npc.Mode ~= "Dead"
		if not Ragdoll.CanRestore(npc.Rig) or not Body.Revive(body, now, true) then
			return false, nil
		end
		restore(npc, now)
		npc.Zombie = false
		return true, if was then "Relief" else "Revived"
	elseif key == "Revived" then
		return not body.Alive or body.HeartStopped, "Revived"
	elseif key == "Zombie" then
		if npc.Zombie then
			return false, nil
		end
		Body.StartInfection(body)
		return true, "Infected"
	elseif key == "Sleep" then
		local ok = Body.Treat(body, "Sleep", nil, now)
		if ok then
			npc.Sleepwalk = now + NpcConfig.SleepwalkSeconds
		end
		return ok, "Sleepy"
	end
	return nil, nil
end

local function treated(npc: Npc, line: string?, by: Player?, now: number)
	fx():Emit(Wire.Heal, Ragdoll.Torso(npc.Rig).Position, Vector3.yAxis, 1)
	if npc.Body.Conscious and line then
		Speech.Say(world, npc, line, now, true)
	end
	if by then
		Memory.Helped(world, npc, by, now, true)
		stimulus("Help", Ragdoll.Torso(npc.Rig).Position, NpcConfig.WitnessRange, by, npc, nil, nil, "Healed")
	end
end

function NpcService.Treat(_self: any, model: Model, key: string, part: BasePart?, by: Player?): boolean
	local npc = byModel[model]
	if not npc then
		return false
	end
	local now = os.clock()
	local body = npc.Body
	local wasDead = not body.Alive
	local wasStopped = body.HeartStopped
	wake(npc)
	npc.TouchedAt = now
	local done, line = special(npc, key, now)
	if done == nil then
		done, line = Body.Treat(body, key, if part then part.Name else nil, now)
	end
	if not done then
		if line == "Misuse" and body.Conscious and body.Alive then
			Speech.Say(world, npc, "Misuse", now, true)
		end
		summary(npc)
		return false
	end
	if body.Alive and (wasDead or npc.Mode == "Dead") then
		revived(npc, by, now)
	elseif body.Alive and wasStopped and not body.HeartStopped then
		NpcService.Saved:Fire(model, by)
	elseif key ~= "Zombie" and key ~= "Sleep" then
		treated(npc, line, by, now)
	elseif line then
		Speech.Say(world, npc, line, now, true)
	end
	if part and (key == "Bandage" or key == "Splint") then
		fx():Mark(part, if key == "Bandage" then Wire.Bandage else Wire.Splint, Vector3.zero)
	end
	if key == "Sleep" then
		ragdoll(npc, now, 18)
	end
	if key == "MedicineDart" or key == "Medkit" then
		body.Down = 0
	end
	if by then
		npc.Fear = 0
	end
	tints(npc)
	NpcService.Treated:Fire(model, key, by)
	summary(npc)
	return true
end

function NpcService.Cpr(_self: any, model: Model, on: boolean): string?
	local npc = byModel[model]
	if not npc then
		return "Gone"
	end
	local body = npc.Body
	wake(npc)
	npc.TouchedAt = os.clock()
	local block = Body.CprBlock(body)
	body.Pumping = on and block == nil
	return block
end

function NpcService.CprCheck(_self: any, model: Model, by: Player?): boolean
	local npc = byModel[model]
	if not npc then
		return false
	end
	local body = npc.Body
	body.Pumping = false
	local wasDead = not body.Alive
	local now = os.clock()
	if not Body.CprCheck(body) then
		body.Pumping = Body.CprBlock(body) == nil
		return false
	end
	if wasDead then
		revived(npc, by, now)
	else
		NpcService.Saved:Fire(model, by)
		if by then
			Memory.Helped(world, npc, by, now, true)
		end
	end
	summary(npc)
	return true
end

function NpcService.ReviveAll(_self: any, by: Player)
	Graves.Clear()
	local replace: { Npc } = {}
	local now = os.clock()
	for _, npc in ordered do
		if npc.Patient then
			Care.Release(world, npc)
		end
	end
	for _, npc in ordered do
		local body, model = npc.Body, npc.Rig.Model
		local stopped = body.HeartStopped
		local captive = model:GetAttribute("Busy") == "Strapped" or model:GetAttribute("Cocoon") == true
		local inHazard = physical[npc.Mode]
			and world.Services.PlaygroundService:HazardAt(Ragdoll.Torso(npc.Rig).Position, 2)
		if not body.Alive or body.Zombie or captive or inHazard or not special(npc, "Revive", now) then
			table.insert(replace, npc)
			continue
		end
		wake(npc)
		npc.Fear, npc.Sleepwalk = 0, 0
		if stopped then
			NpcService.Saved:Fire(model, by)
		end
		summary(npc)
	end
	for _, npc in replace do
		if byModel[npc.Rig.Model] == npc then
			local fresh = NpcService:Respawn(npc.Rig.Model)
			if fresh then
				NpcService.Saved:Fire(fresh, by)
				RunService.Heartbeat:Wait()
			end
		end
	end
	for _, owner in Players:GetPlayers() do
		while NpcService:RespawnMissing(owner) do
			RunService.Heartbeat:Wait()
		end
	end
end

function NpcService.Clear(_self: any, by: Player)
	missing[by] = nil
	for _, npc in table.clone(ordered) do
		if npc.Spawner == by then
			remove(npc)
		end
	end
end

function NpcService.Cut(_self: any, part: BasePart, impulse: Vector3, by: Player?): boolean
	local model = NpcService:Find(part)
	local npc = model and byModel[model]
	if not npc then
		return false
	end
	local now = os.clock()
	wake(npc)
	local before = statuses(npc.Body)
	local outcome = Cuts.Apply(npc, part, impulse, fx(), now)
	if not outcome then
		return false
	end
	if by then
		blame(npc, by)
		local _, tool = Memory.Classify(Body.Sharp, by)
		Memory.Deed(world, npc, by, "Cut", 1, now, tool)
	end
	react(npc, outcome, part.Position, impulse, now)
	summary(npc)
	if by then
		NpcService.Struck:Fire(model, by, outcome, before)
	end
	return true
end

function NpcService.Despawn(_self: any, model: Model, by: Player?, own: boolean): boolean
	local npc = byModel[model]
	if not npc or (own and npc.Spawner ~= by) then
		return false
	end
	fx():Emit(Wire.Pop, Ragdoll.Torso(npc.Rig).Position, Vector3.yAxis, 1)
	remove(npc)
	return true
end

function NpcService.Each(_self: any): { Model }
	local list = table.create(#ordered)
	for _, npc in ordered do
		table.insert(list, npc.Rig.Model)
	end
	return list
end

function NpcService.Remove(_self: any, model: Model)
	local npc = byModel[model]
	if npc then
		remove(npc, "Lost")
	end
end

local function pristine(npc: Npc): boolean
	local attributes = npc.Attrs
	return npc.TouchedAt == npc.Born
		and npc.HurtAt == 0
		and npc.Spawner == nil
		and npc.HeldBy == nil
		and npc.Holder == nil
		and npc.Carried == nil
		and npc.Hold == nil
		and not npc.Ambient
		and not npc.Zombie
		and not npc.Asleep
		and not npc.Rig.Ragdolled
		and (npc.Seat ~= nil or not npc.Rig.Root.Anchored)
		and attributes.GetUp == nil
		and attributes.Limbs == "......"
		and attributes.Blood == 100
		and npc.Rig.Model:GetAttribute("Busy") == nil
		and Brain.Calm(npc)
end

function NpcService.Pristine(_self: any, model: Model): boolean
	local npc = byModel[model]
	return npc ~= nil and pristine(npc)
end

function NpcService.Relocate(_self: any, model: Model, spot: Vector3): boolean
	local npc = byModel[model]
	if not npc or not pristine(npc) then
		return false
	end
	local now, rig = os.clock(), npc.Rig
	Benches.Leave(world, npc, true)
	Ring.Forget(world, npc)
	release(npc, true)
	Move.Stop(npc)
	setOwner(npc, nil)
	model:PivotTo(
		CFrame.new(spot + Vector3.new(0, 3.2 * npc.Scale, 0))
			* CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
	)
	placeRoot(rig, rig.Root.CFrame)
	autoOwner(npc)
	npc.LastSpot, npc.SpawnSpot = spot, spot
	npc.LastVelocity, npc.Air, npc.Stuck = Vector3.zero, 0, 0
	npc.Threat, npc.Target, npc.Grudge, npc.AngryAt, npc.Follow, npc.OrderBy = nil, nil, nil, nil, nil, nil
	npc.Fear, npc.Anger, npc.Home = 0, 0, nil
	table.clear(npc.Fears)
	Brain.Idle(world, npc, now, 1)
	model:SetAttribute("Despawn", nil)
	return true
end

function NpcService.Say(_self: any, model: Model, key: string, force: boolean?)
	local npc = byModel[model]
	if npc then
		Speech.Say(world, npc, key, os.clock(), force)
	end
end

function NpcService.Emote(_self: any, model: Model, pose: string, seconds: number, target: (() -> Vector3?)?)
	local npc = byModel[model]
	if npc and not physical[npc.Mode] and npc.Body.Conscious and not npc.Zombie then
		Orders.Emote(world, npc, pose, math.clamp(seconds, 0.5, 60), os.clock(), target)
	end
end

function NpcService.Throw(_self: any, model: Model, seconds: number)
	local npc = byModel[model]
	if npc then
		npc.Thrown = os.clock() + seconds
	end
end

function NpcService.Hold(_self: any, model: Model, pose: string?): boolean
	local npc = byModel[model]
	if not npc then
		return false
	end
	if pose then
		local body = npc.Body
		local rising = npc.Mode == "Down" and body.Alive and Body.CanRise(body)
		if (physical[npc.Mode] and not rising) or not body.Conscious or npc.Zombie then
			return false
		end
		if rising then
			wake(npc)
			setOwner(npc, nil)
			Ragdoll.Set(npc.Rig, false)
			standUp(npc)
			npc.LastVelocity, npc.Goal = Vector3.zero, nil
		end
	end
	Move.Stop(npc)
	npc.Hold = pose
	if pose and npc.Mode == "Down" then
		Brain.Enter(world, npc, "Idle", "Idle", os.clock(), 2, nil)
	end
	setAttribute(npc, "Pose", pose)
	return true
end

function NpcService.Watch(_self: any, model: Model, point: Vector3, seconds: number)
	local npc = byModel[model]
	if not npc or physical[npc.Mode] or not npc.Body.Conscious or npc.Zombie then
		return
	end
	local now = os.clock()
	if seconds <= 0 then
		if npc.State == "Spectate" then
			Brain.Enter(world, npc, "Idle", "Idle", now, 1, nil)
		end
		return
	end
	Brain.Spectate(world, npc, point, seconds, now)
end

function NpcService.Scare(_self: any, target: any, center: any, seconds: any, scarer: any)
	local now = os.clock()
	local by = if typeof(scarer) == "Instance" and scarer:IsA("Player") then scarer else nil
	if typeof(target) == "Instance" and target:IsA("Model") then
		local npc = byModel[target]
		if npc and typeof(center) == "Vector3" and not physical[npc.Mode] then
			Brain.Scare(world, npc, center, 80, now)
			stimulus("Scream", npc.Rig.Root.Position, 12, by, npc)
			if type(seconds) == "number" and npc.State == "Panic" then
				npc.Until = now + seconds
			end
		end
		return
	end
	if typeof(target) ~= "Vector3" then
		return
	end
	local radius = if type(center) == "number" then center else 40
	for _, npc in Grid.Near(target, radius, nearby) do
		if not physical[npc.Mode] then
			Brain.Scare(world, npc, target, 80, now)
		end
	end
	Hazards.Incident(world, target, radius, if type(seconds) == "number" then seconds else nil, false)
	stimulus("Scream", target, radius, by, nil)
end

function NpcService.Incident(_self: any, first: any, second: any, third: any, fourth: any)
	if typeof(first) == "Vector3" then
		local radius = if type(second) == "number" then second else nil
		local seconds = if type(third) == "number" then third else nil
		Hazards.Incident(world, first, radius, seconds, false)
		stimulus("Spectacle", first, radius or 30, nil, nil, 0.4)
		return
	end
	if typeof(second) ~= "Vector3" then
		return
	end
	local victim = if typeof(fourth) == "Instance" and fourth:IsA("Model") then byModel[fourth] else nil
	local dead = victim ~= nil and not victim.Body.Alive
	Hazards.Incident(world, second, if type(third) == "number" then math.min(third, 22) else nil, nil, dead)
	stimulus(if dead then "Kill" else "Hurt", second, NpcConfig.WitnessRange, nil, victim)
end

function NpcService.Errand(
	_self: any,
	model: Model,
	target: Vector3,
	finish: (ok: boolean) -> (),
	reach: number?
)
	local npc = byModel[model]
	if not npc or physical[npc.Mode] or not npc.Body.Alive then
		task.spawn(finish, false)
		return
	end
	local previous = npc.Errand
	if previous then
		task.spawn(previous, false)
	end
	Care.Release(world, npc)
	npc.Errand, npc.ErrandReach = finish, reach
	npc.Home = target
	Brain.Enter(world, npc, "Errand", "Wander", os.clock(), 30, nil)
end

function NpcService.Stray(_self: any, model: Model, seconds: number)
	local npc = byModel[model]
	if npc and not physical[npc.Mode] then
		local now = os.clock()
		Move.Stop(npc)
		Brain.Enter(world, npc, "Stuck", "Stuck", now, seconds, "SwimStruggle")
		Speech.Ambient(npc, "Stuck", now)
	end
end

function NpcService.Shockwave(_self: any, center: Vector3, radius: number, power: number, by: Player?)
	local now = os.clock()
	local list = table.clone(Grid.Near(center, radius, nearby))
	table.sort(list, function(a, b)
		return (a.Rig.Root.Position - center).Magnitude < (b.Rig.Root.Position - center).Magnitude
	end)
	local flung = 0
	for _, npc in list do
		local torso = Ragdoll.Torso(npc.Rig)
		local offset = torso.Position - center
		local falloff = math.clamp(1 - offset.Magnitude / radius, 0, 1) ^ 1.5
		if flung < NpcConfig.Shockwave and falloff > 0.02 then
			flung += 1
			local speed = math.clamp(40 + (power - 40) * falloff, 40, math.max(power, 40))
			local flat = offset * Vector3.new(1, 0, 1)
			local direction = (if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis)
				+ Vector3.new(0, 0.35, 0)
			ragdoll(npc, now, random:NextNumber(2, 4))
			if not npc.Rig.Model:GetAttribute("Wrapped") and npc.Body.Alive then
				Body.Hit(npc.Body, "UpperTorso", Body.Blunt, 5, now)
			end
			world.Push(npc, torso, direction.Unit * speed)
			if by then
				blame(npc, by)
			end
		elseif Brain.Calm(npc) then
			Brain.Enter(world, npc, "Stumble", "Hurt", now, 1.2, "Stumble")
		end
	end
	stimulus("Spectacle", center, radius + 40, by, nil)
	task.delay(1.2, function()
		for index, npc in list do
			if index > 2 then
				break
			end
			if npc.Body.Alive and npc.Body.Conscious and byModel[npc.Rig.Model] == npc then
				Speech.Say(world, npc, "Landing", os.clock(), true)
			end
		end
	end)
end

function NpcService.Wake(_self: any, position: Vector3, velocity: Vector3)
	if velocity.Magnitude > NpcConfig.WakeSpeed then
		wakeOf(position, velocity, os.clock())
	end
end

function NpcService.Bury(_self: any, model: Model, _by: Player?): boolean
	local npc = byModel[model]
	if not npc or npc.Body.Alive or npc.HeldBy then
		return false
	end
	local torso = Ragdoll.Torso(npc.Rig).Position
	local spot = CFrame.new(Vector3.new(torso.X, Site.Floor, torso.Z))
	Graves.Make(Folders.Get("Graves"), spot, npc.Name, npc.Body.Limbs.Head.Severed)
	fx():Emit(Wire.Dig, torso, Vector3.yAxis, 6)
	remove(npc, "Lost")
	for _, other in Grid.Near(torso, NpcConfig.MournRange, nearby) do
		if Brain.Calm(other) and other.Task == "" then
			Speech.Say(world, other, "Bury", os.clock())
			break
		end
	end
	return true
end

function NpcService.SetGraveyard(_self: any, yard: CFrame)
	world.Graveyard = yard
end

function NpcService.SetNoDeath(_self: any, on: boolean)
	world.NoDeath = on
	for _, npc in ordered do
		npc.Body.Immortal = npc.Law == nil and (on or npc.Undying)
	end
end

function NpcService.Resize(_self: any, model: Model, scale: number)
	local npc = byModel[model]
	if not npc then
		return
	end
	local size = math.clamp(scale, 0.25, 4)
	wake(npc)
	pcall(model.ScaleTo, model, size)
	npc.Scale = size
	Body.Resize(npc.Body, size)
	setAttribute(npc, "Scale", size)
	local now = os.clock()
	if size >= NpcConfig.Giant then
		Speech.Say(world, npc, "Grown", now, true)
		stimulus("Spectacle", npc.Rig.Root.Position, 80, nil, npc)
	elseif size <= NpcConfig.Mini then
		Speech.Say(world, npc, "Shrunk", now, true)
	end
end

function NpcService.Brawl(_self: any, first: Model, second: Model)
	local a, b = byModel[first], byModel[second]
	if a and b then
		local now = os.clock()
		Fight.Grudge(world, a, b, now)
		Fight.Grudge(world, b, a, now)
	end
end

function NpcService.RingPair(_self: any, center: Vector3): (Model?, Model?)
	local first, second = Ring.Pair(world, center)
	return if first then first.Rig.Model else nil, if second then second.Rig.Model else nil
end

function NpcService.RingBout(_self: any, first: Model, second: Model, arena: Ring.Arena): Ring.Bout?
	local a, b = byModel[first], byModel[second]
	return if a and b then Ring.Start(world, a, b, arena, os.clock()) else nil
end

function NpcService.RingStop(_self: any, bout: Ring.Bout)
	Ring.Stop(world, bout)
end

function NpcService.Stimulus(
	_self: any,
	kind: string,
	position: Vector3,
	radius: number?,
	by: Player?,
	loudness: number?,
	source: Instance?
)
	stimulus(kind, position, radius or 40, by, nil, loudness, source)
end

function NpcService.Remember(_self: any, model: Model, player: Player, deed: string, weight: number?)
	local npc = byModel[model]
	if not npc or not NpcConfig.Minds.Deeds[deed] then
		return
	end
	local now = os.clock()
	Memory.Deed(world, npc, player, deed, weight or 1, now)
	local bad = Recall.Index(deed, NpcConfig.Minds)
	local at = npc.Rig.Root.Position
	stimulus(if bad then "Hurt" else "Help", at, NpcConfig.WitnessRange, player, npc, nil, nil, deed)
end

function NpcService.Standing(_self: any, model: Model, player: Player): number
	local npc = byModel[model]
	return if npc then Recall.Standing(npc.Memory[player.UserId]) else 0
end

function NpcService.Recall(_self: any, model: Model, player: Player): { [string]: any }?
	local npc = byModel[model]
	local entry = npc and npc.Memory[player.UserId]
	if not npc or not entry then
		return nil
	end
	local now = os.clock()
	local mood = Recall.Mood(entry, now, NpcConfig.Minds)
	return {
		Standing = Recall.Standing(entry),
		Fear = entry.Fear,
		Friend = mood == "Friend",
		Grudge = mood == "Grudge" or mood == "Afraid",
		Met = entry.Met,
		Seen = if entry.Seen > -1000 then now - entry.Seen else math.huge,
		Episodes = table.clone(entry.Episodes),
		Witnessed = table.clone(entry.Witnessed),
		Feared = if entry.Feared ~= "" then entry.Feared else nil,
	}
end

function NpcService.Grudge(_self: any, model: Model): (Player?, number)
	local npc = byModel[model]
	if not npc then
		return nil, 0
	end
	local present: { [number]: boolean } = {}
	for _, player in Players:GetPlayers() do
		present[player.UserId] = true
	end
	local id, amount = Recall.Grudge(npc.Memory, present, os.clock(), NpcConfig.Minds)
	return if id then Players:GetPlayerByUserId(id) else nil, amount
end

function NpcService.Witnesses(_self: any, player: Player, seconds: number?): { Model }
	local now = os.clock()
	local window = seconds or NpcConfig.Minds.WitnessFor
	local found = {}
	for _, npc in ordered do
		local entry = npc.Memory[player.UserId]
		local deed = entry and NpcConfig.Minds.Deeds[entry.Doing]
		if entry and deed and deed.Score < 0 and now - entry.Seen <= window and npc.Body.Alive then
			table.insert(found, npc.Rig.Model)
		end
	end
	return found
end

function NpcService.DisplayName(_self: any, model: Model): string?
	local npc = byModel[model]
	return if npc then npc.Name else nil
end

function NpcService.Talk(_self: any, player: Player, model: any, kind: any, code: any, flags: any)
	if not talkLimit:Allow(player) or typeof(model) ~= "Instance" or not model:IsA("Model") then
		return
	end
	local npc = byModel[model]
	local intent = Talk.Unpack(kind, code, flags)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not npc or npc.Law or not intent or not root or not root:IsA("BasePart") then
		return
	end
	if (root.Position - npc.Rig.Root.Position).Magnitude > NpcConfig.TalkRange * math.max(1, npc.Scale) then
		return
	end
	Orders.Talk(world, npc, player, intent, os.clock())
	NpcService.Talked:Fire(model, player, Talk.Name(intent))
end

function NpcService.Arm(_self: any, model: Model, key: string?): boolean
	local npc = byModel[model]
	return npc ~= nil and Arms.Give(world, npc, key, nil)
end

function NpcService.Armed(_self: any, model: Model): string?
	local npc = byModel[model]
	return if npc then Arms.Held(npc) else nil
end

function NpcService.Engage(_self: any, model: Model, target: Model | Player | nil, intent: string?): boolean
	local npc = byModel[model]
	if not npc or npc.Law or npc.Zombie or not npc.Body.Conscious then
		return false
	end
	local now = os.clock()
	local other = if typeof(target) == "Instance" and target:IsA("Model") then byModel[target] else nil
	local player = if typeof(target) == "Instance" and target:IsA("Player") then target else nil
	if intent == "Help" then
		return other ~= nil and Care.Send(world, npc, other, now)
	end
	return Arms.Engage(world, npc, other, player, intent or "Attack", now)
end

function NpcService.Tend(_self: any, medic: Model, patient: Model): boolean
	local helper, hurt = byModel[medic], byModel[patient]
	return helper ~= nil and hurt ~= nil and Care.Send(world, helper, hurt, os.clock())
end

function NpcService.Drop(_self: any, model: Model): Model?
	local npc = byModel[model]
	return if npc then Arms.Drop(world, npc, nil) else nil
end

function NpcService.Show(_self: any, model: Model, key: string?)
	local npc = byModel[model]
	if npc then
		Arms.Show(world, npc, key)
	end
end

function NpcService.Treatment(_self: any, model: Model, held: string?): string?
	local npc = byModel[model]
	return if npc then ArmsData.Treatment(npc.Body, held) else nil
end

function NpcService.ArmsStats(_self: any): { [string]: number }
	return Arms.Stats()
end

return NpcService
