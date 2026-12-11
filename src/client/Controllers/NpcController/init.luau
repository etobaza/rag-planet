--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local Names = require(ReplicatedStorage.Sandbox.Names)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Rig = require(ReplicatedStorage.Sandbox.Joints)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Packets = require(ReplicatedStorage.Packets)
local Aim = require(script.Aim)
local Bubbles = require(script.Bubbles)
local Clips = require(script.Clips)
local Face = require(script.Face)
local Fade = require(script.Fade)
local Feet = require(script.Feet)
local Flinch = require(script.Flinch)
local Gait = require(script.Gait)
local Gestures = require(script.Gestures)
local Internals = require(script.Internals)
local Joints = require(script.Joints)
local LookAt = require(script.LookAt)
local LoopBlend = require(script.LoopBlend)
local Poses = require(script.Poses)
local Posture = require(script.Posture)
local Scan = require(script.Scan)
local Status = require(script.Status)
local Summary = require(script.Summary)
local Types = require(script.Types)
local Voice = require(script.Voice)
local Weapon = require(script.Weapon)

type Npc = Types.Npc

local NpcController = { Name = "NpcController" }
local sweepParams = RaycastParams.new()
sweepParams.RespectCanCollide = true
local controllers: { [string]: any } = {}
local tracked: { Npc } = {}
local order: { Npc } = {}
local byModel: { [Model]: Npc } = {}
local byId: { [number]: Npc } = {}
local fading: { Npc } = {}
local statusActive: { Npc } = {}
local passers: { BasePart } = {}
local connections: { RBXScriptConnection } = {}
local showEmoji = true
local emojiLink: { Disconnect: (any) -> () }? = nil
local fxConnection: { Disconnect: (self: any) -> () }? = nil
local localPlayer = Players.LocalPlayer
local random = Random.new()
local alive = false
local ghostFolder: Folder? = nil
local npcFolder: Instance? = nil
local cameraPosition = Vector3.zero
local cameraLook = Vector3.zAxis
local nextTier = 0
local nextPassers = 0
local lastHit: Model? = nil
local hitStamp = Vide.source(0)
local xrayNpc: Npc? = nil
local xrayList: { Highlight } = {}
local pulses: { [Npc]: { Highlight } } = {}
local eventCount = 0
local eventKinds: { number } = table.create(16, 0)
local eventPoints: { Vector3 } = table.create(16, Vector3.zero)
local eventTimes: { number } = table.create(16, 0)
local noticeKinds: { [number]: boolean } = {
	[Wire.Blast] = true,
	[Wire.Gibs] = true,
	[Wire.Shatter] = true,
	[Wire.Zap] = true,
	[Wire.Fire] = true,
	[Wire.Gush] = true,
	[Wire.Pop] = true,
	[Wire.Revive] = true,
	[Wire.Shot] = true,
}
local ragdollModes: { [string]: boolean } = { Down = true, Held = true, Dead = true }

local function attribute(model: Model, name: string): any
	return model:GetAttribute(name)
end

local function numberOf(model: Model, name: string, default: number): number
	local value = attribute(model, name)
	return if type(value) == "number" then value else default
end

local function reaction(distance: number): number
	local delay = NpcLook.ReactionDelay
	return random:NextNumber(delay[1], delay[2]) + distance / 120
end

local function addTo(list: { Npc }, npc: Npc)
	if not table.find(list, npc) then
		table.insert(list, npc)
	end
end

local function removeFrom(list: { Npc }, npc: Npc)
	local index = table.find(list, npc)
	if index then
		list[index] = list[#list]
		list[#list] = nil
	end
end

local function resolveLook(value: number): BasePart?
	if value > 0 then
		local player = Players:GetPlayerByUserId(value)
		local character = player and player.Character
		local head = character and character:FindFirstChild("Head")
		return if head and head:IsA("BasePart") then head else nil
	elseif value < 0 then
		local other = byId[-value]
		return other and other.Head
	end
	return nil
end

local function updateLegs(npc: Npc)
	local limbs = npc.Limbs
	local left, right = string.sub(limbs, 5, 5), string.sub(limbs, 6, 6)
	local bad = (if left == "b" or left == "x" then 1 else 0)
		+ (if right == "b" or right == "x" then 1 else 0)
	npc.Legs = if bad >= 2
		then "Drag"
		elseif left == "x" or right == "x" then "Hop"
		elseif bad == 1 or left == "w" or right == "w" then "Limp"
		else "Ok"
	npc.TorsoHurt = string.sub(limbs, 2, 2) ~= "."
end

local function standUp(npc: Npc, now: number)
	npc.Ragdolled = false
	npc.LastPosition = npc.Root.Position
	npc.GaitAt, npc.NextGait = now, now
	npc.Airborne = 0
	npc.Facing, npc.TurnAngle = nil, 0
end

local function applyMode(npc: Npc, now: number)
	local mode = attribute(npc.Model, "Mode")
	mode = if type(mode) == "string" then mode else "Idle"
	local before = npc.Mode
	npc.Mode = mode
	Scan.Mode(npc, before, mode)
	local ragdolled = ragdollModes[mode] == true and not npc.Status.Frozen
	if ragdolled == npc.Ragdolled then
		return
	end
	if ragdolled then
		npc.Ragdolled = true
		Ragdoll.Collide(npc.Model, npc.PartList)
		npc.Rise = 0
		npc.LoopTrack = nil
		npc.PelvisWorld = nil
		table.clear(npc.Snapshot)
		Joints.Release(npc)
		Clips.StopAll(npc, if mode == "Dead" then 0.35 else 0.1)
		npc.SnapshotAt = 0
		Poses.Refresh(npc)
		if mode == "Held" and npc.Awake and npc.Alive then
			Voice.Say(npc, "Scared", now)
		end
	else
		standUp(npc, now)
		Poses.Refresh(npc)
	end
end

local function hitDirection(npc: Npc): Vector3
	local from = attribute(npc.Model, "HitFrom")
	if typeof(from) == "Vector3" then
		return from
	end
	local target = npc.Look.Target
	local origin = if target and target.Parent then target.Position else cameraPosition
	return npc.Torso.Position - origin
end

local function ripple(source: Npc, now: number)
	local origin = source.Root.Position
	for _, other in tracked do
		if other ~= source and other.Tier == 2 and not other.Ragdolled and other.Awake then
			local distance = (other.Root.Position - origin).Magnitude
			if distance < NpcLook.RippleDistance then
				local delay = reaction(distance)
				LookAt.Notice(other, source.Head, nil, now, delay)
				if distance < 8 then
					Flinch.Start(other, "UpperTorso", 14, other.Root.Position - origin, now + delay)
				end
			end
		end
	end
end

local function onHit(npc: Npc, now: number)
	local model = npc.Model
	local part = attribute(model, "HitPart")
	local partName = if type(part) == "string" and Flinch.Known(part) then part else "UpperTorso"
	local by = attribute(model, "HitBy")
	local userId = if type(by) == "number" then by else nil
	Scan.Hit(npc, if type(part) == "string" then part else nil, userId)
	npc.HitAt = now
	if userId == localPlayer.UserId or (userId == nil and npc.Distance < 70) then
		lastHit = model
		hitStamp(Vide.untrack(hitStamp) + 1)
	end
	if npc.Ragdolled or npc.Tier < 2 or npc.Status.Frozen then
		return
	end
	local power = numberOf(model, "HitPower", 40)
	Flinch.Start(npc, partName, power, hitDirection(npc), now)
	Poses.React(npc, partName, power, now)
	ripple(npc, now)
	if npc.Awake and npc.Alive then
		Voice.Say(npc, "Hurt", now)
	end
end

local function onLine(npc: Npc, now: number)
	local code = attribute(npc.Model, "Line")
	if type(code) ~= "number" or code <= 0 then
		return
	end
	local mood = Lines.Key(code)
	if not mood then
		return
	end
	local emoji, text, color, voice, seconds = Lines.Read(code)
	if not showEmoji then
		emoji = ""
	end
	local tone = Lines.Tone[mood]
	text = string.gsub(text, "{name}", function()
		return tostring(npc.Model:GetAttribute("Nickname") or npc.Name)
	end)
	text = string.gsub(text, "{you}", function()
		local look = npc.Model:GetAttribute("Look")
		local player = if type(look) == "number" and look > 0 then Players:GetPlayerByUserId(look) else nil
		return if player then player.DisplayName else "you"
	end)
	local shown = if text ~= "" and emoji ~= "" then `{emoji}  {text}` elseif text ~= "" then text else emoji
	if shown ~= "" then
		Bubbles.Show(npc, shown, Color3.fromHex(color), seconds, now, cameraPosition)
	end
	Face.Talk(npc, tone, seconds, now, mood, text)
	if npc.Tier < 1 or not npc.Alive then
		return
	end
	if mood == "Phone" and npc.Head then
		controllers.AudioController:Play("Gadget/Dial", npc.Head)
	end
	if
		(mood == "Chat" or mood == "ChatReply" or mood == "Gossip")
		and npc.Awake
		and not npc.Status.Frozen
		and not npc.PoseTrack
		and not npc.ActionTrack
	then
		Poses.Action(
			npc,
			if npc.Variant == 0 then "Talk" else "Talk2",
			math.min(seconds, 2),
			Enum.AnimationPriority.Action,
			now
		)
	end
	if voice ~= "Chatter" then
		Voice.Say(npc, voice, now)
	end
	local fx = controllers.FxController
	if (voice == "Cough" or voice == "Gag") and fx and type(fx.Pulse) == "function" then
		fx:Pulse(npc.Model, "Cough", seconds)
	end
end

local function onLimbs(npc: Npc, now: number)
	local value = attribute(npc.Model, "Limbs")
	local limbs = if type(value) == "string" then value else "......"
	local before = npc.Limbs
	npc.Limbs = limbs
	updateLegs(npc)
	Weapon.Refresh(npc)
	for _, limb in Scan.Limbs(npc, before, limbs) do
		if npc.Tier >= 1 and not Internals.Enabled() then
			Status.BoneFlash(npc, limb, now)
		end
	end
	if string.find(limbs, "x", 1, true) and not string.find(before, "x", 1, true) and npc.Alive then
		Voice.Say(npc, "Hurt", now)
	end
end

local function onBlood(npc: Npc, now: number)
	local blood = numberOf(npc.Model, "Blood", 100)
	if blood >= npc.Blood + 3 and npc.Alive then
		Status.Mend(npc, now)
		addTo(statusActive, npc)
	end
	npc.Blood = blood
end

local function onAlive(npc: Npc, now: number)
	local value = attribute(npc.Model, "Alive") ~= false
	if value == npc.Alive then
		return
	end
	npc.Alive = value
	Weapon.Refresh(npc)
	Scan.Flag(npc, "Alive", value)
	if value then
		Status.Mend(npc, now)
		addTo(statusActive, npc)
		Voice.Say(npc, "Surprise", now)
	end
	Poses.Refresh(npc)
end

local function onAwake(npc: Npc, _now: number)
	local value = attribute(npc.Model, "Awake") ~= false
	if value ~= npc.Awake then
		npc.Awake = value
		Scan.Flag(npc, "Awake", value)
		Poses.Refresh(npc)
	end
end

local voiceCues: { [string]: string } =
	{ Burning = "Panic", Shocked = "Hurt", Zombie = "Groan", Poison = "Cough", Scald = "Hurt" }

local function truthy(value: any): boolean
	return value == true or (type(value) == "number" and value > 0)
end

local function onStatus(npc: Npc, name: string, now: number)
	local value = attribute(npc.Model, name)
	local previous = truthy((npc.Status :: any)[name])
	Status.Set(npc, name, value, now)
	local current = truthy((npc.Status :: any)[name])
	if current ~= previous then
		Scan.Flag(npc, name, current)
		if current and voiceCues[name] and npc.Awake and npc.Alive then
			Voice.Say(npc, voiceCues[name], now)
		end
	end
	if Status.Active(npc, now) then
		addTo(statusActive, npc)
	end
end

local function onFrozen(npc: Npc, now: number)
	local wasRagdolled = npc.Ragdolled
	onStatus(npc, "Frozen", now)
	if npc.Status.Frozen then
		if wasRagdolled then
			for motor, pose in npc.Snapshot do
				Joints.Write(motor, pose)
			end
		end
		Joints.Release(npc)
		Clips.Pause(npc, true)
	else
		Clips.Pause(npc, npc.Tier == 0)
	end
	applyMode(npc, now)
end

local function onGetUp(npc: Npc, now: number)
	if not npc.Ragdolled and npc.Rise > 0 then
		return
	end
	standUp(npc, now)
	Poses.GetUp(npc, now)
	Poses.Refresh(npc)
	Scan.Log(npc, "Got back up")
	if npc.Awake and npc.Tier == 2 then
		Voice.Say(npc, "Effort", now)
	end
end

local function onLook(npc: Npc, _now: number)
	local value = numberOf(npc.Model, "Look", 0)
	npc.Look.User = value
	npc.Look.Target = resolveLook(value)
end

local function onPose(npc: Npc, _now: number)
	local value = attribute(npc.Model, "Pose")
	npc.PoseName = if type(value) == "string" then value else ""
	Poses.Refresh(npc)
end

local function onAct(npc: Npc, now: number)
	local value = attribute(npc.Model, "Act")
	if type(value) ~= "string" or npc.Ragdolled or npc.Tier < 1 or npc.Status.Frozen then
		return
	end
	local name = string.match(value, "^[^#]+") or value
	if Gestures.Has(name) then
		Gestures.Start(npc, name, now)
	elseif Clips.Resolve(name) == name then
		Poses.Action(npc, name, 4, Enum.AnimationPriority.Action2, now)
	end
end

local function sudden(model: Model): boolean
	return model:GetAttribute("Heir") == localPlayer.UserId
end

local function onDespawnCleared(npc: Npc, now: number)
	if not attribute(npc.Model, "Despawn") and npc.Fade.To == 1 then
		Fade.Start(npc, if sudden(npc.Model) then 0 else npc.Fade.Value, 0, now)
		addTo(fading, npc)
	end
end

local function onDespawn(npc: Npc, now: number)
	if attribute(npc.Model, "Despawn") and npc.Fade.To ~= 1 then
		Fade.Start(npc, npc.Fade.Value, 1, now)
		addTo(fading, npc)
	else
		onDespawnCleared(npc, now)
	end
end

local function onGibbed(npc: Npc, now: number)
	if attribute(npc.Model, "Gibbed") then
		Scan.Flag(npc, "Gibbed", true)
		Clips.StopAll(npc, 0)
		npc.Ragdolled = true
		Status.Set(npc, "Burning", false, now)
		Status.Step(npc, now, 0, false)
	end
end

local function onScale(npc: Npc, _now: number)
	npc.Scale = numberOf(npc.Model, "Scale", npc.Model:GetScale())
	Weapon.Clear(npc)
	Weapon.Refresh(npc)
	for _, motor in npc.MotorList do
		local joint = Rig.Of(motor)
		if joint then
			npc.Links[motor].C0, npc.Links[motor].C1 = joint.C0, joint.C1
		end
	end
	Feet.Measure(npc)
end

local function onThrash(npc: Npc, now: number)
	Poses.Thrash(npc, attribute(npc.Model, "Thrash") == true, now)
end

local function endPulse(npc: Npc)
	local list = pulses[npc]
	if not list then
		return
	end
	pulses[npc] = nil
	Status.Return(list)
	if xrayNpc ~= npc then
		Fade.Xray(npc, false)
		Internals.Xray(npc, false)
	end
end

local function onXray(npc: Npc, _now: number)
	local stamp = attribute(npc.Model, "Xray")
	if
		type(stamp) ~= "number"
		or workspace:GetServerTimeNow() - stamp > NpcLook.XrayPulse
		or npc.Tier < 1
		or pulses[npc]
		or xrayNpc == npc
	then
		return
	end
	local list = Status.Xray(npc)
	pulses[npc] = list
	Fade.Xray(npc, true)
	Internals.Xray(npc, true)
	task.delay(NpcLook.XrayPulse, function()
		if pulses[npc] == list then
			endPulse(npc)
		end
	end)
end

local handlers: { [string]: (npc: Npc, now: number) -> () } = {
	Mode = applyMode,
	Line = onLine,
	Hit = onHit,
	Limbs = onLimbs,
	Blood = onBlood,
	Alive = onAlive,
	Awake = onAwake,
	Frozen = onFrozen,
	GetUp = onGetUp,
	Look = onLook,
	Pose = onPose,
	Anatomy = function(npc: Npc, now: number)
		Internals.Refresh(npc, now)
	end,
	Act = onAct,
	Despawn = onDespawn,
	Gibbed = onGibbed,
	Scale = onScale,
	Thrash = onThrash,
	Xray = onXray,
	Aim = function(npc: Npc, _now: number)
		Aim.Set(npc, numberOf(npc.Model, "Aim", 0) ~= 0)
	end,
	Shots = function(npc: Npc, _now: number)
		Aim.Shot(npc)
	end,
	Weapon = function(npc: Npc, _now: number)
		Weapon.Refresh(npc)
		Aim.Clear(npc)
		Aim.Set(npc, numberOf(npc.Model, "Aim", 0) ~= 0)
	end,
	Use = function(npc: Npc, _now: number)
		if npc.Tier == 2 then
			Aim.Use(npc)
		end
	end,
}
for _, name in { "Burning", "Shocked", "Zombie", "Poison", "Scald" } do
	handlers[name] = function(npc: Npc, now: number)
		onStatus(npc, name, now)
	end
end

local function collect(model: Model, npc: Npc)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			npc.Parts[item.Name] = item
			if item ~= npc.Root then
				table.insert(npc.PartList, item)
			end
		else
			local joint = Rig.Of(item)
			if joint then
				local motor = joint.Instance
				npc.Motors[item.Name] = motor
				table.insert(npc.MotorList, motor)
				npc.Links[motor] = { Part0 = joint.Part0, Part1 = joint.Part1, C0 = joint.C0, C1 = joint.C1 }
			end
		end
	end
end

local function animatorOf(humanoid: Humanoid): Animator
	local existing = humanoid:FindFirstChildOfClass("Animator")
	if existing then
		return existing
	end
	local made = Instance.new("Animator")
	made.Parent = humanoid
	return made
end

local function create(model: Model, id: number, humanoid: Humanoid, root: BasePart): Npc
	local name, female = Names.Get(id)
	local npc: Npc = {
		Model = model,
		Id = id,
		Name = name,
		Female = female,
		Humanoid = humanoid,
		Animator = animatorOf(humanoid),
		Root = root,
		Head = nil,
		Torso = root,
		Parts = {},
		PartList = {},
		Motors = {},
		MotorList = {},
		Links = {},
		Connection = nil,
		Scale = model:GetScale(),
		Variant = id % 2,
		Tier = -1,
		Distance = math.huge,
		OnScreen = false,
		Shadows = true,
		Tracks = {},
		PauseSpeeds = {},
		LoopTrack = nil,
		LoopPosition = 0,
		LoopBlendAt = 0,
		LoopPose = {},
		DriftUntil = 0,
		Facing = nil,
		TurnAngle = 0,
		TurnAt = 0,
		Gait = "",
		GaitTrack = nil,
		Style = "",
		Hunch = 0,
		IdleIndex = 1,
		IdleUntil = 0,
		PoseName = "",
		PoseTrack = nil,
		ActionName = "",
		ActionTrack = nil,
		ActionUntil = 0,
		Gesture = "",
		Face = Face.Blank(),
		GestureAt = 0,
		Paused = false,
		Ragdolled = false,
		Mode = "Idle",
		Limbs = "......",
		Weapon = nil,
		Legs = "Ok",
		TorsoHurt = false,
		Alive = true,
		Awake = true,
		GaitAt = 0,
		Lit = false,
		ReactAt = 0,
		ReactName = "",
		ReactFor = 0,
		Blood = 100,
		Speed = 0,
		Climb = 0,
		LastPosition = root.Position,
		Airborne = 0,
		NextGait = 0,
		Snapshot = {},
		SnapshotAt = 0,
		FaceUp = true,
		Rise = 0,
		Offsets = {},
		Written = {},
		Bases = {},
		Touched = {},
		Flinches = Flinch.Blank(),
		Twitch = 0,
		Look = LookAt.Blank(),
		Feet = Feet.Blank(),
		Voice = Voice.Blank(),
		Status = Status.Blank(),
		Fade = Fade.Blank(),
		Events = {},
		HitAt = 0,
	}
	collect(model, npc)
	npc.Head = npc.Parts.Head
	Face.Bind(npc)
	npc.Torso = npc.Parts.UpperTorso or root
	return npc
end

local function prime(npc: Npc, now: number)
	local model = npc.Model
	npc.Limbs = if type(attribute(model, "Limbs")) == "string" then attribute(model, "Limbs") else "......"
	npc.Blood = numberOf(model, "Blood", 100)
	npc.Alive = attribute(model, "Alive") ~= false
	npc.Awake = attribute(model, "Awake") ~= false
	updateLegs(npc)
	for _, name in { "Burning", "Frozen", "Shocked", "Zombie", "Poison", "Scald" } do
		Status.Set(npc, name, attribute(model, name), now)
	end
	if Status.Active(npc, now) then
		addTo(statusActive, npc)
	end
	Feet.Measure(npc)
	onLook(npc, now)
	Internals.Note(npc)
	local mode = attribute(model, "Mode")
	npc.Mode = if type(mode) == "string" then mode else "Idle"
	npc.Ragdolled = ragdollModes[npc.Mode] == true and not npc.Status.Frozen
	if npc.Ragdolled then
		Ragdoll.Collide(model, npc.PartList)
	end
	local pose = attribute(model, "Pose")
	npc.PoseName = if type(pose) == "string" then pose else ""
	Weapon.Refresh(npc)
	Aim.Set(npc, numberOf(model, "Aim", 0) ~= 0)
	for _, part in npc.PartList do
		if string.find(part.Name, "Hand", 1, true) or string.find(part.Name, "Foot", 1, true) then
			part.CastShadow = false
		end
	end
end

local function track(child: Instance)
	if not child:IsA("Model") or byModel[child] then
		return
	end
	local id = child:GetAttribute("Npc")
	local humanoid = child:FindFirstChildOfClass("Humanoid")
	local root = child:FindFirstChild("HumanoidRootPart")
	if type(id) ~= "number" or not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	for _, state in Ragdoll.QuietStates do
		humanoid:SetStateEnabled(state, false)
	end
	local now = os.clock()
	local npc = create(child, id, humanoid, root)
	byModel[child] = npc
	byId[id] = npc
	table.insert(tracked, npc)
	table.insert(order, npc)
	prime(npc, now)
	npc.Connection = child.AttributeChanged:Connect(function(name: string)
		local handler = handlers[name]
		if handler and alive then
			handler(npc, os.clock())
		end
	end)
	Fade.Start(npc, if sudden(child) then 0 else 1, 0, now)
	addTo(fading, npc)
end

local function untrack(child: Instance, removed: boolean)
	local npc = if child:IsA("Model") then byModel[child] else nil
	if not npc then
		return
	end
	if npc.Connection then
		npc.Connection:Disconnect()
	end
	if xrayNpc == npc then
		Status.Return(xrayList)
		xrayNpc = nil
	end
	endPulse(npc)
	Bubbles.Forget(npc)
	Internals.Forget(npc)
	Status.Clear(npc)
	Weapon.Clear(npc)
	Aim.Clear(npc)
	local folder = ghostFolder
	if removed and folder and npc.Distance < NpcLook.GhostDistance and npc.Fade.Value < 0.5 then
		Fade.Ghost(npc.Model, os.clock(), folder)
	end
	Fade.Clear(npc)
	Joints.Release(npc)
	Clips.StopAll(npc, 0)
	for _, cachedTrack in npc.Tracks do
		cachedTrack:Destroy()
	end
	byModel[npc.Model] = nil
	if byId[npc.Id] == npc then
		byId[npc.Id] = nil
	end
	removeFrom(tracked, npc)
	removeFrom(order, npc)
	removeFrom(fading, npc)
	removeFrom(statusActive, npc)
	if lastHit == npc.Model then
		lastHit = nil
	end
end

local function setTier(npc: Npc, tier: number)
	local old = npc.Tier
	if tier == old then
		return
	end
	npc.Tier = tier
	if tier < 2 then
		npc.Facing, npc.TurnAngle = nil, 0
		Joints.Release(npc)
	end
	Clips.Pause(npc, tier == 0 or npc.Status.Frozen)
	if tier > 0 and old <= 0 then
		npc.Speed, npc.Airborne = 0, 0
		npc.LoopTrack = nil
		npc.LastPosition = npc.Root.Position
		npc.GaitAt = os.clock()
		Poses.Refresh(npc)
	end
end

local function setShadows(npc: Npc, on: boolean)
	npc.Shadows = on
	for _, part in npc.PartList do
		if not string.find(part.Name, "Hand", 1, true) and not string.find(part.Name, "Foot", 1, true) then
			part.CastShadow = on
		end
	end
end

local function closer(a: Npc, b: Npc): boolean
	return a.Distance < b.Distance
end

local function upkeep(npc: Npc, now: number)
	local look = npc.Look
	if look.User ~= 0 and not (look.Target and look.Target.Parent) then
		look.Target = resolveLook(look.User)
	end
	if npc.Ragdolled and npc.Alive and npc.Tier >= 1 and now >= npc.SnapshotAt and not npc.Status.Frozen then
		npc.SnapshotAt = now + NpcLook.SnapshotInterval
		Joints.Snapshot(npc)
	end
	if npc.Tier == 2 and npc.Awake and npc.Alive and not npc.Ragdolled then
		Voice.Ambient(npc, now)
	end
end

local function refreshPassers(now: number)
	if now < nextPassers then
		return
	end
	nextPassers = now + 0.25
	table.clear(passers)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root then
			table.insert(passers, root)
		end
	end
	for _, npc in tracked do
		if npc.Tier == 2 and npc.Speed > 3 and not npc.Ragdolled then
			table.insert(passers, npc.Root)
		end
	end
end

local function noticeEvents(now: number)
	for index = 1, eventCount do
		local kind, point = eventKinds[index], eventPoints[index]
		for _, npc in tracked do
			local distance = (npc.Root.Position - point).Magnitude
			if npc.Tier >= 1 and npc.Awake and not npc.Ragdolled and distance <= NpcLook.LookDistance then
				local delay = reaction(distance)
				LookAt.Notice(npc, nil, point, now, delay)
				if kind == Wire.Blast and npc.Tier == 2 and distance < NpcLook.StartleDistance then
					local power = 10 + 30 * (1 - distance / NpcLook.StartleDistance)
					Flinch.Start(npc, "UpperTorso", power, npc.Root.Position - point, now + delay)
				end
			end
		end
	end
	eventCount = 0
end

local function updateTiers(now: number)
	for _, npc in tracked do
		local offset = npc.Root.Position - cameraPosition
		npc.Distance = offset.Magnitude
		npc.OnScreen = npc.Distance < 6 or offset.Unit:Dot(cameraLook) > 0.35
	end
	table.sort(order, closer)
	local full, animated, lights = 0, 0, 0
	for _, npc in order do
		local tier = 0
		if npc.Distance <= NpcLook.FullDistance and full < NpcLook.MaxFull then
			tier, full = 2, full + 1
		elseif npc.Distance <= NpcLook.ReducedDistance and animated < NpcLook.MaxAnimated then
			tier = 1
		end
		if tier > 0 then
			animated += 1
		end
		setTier(npc, tier)
		npc.Lit = tier == 2 and npc.Status.Burning and lights < NpcLook.FireLights
		if npc.Lit then
			lights += 1
		end
		local shadows = npc.Distance <= NpcLook.ShadowDistance
		if shadows ~= npc.Shadows then
			setShadows(npc, shadows)
		end
		upkeep(npc, now)
	end
	refreshPassers(now)
	noticeEvents(now)
end

local function updateGaits(now: number)
	for _, npc in tracked do
		if npc.Tier > 0 and not npc.Ragdolled and not npc.Status.Frozen and now >= npc.NextGait then
			local interval = if npc.Tier == 2 then NpcLook.FullGaitInterval else NpcLook.ReducedGaitInterval
			local teleported = Gait.Update(npc, now, now - npc.GaitAt)
			npc.GaitAt, npc.NextGait = now, now + interval
			Poses.Step(npc, now)
			if teleported and npc.Fade.To == 0 and not sudden(npc.Model) then
				Fade.Start(npc, 1, 0, now)
				addTo(fading, npc)
			end
		end
	end
end

local function anchorRoot(npc: Npc, now: number)
	local root = npc.Motors.Root
	if Clips.Drifting(npc) then
		npc.DriftUntil = now + NpcLook.IdleFade
	end
	if root and now < npc.DriftUntil then
		local current = root.Transform
		local base = if Joints.Kept(npc, root, current) then npc.Bases[root] else current
		Joints.Add(npc, root, CFrame.new(base.Rotation:PointToObjectSpace(Vector3.new(-base.X, 0, -base.Z))))
	end
end

local function procedural(npc: Npc, now: number, dt: number)
	if npc.Ragdolled or npc.Paused then
		return
	end
	anchorRoot(npc, now)
	LoopBlend.Step(npc, now, dt)
	Posture.Apply(npc)
	Gait.Turn(npc, now)
	Flinch.Apply(npc, now)
	Gestures.Apply(npc, now)
	if npc.Status.Shocked then
		Flinch.Twitch(npc)
	end
	LookAt.Scan(npc, passers, now)
	LookAt.Apply(npc, now, dt)
	Aim.Apply(npc, dt)
	Gait.Procedural(npc, now)
	Posture.Crawl(npc)
	local planted = npc.OnScreen
		and npc.Distance <= NpcLook.FootDistance
		and npc.Speed <= NpcLook.MoveAbove
		and npc.Airborne == 0
		and string.sub(npc.Gait, 1, 4) == "Idle"
		and npc.Rise == 0
		and npc.PoseTrack == nil
		and npc.ActionTrack == nil
	Feet.Sample(npc, now, planted)
	Feet.Apply(npc, dt)
	if npc.Rise > 0 then
		Poses.Blend(npc, now)
	end
	Joints.Commit(npc)
end

local function updateEffects(now: number, dt: number)
	for index = #fading, 1, -1 do
		local npc = fading[index]
		if not Fade.Step(npc, now) then
			removeFrom(fading, npc)
		end
	end
	for index = #statusActive, 1, -1 do
		local npc = statusActive[index]
		Status.Step(npc, now, dt, npc.Lit)
		if not Status.Active(npc, now) then
			removeFrom(statusActive, npc)
		end
	end
	Status.StepFlashes(now)
	Fade.StepGhosts(now)
	Bubbles.Step(now, cameraPosition)
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera or #tracked == 0 and eventCount == 0 then
		Fade.StepGhosts(os.clock())
		return
	end
	local now = os.clock()
	cameraPosition = camera.CFrame.Position
	cameraLook = camera.CFrame.LookVector
	Clips.Load(now)
	debug.profilebegin("Sandbox Npc Tiers")
	if now >= nextTier then
		nextTier = now + NpcLook.TierInterval
		updateTiers(now)
	end
	debug.profileend()
	debug.profilebegin("Sandbox Npc Gait")
	updateGaits(now)
	debug.profileend()
	debug.profilebegin("Sandbox Npc Procedural")
	Feet.Begin()
	for _, npc in tracked do
		if npc.Tier == 2 then
			procedural(npc, now, dt)
		elseif npc.Tier == 1 and not npc.Ragdolled and not npc.Paused then
			anchorRoot(npc, now)
			LoopBlend.Step(npc, now, dt)
			Posture.Apply(npc)
			Aim.Apply(npc, dt)
			Posture.Crawl(npc)
			Joints.Commit(npc)
		end
	end
	debug.profileend()
	debug.profilebegin("Sandbox Npc Faces")
	for _, npc in tracked do
		Face.Step(npc, now, dt)
		if npc.Ragdolled and npc.Torso.ReceiveAge == 0 and not npc.Torso.Anchored then
			Ragdoll.Calm(npc.PartList)
			Ragdoll.Sweep(npc.PartList, dt, sweepParams)
		end
	end
	debug.profileend()
	debug.profilebegin("Sandbox Npc Effects")
	updateEffects(now, dt)
	Internals.Step(now)
	debug.profileend()
end

local function remember(kind: number, position: Vector3, _direction: Vector3, amount: number)
	if not noticeKinds[kind] and not (kind == Wire.Thud and amount > 25) then
		return
	end
	local now = os.clock()
	for index = 1, eventCount do
		if now - eventTimes[index] < 0.3 and (eventPoints[index] - position).Magnitude < 8 then
			return
		end
	end
	if eventCount >= 16 then
		return
	end
	eventCount += 1
	eventKinds[eventCount], eventPoints[eventCount], eventTimes[eventCount] = kind, position, now
end

local function onFx(bytes: buffer)
	if alive and #tracked > 0 and eventCount < NpcLook.EventsPerFrame then
		Wire.Decode(bytes, remember)
	end
end

local function filterFeet()
	local list: { Instance } = {}
	for _, item in { npcFolder, ghostFolder, localPlayer.Character } :: { Instance? } do
		if item then
			table.insert(list, item)
		end
	end
	Feet.Filter(list)
	Bubbles.Filter(list)
	sweepParams.FilterDescendantsInstances = list
end

local function watch(folder: Instance)
	npcFolder = folder
	filterFeet()
	table.insert(connections, folder.ChildAdded:Connect(track))
	table.insert(
		connections,
		folder.ChildRemoved:Connect(function(child: Instance)
			untrack(child, true)
		end)
	)
	for _, child in folder:GetChildren() do
		track(child)
	end
end

function NpcController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function NpcController.Start(_self: any)
	alive = true
	Voice.Bind(controllers.AudioController)
	Poses.Reset()
	emojiLink = controllers.DataController:Observe({ "Settings", "Emoji" }, function(value: any)
		showEmoji = value ~= false
	end)
	local folder = Instance.new("Folder")
	folder.Name = "NpcGhosts"
	folder.Parent = workspace
	ghostFolder = folder
	table.insert(connections, RunService.PreSimulation:Connect(step))
	table.insert(connections, localPlayer.CharacterAdded:Connect(filterFeet))
	fxConnection = Packets.SandboxFx.OnClientEvent:Connect(onFx)
	task.spawn(function()
		local playerGui = localPlayer:WaitForChild("PlayerGui")
		if alive then
			Bubbles.Start(playerGui)
		end
		local sandbox = workspace:WaitForChild("Sandbox")
		local npcs = sandbox:WaitForChild("Npcs")
		if alive then
			watch(npcs)
		end
	end)
end

function NpcController.Destroy(_self: any)
	alive = false
	if emojiLink then
		emojiLink:Disconnect()
		emojiLink = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if fxConnection then
		fxConnection:Disconnect()
		fxConnection = nil
	end
	for _, npc in table.clone(tracked) do
		untrack(npc.Model, false)
	end
	Bubbles.Destroy()
	Internals.Clear()
	Status.Destroy()
	Fade.Destroy()
	Voice.Reset()
	if ghostFolder then
		ghostFolder:Destroy()
		ghostFolder = nil
	end
end

function NpcController.Find(_self: any, item: Instance?): Model?
	local current = item
	while current and current ~= workspace do
		if current:IsA("Model") and byModel[current] then
			return current
		end
		current = current.Parent
	end
	return nil
end

function NpcController.Scan(_self: any, model: Model?): Summary.Summary?
	local npc = model and byModel[model]
	return if npc then Scan.Read(npc) else nil
end

function NpcController.DisplayName(_self: any, model: Model?): string?
	local npc = model and byModel[model]
	return if npc then npc.Name else nil
end

function NpcController.Hear(_self: any, position: Vector3)
	if alive and #tracked > 0 and eventCount < NpcLook.EventsPerFrame then
		remember(Wire.Shot, position, Vector3.zero, 1)
	end
end

function NpcController.Near(_self: any, at: Vector3, radius: number, into: { Model }): { Model }
	table.clear(into)
	for _, npc in tracked do
		if (npc.Root.Position - at).Magnitude <= radius * math.max(1, npc.Scale) then
			table.insert(into, npc.Model)
		end
	end
	return into
end

function NpcController.LastHit(_self: any): Model?
	return lastHit
end

function NpcController.HitStamp(_self: any): number
	return hitStamp()
end

function NpcController.SetXray(_self: any, on: boolean, low: boolean)
	Internals.Enable(on, low)
end

function NpcController.Xray(_self: any, model: Model?)
	local npc = if model then byModel[model] else nil
	if npc == xrayNpc then
		return
	end
	local previous = xrayNpc
	if previous then
		Status.Return(xrayList)
		Fade.Xray(previous, false)
		Internals.Xray(previous, false)
	end
	xrayNpc = npc
	if npc then
		for _, highlight in Status.Xray(npc) do
			table.insert(xrayList, highlight)
		end
		Fade.Xray(npc, true)
		Internals.Xray(npc, true)
	end
end

return NpcController
