--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Rocket = {}

local igniteSeconds = 1.3
local thrust = 62
local topSpeed = 165
local cutOut = 560
local rebuildSeconds = 7
local blastRadius = 32
local blastDamage = 62
local blastFling = 70
local debrisCount = 14
local colors = Shape.Colors

type Rider = { Kind: "Npc" | "Player", Model: Model?, Player: Player?, Release: () -> () }

local function padStandIn(model: Model)
	local metal = Enum.Material.Metal
	Shape.Part(
		model,
		"Pad",
		Vector3.new(24, 1.2, 24),
		CFrame.new(0, 0.6, 0),
		colors.Concrete,
		Enum.Material.Concrete
	)
	Shape.Part(model, "Gantry", Vector3.new(3, 30, 3), CFrame.new(9, 15, 0), colors.Steel, metal)
	local arm =
		Shape.Part(model, "Arm", Vector3.new(6, 1, 1.5), CFrame.new(5.5, 16, 0), colors.Yellow, metal, false)
	Shape.Moving(arm, "Hinge", Vector3.yAxis, 70, Shape.Root(model).CFrame * CFrame.new(9, 16, 0))
	for _, x in { -3.6, 3.6 } do
		Shape.Part(
			model,
			"Clamps",
			Vector3.new(1, 2, 1.4),
			CFrame.new(x, 2.2, 0),
			colors.Yellow,
			metal,
			false
		)
	end
	Shape.Marker(model, "Mount", CFrame.new(0, 1.2, 0))
	Shape.Marker(model, "Control", CFrame.new(15, 0, -9))
end

local function rocketStandIn(model: Model)
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	Shape.Cylinder(model, "Body", 13, 5, CFrame.new(0, 7.5, 0) * upright, colors.White)
	Shape.Ball(model, "Nose", 5, CFrame.new(0, 14.2, 0), colors.Red, nil, false)
	Shape.Part(model, "Fins", Vector3.new(8, 3, 0.4), CFrame.new(0, 2.6, 0), colors.Red, nil, false)
	Shape.Part(model, "Fins", Vector3.new(0.4, 3, 8), CFrame.new(0, 2.6, 0), colors.Red, nil, false)
	Shape.Cylinder(
		model,
		"Nozzle",
		1.5,
		3,
		CFrame.new(0, 0.75, 0) * upright,
		colors.Dark,
		Enum.Material.Metal,
		false
	)
	Shape.Ball(model, "Window", 1.8, CFrame.new(0, 11, -2.3), colors.Glass, Enum.Material.Glass, false)
	Shape.Marker(model, "Seat", CFrame.new(0, 8.5, -3.6))
	Shape.Marker(model, "Strap", CFrame.new(3.6, 7.5, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	Shape.Marker(model, "Exhaust", CFrame.new(0, 0, 0) * CFrame.Angles(math.pi / 2, 0, 0))
end

local function shards(): { Part }
	local list = table.create(debrisCount)
	for index = 1, debrisCount do
		local part = Instance.new("Part")
		part.Name = "RocketDebris"
		part.Size = Vector3.new(1.6, 0.4, 1 + index % 3 * 0.4)
		part.Color = if index % 3 == 0 then colors.Red else colors.Steel
		part.Material = Enum.Material.Metal
		part.CastShadow = false
		part.CanQuery = false
		part.CanTouch = false
		part.CollisionGroup = "SandboxDebris"
		part.Anchored = true
		part.Parent = ServerStorage
		list[index] = part
	end
	return list
end

function Rocket.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local pad = Shape.Spawn(context, "RocketPad", place, context.Root, padStandIn)
	pad.Name = zone.Name
	local arm = Motion.Group(pad, { "Arm" })
	local mount = Shape.At(pad, "Mount")
	local token = 0
	local phase: string = "Ready"
	local rocket: Model? = nil
	local body: BasePart? = nil
	local rider: Rider? = nil
	local operator: Player? = nil
	local job: Types.Job? = nil
	local debris: { Part }? = nil
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local ride: ProximityPrompt? = nil
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude

	local function release(fling: Vector3?)
		local current = rider
		rider = nil
		if not current then
			return
		end
		current.Release()
		if fling then
			if current.Model then
				Crowd.Launch(context, current.Model, fling, operator, "Rocket")
			elseif current.Player then
				Crowd.Knock(context, current.Player, fling, "Blast")
			end
		end
	end

	local ignite: () -> ()

	local function spawnRocket()
		local made = Shape.Spawn(context, "Rocket", mount, pad, rocketStandIn)
		local core = Shape.Need(made, "Body")
		for _, child in made:GetChildren() do
			if child:IsA("BasePart") and child ~= core and child.Name ~= "Root" then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = core
				weld.Part1 = child
				weld.Parent = child
			end
		end
		rocket, body = made, core
		local prompt = Shape.Prompt(core, "Ride", "Rocket", 0.3, 10, function(player: Player)
			local character = player.Character
			local root = Crowd.Root(player)
			if phase ~= "Ready" or rider or not character or not root then
				return
			end
			operator = player
			character:PivotTo(Shape.At(made, "Seat") * CFrame.new(0, 0, -1))
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = core
			weld.Part1 = root
			weld.Parent = root
			rider = {
				Kind = "Player",
				Model = nil,
				Player = player,
				Release = function()
					weld:Destroy()
					pcall(root.SetNetworkOwner, root, player)
				end,
			}
			Crowd.Caption(made, "Strap in!")
			task.delay(1, function()
				if rider and rider.Player == player and phase == "Ready" then
					ignite()
				end
			end)
		end)
		ride = prompt
	end

	local function debrisBurst(at: Vector3)
		local list: { Part } = debris or shards()
		debris = list
		for _, part in list do
			part.Anchored = true
			part.Transparency = 0
			part.CanCollide = true
			part.CFrame = CFrame.new(at + Vector3.new(0, 3, 0))
				* CFrame.Angles(context.Random:NextNumber(0, 6), context.Random:NextNumber(0, 6), 0)
			part.Parent = context.Root
			part.Anchored = false
			local direction = context.Random:NextUnitVector() * Vector3.new(1, 0, 1)
			part.AssemblyLinearVelocity = direction * context.Random:NextNumber(40, 80)
				+ Vector3.new(0, 45, 0)
			part.AssemblyAngularVelocity = context.Random:NextUnitVector() * 12
		end
		task.delay(8, function()
			for _, part in list do
				part.Anchored = true
				part.Parent = ServerStorage
			end
		end)
	end

	local function explode(at: Vector3)
		Crowd.Fx(context, Wire.Blast, at, Vector3.yAxis, blastRadius)
		Crowd.Fx(context, Wire.Smoke, at, Vector3.yAxis, 40)
		Crowd.Fx(context, Wire.Fire, at, Vector3.yAxis, 14)
		Crowd.Shake(context, at, 1)
		Sfx.Play(context, Shape.Root(pad), "Blast", "Big")
		Crowd.Seen(context, at, "Blast", 140)
		local models, people = Crowd.Query(context, CFrame.new(at), Vector3.one * blastRadius * 2, true)
		for index, model in models do
			local torso = Crowd.Torso(model)
			if torso and index <= 10 then
				local offset = torso.Position - at
				local distance = offset.Magnitude
				if distance < blastRadius then
					local falloff = (1 - distance / blastRadius) ^ 2.2
					local direction = (offset + Vector3.new(0, blastRadius * 0.35, 0)).Unit
					Crowd.Hurt(
						context,
						model,
						torso,
						Body.Blast,
						blastDamage * falloff,
						Vector3.zero,
						operator
					)
					Crowd.Launch(context, model, direction * (blastFling * falloff + 12), operator, "Rocket")
				end
			end
		end
		for _, player in people do
			local root = Crowd.Root(player)
			if root then
				local offset = root.Position - at
				local falloff = math.clamp(1 - offset.Magnitude / blastRadius, 0, 1) ^ 2.2
				Crowd.Knock(
					context,
					player,
					(offset + Vector3.new(0, 12, 0)).Unit * blastFling * falloff,
					"Blast"
				)
			end
		end
		debrisBurst(at)
	end

	local function crash(at: Vector3)
		phase = "Crashed"
		release(
			Vector3.new(context.Random:NextNumber(-1, 1), 1.4, context.Random:NextNumber(-1, 1)).Unit * 70
		)
		if rocket then
			rocket:Destroy()
			rocket, body = nil, nil
		end
		explode(at)
		Crowd.Caption(pad, "Rocket down! Rebuilding...")
		local run = token
		task.delay(rebuildSeconds, function()
			if run == token then
				Motion.Park(arm)
				spawnRocket()
				phase = "Ready"
				control.Enable(true)
			end
		end)
	end

	local function fly(run: number)
		local core = body
		local made = rocket
		if not core or not made then
			return
		end
		for _, child in made:GetDescendants() do
			if child:IsA("BasePart") and child.Name ~= "Root" then
				child.Anchored = false
			end
		end
		pcall(core.SetNetworkOwner, core, nil)
		local attachment = Instance.new("Attachment")
		attachment.Parent = core
		local lift = Instance.new("LinearVelocity")
		lift.Attachment0 = attachment
		lift.MaxForce = math.huge
		lift.VectorVelocity = Vector3.zero
		lift.Parent = core
		local align = Instance.new("AlignOrientation")
		align.Mode = Enum.OrientationAlignmentMode.OneAttachment
		align.Attachment0 = attachment
		align.MaxTorque = math.huge
		align.Responsiveness = 40
		align.CFrame = core.CFrame.Rotation
		align.Parent = core
		ray.FilterDescendantsInstances = { made, pad }
		local drift = Vector3.new(context.Random:NextNumber(-3, 3), 0, context.Random:NextNumber(-3, 3))
		local base = core.Position.Y
		local started = os.clock()
		local ticks = 0
		phase = "Climb"
		Crowd.Caption(made, "Liftoff!")
		if rider and rider.Model then
			Crowd.Say(context, rider.Model, "Flying")
		end
		job = Jobs.Every(context, "Rocket", 0.1, function()
			if run ~= token or not core.Parent then
				return false
			end
			ticks += 1
			local elapsed = os.clock() - started
			local at = core.Position
			if phase == "Climb" then
				lift.VectorVelocity = Vector3.yAxis * math.min(topSpeed, thrust * elapsed) + drift
				if ticks % 2 == 0 then
					Crowd.Fx(context, Wire.Fire, at - Vector3.new(0, 2, 0), -Vector3.yAxis, 4)
				end
				if at.Y - base >= cutOut then
					phase = "Coast"
					lift.Enabled = false
					align.Enabled = false
					core.AssemblyAngularVelocity = Vector3.new(drift.Z, 0, -drift.X).Unit * 0.5
					Crowd.Fx(context, Wire.Smoke, at, Vector3.yAxis, 12)
					Crowd.Caption(made, "Engine cut-out!")
				end
				return true
			end
			local velocity = core.AssemblyLinearVelocity
			if velocity.Y < 0 then
				local reach = math.max(8, -velocity.Y * 0.15)
				local hit = workspace:Raycast(at, Vector3.new(0, -reach, 0), ray)
				if hit or at.Y < context.Floor + 2 or elapsed > 30 then
					crash(if hit then hit.Position else Vector3.new(at.X, context.Floor, at.Z))
					job = nil
					return false
				end
			end
			return true
		end)
	end

	ignite = function()
		if phase ~= "Ready" or not rocket then
			return
		end
		phase = "Ignite"
		control.Enable(false)
		if ride then
			ride.Enabled = false
		end
		local run = token
		local exhaust = Shape.At(rocket, "Exhaust").Position
		Motion.Swing(arm, Shape.Need(pad, "Arm"):GetAttribute("Range") :: number? or 70, 1.6)
		Sfx.Play(context, Shape.Root(pad), "World", "RocketIgnite")
		Crowd.Caption(rocket, "3... 2... 1...")
		Crowd.Seen(context, exhaust, "Toy", 100)
		Crowd.Fx(context, Wire.Smoke, exhaust, Vector3.yAxis, 16)
		Crowd.Shake(context, exhaust, 0.25)
		task.delay(igniteSeconds, function()
			if run == token and (phase :: string) == "Ignite" then
				Crowd.Fx(context, Wire.Fire, exhaust, -Vector3.yAxis, 10)
				Crowd.Shake(context, exhaust, 0.7)
				fly(run)
			end
		end)
	end

	local function strap(dummy: Model)
		local current = rocket
		local core = body
		if phase ~= "Ready" or rider or not current or not core then
			return
		end
		local offset: CFrame = core.CFrame:ToObjectSpace(Shape.At(current, "Strap"))
		local releaseStrap = Crowd.Strap(context, dummy, core, offset, true)
		rider = { Kind = "Npc", Model = dummy, Player = nil, Release = releaseStrap }
		Crowd.Caption(dummy, "Strapped to a rocket")
		Crowd.Say(context, dummy, "Scared")
		ignite()
	end

	local function launch(player: Player)
		if phase ~= "Ready" then
			return
		end
		operator = player
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Rocket")
		end
		if rider then
			ignite()
			return
		end
		local current = rocket
		if not current then
			return
		end
		Crowd.Fetch(context, {
			At = Shape.At(current, "Strap"),
			Walk = (mount * CFrame.new(6, 0, -8)).Position,
			Near = 10,
			Owner = pad,
			Board = strap,
		})
	end

	local function reset()
		token += 1
		Jobs.Stop(job)
		job = nil
		release(nil)
		if rocket then
			rocket:Destroy()
			rocket, body = nil, nil
		end
		Motion.Park(arm)
		spawnRocket()
		phase = "Ready"
		control.Enable(true)
	end

	control = Controls.Add(context, "Button", Shape.At(pad, "Control"), "Launch", "Rocket", 0.3, launch)
	spawnRocket()

	return {
		Name = zone.Name,
		Model = pad,
		Reset = reset,
		Stop = function()
			token += 1
			Jobs.Stop(job)
			release(nil)
		end,
	}
end

return Rocket
