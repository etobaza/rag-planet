--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Jobs = require(script.Parent.Jobs)
local Types = require(script.Parent.Types)

export type Fetch = {
	At: CFrame,
	Walk: Vector3?,
	Near: number?,
	Owner: Instance,
	IsCurrent: (() -> boolean)?,
	CanBoard: ((model: Model) -> boolean)?,
	Board: (model: Model) -> (),
	Fail: (() -> ())?,
}

local Crowd = {}
local errands: { [Model]: (boolean) -> () } = {}

local calm = { Idle = true, Wander = true, Watch = true }
local knocks: { [string]: { number } } = {
	Vehicle = { 18, 7, 0.3, 0.3 },
	Train = { 18, 7, 0.45, 0.4 },
	Blast = { 20, 3, 0.15, 0.8 },
	Tsunami = { 20, 3, 0, 0.9 },
	Catapult = { 16, 6, 0.25, 0.4 },
	Press = { 16, 6, 0.4, 0.3 },
	Factory = { 18, 6, 0.2, 0.3 },
	Fan = { 20, math.huge, 0, 0.9 },
	Blade = { 14, 5, 0.3, 0.4 },
	SpinArm = { 14, 4, 0.25, 0.5 },
	WreckingBall = { 14, 6, 0.4, 0.5 },
	Seesaw = { 20, math.huge, 0.2, 0.5 },
	Tipper = { 14, math.huge, 0.15, 0.8 },
	SpikeWall = { 18, 4, 0.25, 0.3 },
	Boulder = { 10, 4, 0.35, 0.5 },
	Tree = { 12, 5, 0.3, 0.4 },
	Crate = { 10, 5, 0.25, 0.4 },
	Water = { 20, 6, 0.1, 0.6 },
	Toy = { 16, 6, 0.25, 0.4 },
}

function Crowd.Npc(part: Instance): Model?
	local parent = part.Parent
	if parent and parent:IsA("Accessory") then
		parent = parent.Parent
	end
	if parent and parent:IsA("Model") and parent:GetAttribute("Npc") ~= nil then
		return parent
	end
	return nil
end

function Crowd.Victim(part: Instance): Player?
	local parent = part.Parent
	if parent and parent:IsA("Accessory") then
		parent = parent.Parent
	end
	return if parent and parent:IsA("Model") then Players:GetPlayerFromCharacter(parent) else nil
end

function Crowd.Torso(model: Model): BasePart?
	local torso = model:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		return torso
	end
	return model.PrimaryPart
end

function Crowd.Root(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function Crowd.Query(
	context: Types.Context,
	cframe: CFrame,
	size: Vector3,
	players: boolean?
): ({ Model }, { Player })
	local overlap = context.Overlap
	local include: { Instance } = { context.Npcs }
	if players then
		for _, player in Players:GetPlayers() do
			if player.Character then
				table.insert(include, player.Character)
			end
		end
	end
	overlap.FilterDescendantsInstances = include
	local models: { Model } = {}
	local people: { Player } = {}
	local seen: { [Instance]: boolean } = {}
	for _, part in workspace:GetPartBoundsInBox(cframe, size, overlap) do
		local model = Crowd.Npc(part)
		if model then
			if not seen[model] then
				seen[model] = true
				table.insert(models, model)
			end
		elseif players then
			local player = Crowd.Victim(part)
			if player and not seen[player] then
				seen[player] = true
				table.insert(people, player)
			end
		end
	end
	return models, people
end

function Crowd.Alive(context: Types.Context, model: Model): boolean
	local body = context.Services.NpcService:Body(model)
	return body ~= nil and body.Alive
end

function Crowd.Calm(context: Types.Context, model: Model): boolean
	return calm[model:GetAttribute("Mode") :: string] == true
		and model:GetAttribute("Alive") == true
		and context.Busy[model] == nil
end

function Crowd.Fx(context: Types.Context, kind: number, position: Vector3, direction: Vector3, amount: number)
	context.Services.FxService:Emit(kind, position, direction, amount)
end

function Crowd.Shake(context: Types.Context, position: Vector3, amount: number)
	if amount > 0 then
		context.Services.FxService:Emit(Wire.Shake, position, Vector3.yAxis, math.clamp(amount * 100, 1, 255))
	end
end

function Crowd.Caption(target: Instance, text: string)
	target:SetAttribute("Caption", text)
	target:SetAttribute("CaptionAt", workspace:GetServerTimeNow())
	if not CollectionService:HasTag(target, "SandboxCaption") then
		CollectionService:AddTag(target, "SandboxCaption")
	end
end

function Crowd.Say(context: Types.Context, model: Model, mood: string)
	local npcs = context.Services.NpcService
	if npcs.Say then
		npcs:Say(model, mood)
		return
	end
	local list = Lines.Say[mood]
	if list and model:GetAttribute("Awake") == true then
		model:SetAttribute("Line", Lines.Code(mood, context.Random:NextInteger(1, #list)))
	end
end

local stimuli: { [string]: string } = {
	Blast = "Blast",
	Crash = "Blast",
	Zombie = "Blast",
	Death = "Kill",
	Gore = "Kill",
	Crush = "Kill",
	Train = "Kill",
	Hazard = "Hurt",
}

function Crowd.Seen(
	context: Types.Context,
	position: Vector3,
	kind: string,
	radius: number?,
	subject: Instance?
)
	local npcs = context.Services.NpcService
	local reach = radius or 60
	local by = if subject and subject:IsA("Player") then subject else nil
	if npcs.Stimulus then
		npcs:Stimulus(stimuli[kind] or "Spectacle", position, reach, by)
	end
	if kind == "Hazard" and npcs.Incident then
		npcs:Incident(position, math.min(reach, 30), 20)
	end
end

local function flights(context: Types.Context)
	Jobs.Every(context, "Flights", 0.2, function(dt: number)
		local list = context.Flights
		local index = 1
		while index <= #list do
			local flight = list[index]
			local part = flight.Part
			local age = os.clock() - flight.Born
			local done = part.Parent == nil or age > 16
			if not done then
				local at = part.Position
				local planar = (at - flight.Start) * Vector3.new(1, 0, 1)
				flight.Top = math.max(flight.Top, at.Y - flight.Start.Y)
				flight.Far = math.max(flight.Far, planar.Magnitude)
				local still = part.AssemblyLinearVelocity.Magnitude < 4
				flight.Still = if still then flight.Still + dt else 0
				done = flight.Still >= 0.4 and age > 0.6
			end
			if done then
				list[index] = list[#list]
				list[#list] = nil
				if age >= 3 and part.Parent then
					local far = math.round(flight.Far)
					context.Best(flight.By, "Height", math.round(flight.Top), flight.Model)
					context.Best(flight.By, "Distance", far, flight.Model)
					if far >= 40 then
						Crowd.Caption(flight.Model, `Flew {far} studs`)
					end
				end
			else
				index += 1
			end
		end
		return #list > 0
	end)
end

function Crowd.Track(context: Types.Context, model: Model, by: Player?, source: string)
	local part = Crowd.Torso(model)
	if not part or #context.Flights >= 12 then
		return
	end
	for _, flight in context.Flights do
		if flight.Model == model then
			flight.By, flight.Source, flight.Born = by, source, os.clock()
			return
		end
	end
	table.insert(context.Flights, {
		Model = model,
		Part = part,
		By = by,
		Source = source,
		Start = part.Position,
		Top = 0,
		Far = 0,
		Born = os.clock(),
		Still = 0,
	})
	if #context.Flights == 1 then
		flights(context)
	end
end

function Crowd.Launch(
	context: Types.Context,
	model: Model,
	velocity: Vector3,
	by: Player?,
	source: string?,
	set: boolean?
)
	local torso = Crowd.Torso(model)
	if not torso then
		return
	end
	local npcs = context.Services.NpcService
	npcs:Ragdoll(model)
	local change = if set then velocity - torso.AssemblyLinearVelocity else velocity
	npcs:Throw(model, 0.4)
	npcs:Push(model, torso, change * Ragdoll.Mass(model), by)
	if source then
		Crowd.Track(context, model, by, source)
	end
end

function Crowd.Hurt(
	context: Types.Context,
	model: Model,
	part: BasePart?,
	kind: number,
	amount: number,
	velocity: Vector3,
	by: Player?
)
	local target = part or Crowd.Torso(model)
	if target then
		context.Services.NpcService:Hit(
			target,
			kind,
			amount,
			target.Position,
			velocity / Sandbox.ImpulseScale,
			by
		)
	end
end

function Crowd.Knock(context: Types.Context, player: Player, velocity: Vector3, source: string): boolean
	local root = Crowd.Root(player)
	if not root or player:GetAttribute("Walking") ~= true then
		return false
	end
	local row = knocks[source] or knocks.Toy
	local speed = velocity.Magnitude
	if speed < row[2] and speed < row[1] then
		return false
	end
	local down = speed >= row[1]
	Packets.SandboxKnock:FireClient(player, velocity, if down then 0 else 1e6, 0, row[3], row[4])
	Crowd.Shake(context, root.Position, if down then math.min(row[3] + speed / 300, 0.8) else row[3] * 0.5)
	return down
end

function Crowd.Bounce(player: Player, velocity: Vector3, shake: number)
	if player:GetAttribute("Walking") == true then
		Packets.SandboxKnock:FireClient(player, velocity, 1e6, 0, shake, 0)
	end
end

function Crowd.Strike(
	context: Types.Context,
	part: BasePart,
	velocity: Vector3,
	kind: number,
	amount: number,
	source: string,
	by: Player?
): Model?
	local model = Crowd.Npc(part)
	if model then
		Crowd.Hurt(context, model, part, kind, amount, Vector3.zero, by)
		Crowd.Launch(context, model, velocity, by, source)
		return model
	end
	local player = Crowd.Victim(part)
	if player then
		Crowd.Knock(context, player, velocity, source)
	end
	return nil
end

function Crowd.Cuff(model: Model, anchor: BasePart, holds: { [string]: Vector3 }, reach: number?): () -> ()
	local made: { Instance } = {}
	for name, target in holds do
		local limb = model:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then
			continue
		end
		local grip = Instance.new("Attachment")
		grip.Name = "PlaygroundCuff"
		grip.Parent = limb
		local cuff = Instance.new("Attachment")
		cuff.Name = "PlaygroundCuff"
		cuff.Position = anchor.CFrame:PointToObjectSpace(limb.Position)
		cuff.Parent = anchor
		local socket = Instance.new("BallSocketConstraint")
		socket.Name = "PlaygroundCuff"
		socket.Attachment0 = cuff
		socket.Attachment1 = grip
		socket.Parent = limb
		TweenService:Create(
			cuff,
			TweenInfo.new(reach or 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = target }
		):Play()
		table.insert(made, socket)
		table.insert(made, grip)
		table.insert(made, cuff)
	end
	return function()
		for _, item in made do
			item:Destroy()
		end
		table.clear(made)
	end
end

function Crowd.Free(context: Types.Context, model: Model)
	errands[model] = nil
	context.Busy[model] = nil
	if model.Parent then
		model:SetAttribute("Busy", nil)
	end
end

function Crowd.Hold(context: Types.Context, model: Model, reason: string)
	errands[model] = nil
	context.Busy[model] = reason
	model:SetAttribute("Busy", reason)
end

function Crowd.Lease(context: Types.Context, model: Model?, owner: Player?)
	if not model or model:GetAttribute("Mode") == "Held" or context.Busy[model] ~= "Strapped" then
		return
	end
	context.Services.NpcService:Lease(model, if owner and owner.Parent then owner else nil)
end

function Crowd.Strap(
	context: Types.Context,
	model: Model,
	part: BasePart,
	offset: CFrame,
	limp: boolean?,
	pose: string?
): () -> ()
	local torso = Crowd.Torso(model)
	if not torso then
		return function() end
	end
	local npcs = context.Services.NpcService
	local posed = pose ~= nil and npcs:Hold(model, pose)
	if not posed and limp ~= false then
		npcs:Ragdoll(model)
	end
	Crowd.Hold(context, model, "Strapped")
	local target = part.CFrame * offset
	model:PivotTo(target * torso.CFrame:ToObjectSpace(model:GetPivot()))
	local weld = Instance.new("WeldConstraint")
	weld.Name = "PlaygroundStrap"
	weld.Part0 = part
	weld.Part1 = torso
	weld.Parent = torso
	local released = false
	local watch: RBXScriptConnection? = nil
	local function release()
		if released then
			return
		end
		released = true
		weld:Destroy()
		if watch then
			watch:Disconnect()
		end
		Crowd.Free(context, model)
		if posed then
			npcs:Hold(model, nil)
		end
	end
	watch = model:GetAttributeChangedSignal("Mode"):Connect(function()
		if model:GetAttribute("Mode") == "Held" then
			release()
		end
	end)
	return release
end

local function inView(at: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local root = Crowd.Root(player)
		if root then
			local offset = at - root.Position
			local distance = offset.Magnitude
			if distance < 45 or (distance < 260 and root.CFrame.LookVector:Dot(offset.Unit) > 0.9) then
				return true
			end
		end
	end
	return false
end

local function recruit(context: Types.Context, at: Vector3): Model?
	local npcs = context.Services.NpcService
	local best, gap = nil, 95
	for _, model in npcs:Each() do
		local root = model.PrimaryPart
		if root and Crowd.Calm(context, model) then
			local distance = (root.Position - at).Magnitude
			if distance < gap then
				best, gap = model, distance
			end
		end
	end
	if best then
		return best
	end
	local spots = context.Spots.Spawn or {}
	local start = context.Random:NextInteger(1, math.max(#spots, 1))
	for step = 0, #spots - 1 do
		local spot = spots[(start + step - 1) % #spots + 1].Position
		local distance = (spot - at).Magnitude
		if distance >= 24 and distance <= 95 and not inView(spot) then
			return npcs:Spawn(spot, nil)
		end
	end
	return nil
end

function Crowd.Send(context: Types.Context, model: Model, target: Vector3, arrive: (ok: boolean) -> ())
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model.PrimaryPart
	if not humanoid or not root then
		arrive(false)
		return
	end
	Crowd.Hold(context, model, "Errand")
	local finished = false
	local function finish(ok: boolean)
		if finished then
			return
		end
		finished = true
		local ownsReservation = errands[model] == finish
		if ownsReservation then
			Crowd.Free(context, model)
		end
		arrive(ownsReservation and ok and model.Parent ~= nil and model:GetAttribute("Alive") == true)
	end
	errands[model] = finish
	local npcs = context.Services.NpcService
	if npcs.Errand then
		npcs:Errand(model, target, finish)
		return
	end
	local started, lastMove, last = os.clock(), os.clock(), root.Position
	humanoid.WalkSpeed = 14
	humanoid:MoveTo(target)
	Jobs.Every(context, "Errand", 0.4, function()
		if not model.Parent or errands[model] ~= finish then
			finish(false)
			return false
		end
		local at = root.Position
		if ((at - target) * Vector3.new(1, 0, 1)).Magnitude < 5 then
			finish(true)
			return false
		end
		if (at - last).Magnitude > 1 then
			lastMove, last = os.clock(), at
		end
		local now = os.clock()
		if now - lastMove > 6 or now - started > 30 or not calm[model:GetAttribute("Mode") :: string] then
			finish(false)
			return false
		end
		humanoid:MoveTo(target)
		return true
	end)
end

local function fetchIsCurrent(fetch: Fetch): boolean
	return fetch.Owner.Parent ~= nil and (not fetch.IsCurrent or fetch.IsCurrent())
end

local function errand(context: Types.Context, model: Model, fetch: Fetch)
	Crowd.Say(context, model, "Curious")
	Crowd.Send(context, model, fetch.Walk or fetch.At.Position, function(ok: boolean)
		if not fetchIsCurrent(fetch) then
			return
		end
		if ok and (not fetch.CanBoard or fetch.CanBoard(model)) then
			fetch.Board(model)
		else
			Crowd.Caption(fetch.Owner, "Bring a dummy!")
			if fetch.Fail then
				fetch.Fail()
			end
		end
	end)
end

function Crowd.Fetch(context: Types.Context, fetch: Fetch): boolean
	if not fetchIsCurrent(fetch) then
		return false
	end
	local near = fetch.Near or 14
	local models = Crowd.Query(context, fetch.At, Vector3.new(near * 2, near * 2, near * 2))
	for _, model in models do
		if context.Busy[model] == nil and (not fetch.CanBoard or fetch.CanBoard(model)) then
			fetch.Board(model)
			return true
		end
	end
	local model = recruit(context, fetch.At.Position)
	if not fetchIsCurrent(fetch) then
		return false
	end
	if not model then
		Crowd.Caption(fetch.Owner, "Bring a dummy!")
		if fetch.Fail then
			fetch.Fail()
		end
		return false
	end
	Crowd.Caption(fetch.Owner, "Calling a volunteer...")
	errand(context, model, fetch)
	return true
end

return Crowd
