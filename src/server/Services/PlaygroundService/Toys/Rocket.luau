--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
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
local stationScale = 1.4
local colors = Shape.Colors

type Rider = { Character: Model, Player: Player?, Release: () -> () }
type Hull = { Part: BasePart, Previous: CFrame }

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
	Shape.Marker(model, "Control", CFrame.new(-8.25, 0, -9.1))
	Shape.Marker(model, "Board", CFrame.new(0, 1.2, -6))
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
	Shape.Ball(
		model,
		"Window",
		1.8,
		CFrame.new(0, 11, -2.3),
		colors.Glass,
		Enum.Material.SmoothPlastic,
		false
	).Transparency =
		0.4
	Shape.Marker(model, "Seat", CFrame.new(0, 8.5, -3.6))
	Shape.Marker(model, "Strap", CFrame.new(3.6, 7.5, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	Shape.Marker(model, "Exhaust", CFrame.Angles(-math.pi / 2, 0, 0))
end

local function scaleRocket(model: Model, scale: number)
	local harness = Shape.Find(model, "Harness")
	local seat = Shape.Attachment(model, "Seat")
	local strap = Shape.Attachment(model, "Strap")
	if not harness or not seat or not strap then
		model:ScaleTo(scale)
		return
	end
	local seatPose, strapPose = seat.CFrame, strap.CFrame
	local harnessPose, harnessSize = harness.CFrame, harness.Size
	local mount = seatPose * CFrame.new(0, -1.05, 1.15)
	local offset = mount.Position * (scale - 1)
	model:ScaleTo(scale)
	harness.Size = harnessSize
	harness.CFrame = harnessPose + model:GetPivot():VectorToWorldSpace(offset)
	seat.CFrame = seatPose + offset
	strap.CFrame = strapPose + offset
end

local function secureBody(character: Model): () -> ()
	local colliding: { [BasePart]: boolean } = {}
	local massless: { [BasePart]: boolean } = {}
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			colliding[part], massless[part] = part.CanCollide, part.Massless
			part.CanCollide, part.Massless = false, true
		end
	end
	return function()
		for part, setting in colliding do
			if part.Parent then
				part.CanCollide, part.Massless = setting, massless[part]
			end
		end
	end
end

local function mountPlayer(
	player: Player,
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	core: BasePart,
	seat: CFrame,
	drop: () -> ()
): Rider
	local freeBody = secureBody(character)
	local rotate, evaluate = humanoid.AutoRotate, humanoid.EvaluateStateMachine
	character:SetAttribute("RocketRiding", true)
	humanoid.AutoRotate = false
	humanoid.Sit = true
	humanoid.EvaluateStateMachine = false
	character:PivotTo(seat * root.CFrame:ToObjectSpace(character:GetPivot()))
	local weld = Instance.new("WeldConstraint")
	weld.Name = "RocketHarness"
	weld.Part0, weld.Part1 = core, root
	weld.Parent = root
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local animate = character:FindFirstChild("Animate")
	local sit = animate and animate:FindFirstChild("sit")
	local clip = sit and sit:FindFirstChildOfClass("Animation")
	local track = if animator and clip then animator:LoadAnimation(clip) else nil
	if track then
		track.Priority = Enum.AnimationPriority.Action3
		track.Looped = true
		track:Play(0.12)
	end
	local death = humanoid.Died:Connect(drop)
	local removed = player.CharacterRemoving:Connect(function(removedCharacter)
		if removedCharacter == character then
			drop()
		end
	end)
	return {
		Character = character,
		Player = player,
		Release = function()
			death:Disconnect()
			removed:Disconnect()
			if track then
				track:Stop(0)
				track:Destroy()
			end
			weld:Destroy()
			freeBody()
			character:SetAttribute("RocketRiding", nil)
			humanoid.Sit = false
			humanoid.AutoRotate, humanoid.EvaluateStateMachine = rotate, evaluate
		end,
	}
end

local function launchPlayer(context: Types.Context, player: Player, character: Model, velocity: Vector3)
	context.Services.CombatService:Topple(player, math.huge)
	local torso = Crowd.Torso(character)
	if torso and torso:CanSetNetworkOwnership() then
		torso:SetNetworkOwner(nil)
		task.delay(0.2, function()
			if
				player.Character == character
				and torso:IsDescendantOf(workspace)
				and torso:CanSetNetworkOwnership()
				and torso:GetNetworkOwner() == nil
			then
				torso:SetNetworkOwnershipAuto()
			end
		end)
	end
	for _, limb in character:GetChildren() do
		if limb:IsA("BasePart") and not limb.Anchored then
			limb.AssemblyLinearVelocity = velocity
		end
	end
end

local function flightContact(hulls: { Hull }, ray: RaycastParams): RaycastResult?
	local closest: RaycastResult? = nil
	local earliest = 1.0
	for _, hull in hulls do
		local current = hull.Part.CFrame
		local travel = current.Position - hull.Previous.Position
		if travel.Magnitude > 0.04 then
			local hit = workspace:Blockcast(hull.Previous, hull.Part.Size * 0.94, travel, ray)
			if hit then
				local fraction = hit.Distance / travel.Magnitude
				if fraction < earliest then
					earliest, closest = fraction, hit
				end
			end
		end
		hull.Previous = current
	end
	return closest
end

local function igniteExhaust(attachment: Attachment): (ParticleEmitter, ParticleEmitter)
	local flame = Instance.new("ParticleEmitter")
	flame.Name = "RocketFlame"
	ParticleTexture.Apply(flame, Images.Effects.Flames, 24)
	flame.EmissionDirection = Enum.NormalId.Front
	flame.Lifetime = NumberRange.new(0.15, 0.32)
	flame.Rate = 54
	flame.Speed = NumberRange.new(24, 39)
	flame.SpreadAngle = Vector2.new(10, 10)
	flame.LightEmission = 0.72
	flame.Color = ColorSequence.new(Color3.fromRGB(255, 238, 159), Color3.fromRGB(247, 103, 32))
	flame.Size = NumberSequence.new(1.3, 4)
	flame.Transparency = NumberSequence.new(0.1, 1)
	flame.Parent = attachment

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "RocketPlume"
	ParticleTexture.Apply(smoke, Images.Effects.SmokeRoll)
	smoke.EmissionDirection = Enum.NormalId.Front
	smoke.Lifetime = NumberRange.new(0.55, 1.25)
	smoke.Rate = 30
	smoke.Speed = NumberRange.new(10, 20)
	smoke.SpreadAngle = Vector2.new(15, 15)
	smoke.Drag = 3.5
	smoke.Color = ColorSequence.new(Color3.fromRGB(185, 178, 165), Color3.fromRGB(105, 106, 111))
	smoke.Size = NumberSequence.new(2.3, 9)
	smoke.Transparency = NumberSequence.new(0.45, 1)
	smoke.Rotation = NumberRange.new(-180, 180)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.Parent = attachment
	return flame, smoke
end

function Rocket.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local pad = Shape.Spawn(context, "RocketPad", place, context.Root, padStandIn)
	pad.Name = zone.Name
	pad:ScaleTo(stationScale)
	local arm = Motion.Group(pad, { "Arm" })
	local padRoot = Shape.Root(pad)
	local armRest = padRoot.CFrame:ToObjectSpace(arm.Pivot)
	local armAxis = arm.Pivot:VectorToObjectSpace(arm.Axis)
	local armRange = arm.Primary:GetAttribute("Range") :: number? or 70
	local armJoint = Instance.new("Weld")
	armJoint.Name = "RocketArmJoint"
	armJoint.C0 = armRest
	armJoint.C1 = arm.Primary.CFrame:ToObjectSpace(arm.Pivot)
	armJoint.Part0, armJoint.Part1 = padRoot, arm.Primary
	armJoint.Parent = arm.Primary
	for _, part in arm.Parts do
		part.Anchored = false
	end
	local armTime = 0.82
	local armRig = GlideRig.new(armJoint, armRest, armAxis, true, CFrame.identity)
	local function swingArm(angle: number)
		GlideRig.Play(armRig, { Glide.Ease("SineInOut", armTime, GlideRig.Value(armRig), angle) })
	end
	local mount = Shape.At(pad, "Mount")
	local board = Shape.Attachment(pad, "Board") or Shape.Marker(pad, "Board", CFrame.new(0, 1.7, -7))
	local token = 0
	local phase: string = "Ready"
	local rocket: Model? = nil
	local body: BasePart? = nil
	local rider: Rider? = nil
	local operator: Player? = nil
	local job: Types.Job? = nil
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local ride: ProximityPrompt? = nil
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.RespectCanCollide = true

	local function release(fling: Vector3?, atPad: boolean?, floorY: number?): Rider?
		local current = rider
		rider = nil
		if not current then
			return nil
		end
		current.Release()
		local character = current.Character
		local player = current.Player
		if not character.Parent or character:GetAttribute("Mode") == "Held" then
			return current
		end
		if atPad then
			character:PivotTo(board.WorldCFrame * CFrame.new(0, 3, -2.5))
		elseif floorY then
			local frame = character:GetPivot()
			if frame.Position.Y < floorY + 3 then
				character:PivotTo(frame + Vector3.yAxis * (floorY + 3 - frame.Position.Y))
			end
		end
		if fling and player and player.Character == character then
			launchPlayer(context, player, character, fling)
		elseif fling and not player then
			Crowd.Launch(context, character, fling, operator, "Rocket", true)
		elseif player and player.Character == character then
			local root = Crowd.Root(player)
			if root and root:CanSetNetworkOwnership() then
				root:SetNetworkOwnershipAuto()
			end
		end
		return current
	end

	local ignite: () -> ()

	local function spawnRocket()
		local made = Shape.Spawn(context, "Rocket", mount, pad, rocketStandIn)
		local height = made:GetExtentsSize().Y
		local legacy = height < 24
		scaleRocket(made, stationScale * (if legacy then 26.5 / height else 1))
		local core = Shape.Need(made, "Body")
		core.RootPriority = 127
		for _, child in made:GetChildren() do
			if child:IsA("BasePart") and child ~= core then
				if not child:FindFirstChildOfClass("WeldConstraint") then
					local weld = Instance.new("WeldConstraint")
					weld.Part0, weld.Part1 = core, child
					weld.Parent = child
				end
				child.Massless = true
				child.Anchored = false
			end
		end
		rocket, body = made, core
		if ride then
			ride:Destroy()
		end
		ride = Shape.Prompt(board, "Ride", "Rocket", 0.3, 11, function(player: Player)
			local character = player.Character
			local root = Crowd.Root(player)
			if phase ~= "Ready" or rider or not character or not root or rocket ~= made then
				return
			end
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if
				not humanoid
				or humanoid.Health <= 0
				or humanoid.SeatPart
				or root.Anchored
				or character:GetAttribute("Ragdoll") == true
				or character:GetAttribute("RocketRiding") == true
				or player:GetAttribute("Walking") ~= true
				or (root.Position - board.WorldPosition).Magnitude > 12
			then
				return
			end
			operator = player
			local seat = Shape.At(made, "Seat") * CFrame.new(0, 0, if legacy then -0.65 else 0)
			local mounted = mountPlayer(player, character, root, humanoid, core, seat, function()
				if rider and rider.Character == character then
					release(nil)
				end
			end)
			rider = mounted
			control.Enable(false)
			if ride then
				ride.Enabled = false
			end
			if not used[player.UserId] then
				used[player.UserId] = true
				context.Stunt(player, "Rocket")
			end
			Crowd.Caption(made, "Strap in!")
			ignite()
		end)
	end

	local function debrisBurst(at: Vector3)
		Crowd.Fx(context, Wire.Wreckage, at + Vector3.new(0, 3, 0), Vector3.yAxis, debrisCount)
	end

	local function explode(at: Vector3, passenger: Rider?)
		Crowd.Fx(context, Wire.Blast, at, Vector3.yAxis, blastRadius)
		Crowd.Fx(context, Wire.Smoke, at, Vector3.yAxis, 40)
		Crowd.Fx(context, Wire.Fire, at, Vector3.yAxis, 14)
		Crowd.Shake(context, at, 1)
		Crowd.Seen(context, at, "Blast", 140)
		local models, people = Crowd.Query(context, CFrame.new(at), Vector3.one * blastRadius * 2, true)
		for index, model in models do
			local torso = Crowd.Torso(model)
			if torso and index <= 10 and (not passenger or model ~= passenger.Character) then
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
			if root and (not passenger or player ~= passenger.Player) then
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

	local function crash(at: Vector3, onGround: boolean)
		phase = "Crashed"
		local core = body
		local away = Vector3.zero
		local carry = Vector3.zero
		if rider and core then
			local torso = Crowd.Torso(rider.Character)
			away = if torso then (torso.Position - core.Position) * Vector3.new(1, 0, 1) else Vector3.zero
			carry = core.AssemblyLinearVelocity * Vector3.new(0.3, 0, 0.3)
		end
		local direction = if away.Magnitude > 0.1 then away.Unit else place.LookVector
		local passenger =
			release(direction * 44 + carry + Vector3.yAxis * 54, nil, if onGround then at.Y else nil)
		if rocket then
			rocket:Destroy()
			rocket, body = nil, nil
		end
		explode(at, passenger)
		Crowd.Caption(pad, "Rocket down! Rebuilding...")
		local run = token
		task.delay(rebuildSeconds - armTime, function()
			if run == token then
				swingArm(0)
			end
		end)
		task.delay(rebuildSeconds, function()
			if run == token then
				GlideRig.Apply(armRig, 0)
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
		local hulls: { Hull } = {}
		for _, part in made:GetChildren() do
			if part:IsA("BasePart") and part.CanCollide then
				table.insert(hulls, { Part = part, Previous = part.CFrame })
				part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			end
		end
		core.Anchored = false
		if core:CanSetNetworkOwnership() then
			core:SetNetworkOwner(nil)
		end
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
		align.MaxTorque = 1e8
		align.MaxAngularVelocity = 1.8
		align.Responsiveness = 18
		local heading = Shape.Root(made).CFrame.Rotation
		local coreRotation = heading:ToObjectSpace(core.CFrame.Rotation)
		align.CFrame = heading * coreRotation
		align.Parent = core
		local climbExclude: { Instance } = { pad, context.Npcs }
		local coastExclude: { Instance } = { made, context.Npcs }
		if rider and rider.Player then
			table.insert(climbExclude, rider.Character)
			table.insert(coastExclude, rider.Character)
		end
		ray.FilterDescendantsInstances = climbExclude
		local drift = place.RightVector * context.Random:NextNumber(-3, 3) + place.LookVector * 2.8
		local base = core.Position.Y
		local started = os.clock()
		local coasting = started
		local exhaust = Shape.Attachment(made, "Exhaust")
			or Shape.Marker(made, "Exhaust", CFrame.Angles(-math.pi / 2, 0, 0))
		local flame, smoke = igniteExhaust(exhaust)
		local engine = Sfx.Loop(context, core, "Blast", "RocketLoop", true, 0.9)
		phase = "Climb"
		Crowd.Caption(made, "Liftoff!")
		if rider and not rider.Player then
			Crowd.Say(context, rider.Character, "Flying")
		end
		job = Jobs.Every(context, "Rocket", 0.1, function()
			if run ~= token then
				return false
			end
			if not core.Parent then
				crash(Vector3.new(core.Position.X, context.Floor, core.Position.Z), true)
				job = nil
				return false
			end
			if rider and not rider.Player and context.Busy[rider.Character] ~= "Strapped" then
				release(nil)
			end
			local now = os.clock()
			local elapsed = now - started
			local at = core.Position
			local contact = flightContact(hulls, ray)
			if contact or at.Y < context.Floor or elapsed >= 28 then
				local impact = if contact then contact.Position else Vector3.new(at.X, context.Floor, at.Z)
				crash(impact, not contact or contact.Normal.Y > 0.65)
				job = nil
				return false
			end
			if phase == "Climb" then
				local throttle = math.min(1, thrust * elapsed / topSpeed)
				lift.VectorVelocity = Vector3.yAxis * (topSpeed * throttle) + drift * throttle
				align.CFrame = heading
					* CFrame.Angles(math.rad(-3) * throttle, 0, math.sin(elapsed * 1.8) * 0.07 * throttle)
					* coreRotation
				if engine then
					engine.PlaybackSpeed = 0.9 + throttle * 0.26
				end
				if at.Y - base >= cutOut then
					phase = "Coast"
					coasting = now
					ray.FilterDescendantsInstances = coastExclude
					lift.Enabled = false
					flame.Enabled = false
					smoke.Rate = 10
					Sfx.Loop(context, core, "Blast", "RocketLoop", false)
					Sfx.Play(context, core, "Blast", "Whistle", nil, 0.82)
					Crowd.Fx(context, Wire.Smoke, at, Vector3.yAxis, 12)
					Crowd.Caption(made, "Engine cut-out!")
				end
				return true
			end
			local turn = math.clamp((now - coasting) / 3.65, 0, 1)
			local ease = turn * turn * (3 - 2 * turn)
			align.CFrame = heading * CFrame.Angles(math.rad(168) * ease, 0, math.rad(7) * ease) * coreRotation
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
		swingArm(armRange)
		task.delay(armTime, function()
			if run == token then
				GlideRig.Apply(armRig, armRange)
			end
		end)
		Sfx.Play(context, padRoot, "World", "RocketIgnite")
		Crowd.Caption(rocket, "3... 2... 1...")
		Crowd.Seen(context, exhaust, "Toy", 100)
		Crowd.Fx(context, Wire.Smoke, exhaust, Vector3.yAxis, 16)
		Crowd.Shake(context, exhaust, 0.25)
		task.delay(igniteSeconds, function()
			if run == token and (phase :: string) == "Ignite" then
				Crowd.Fx(context, Wire.Smoke, exhaust, Vector3.yAxis, 12)
				Crowd.Shake(context, exhaust, 0.7)
				fly(run)
			end
		end)
	end

	local function strap(dummy: Model)
		local current = rocket
		local core = body
		if phase ~= "Fetching" or rider or not current or not core then
			return
		end
		phase = "Ready"
		if not Crowd.Torso(dummy) or dummy:GetAttribute("Mode") == "Held" or context.Busy[dummy] then
			control.Enable(true)
			if ride then
				ride.Enabled = true
			end
			return
		end
		local offset = core.CFrame:ToObjectSpace(Shape.At(current, "Strap"))
		local releaseStrap = Crowd.Strap(context, dummy, core, offset, true, "Sit")
		local freeBody = secureBody(dummy)
		rider = {
			Character = dummy,
			Player = nil,
			Release = function()
				releaseStrap()
				freeBody()
			end,
		}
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
		phase = "Fetching"
		control.Enable(false)
		if ride then
			ride.Enabled = false
		end
		local run = token
		Crowd.Fetch(context, {
			At = board.WorldCFrame * CFrame.new(0, 2, -2.5),
			Walk = (board.WorldCFrame * CFrame.new(0, 0, -2.5)).Position,
			Near = 10,
			Owner = pad,
			IsCurrent = function()
				return run == token
			end,
			Board = strap,
			Fail = function()
				if (phase :: string) == "Fetching" then
					phase = "Ready"
					control.Enable(true)
					if ride then
						ride.Enabled = true
					end
				end
			end,
		})
	end

	local function reset()
		token += 1
		Jobs.Stop(job)
		job = nil
		release(nil, true)
		if rocket then
			rocket:Destroy()
			rocket, body = nil, nil
		end
		GlideRig.Snap(armRig, 0)
		spawnRocket()
		phase = "Ready"
		control.Enable(true)
	end

	local deck = Shape.Need(pad, "Pad")
	local button = Shape.At(pad, "Control")
	local deckTop = deck.Position.Y + deck.Size.Y / 2
	control = Controls.Add(
		context,
		"Button",
		button + Vector3.yAxis * (deckTop - button.Position.Y),
		"Launch",
		"Rocket",
		0.3,
		launch
	)
	spawnRocket()

	return {
		Name = zone.Name,
		Model = pad,
		Reset = reset,
		Kept = function(by: Player?): { Model }?
			local player = rider and rider.Player
			return if player and player ~= by then {} else nil
		end,
		Stop = function()
			token += 1
			Jobs.Stop(job)
			release(nil, true)
			GlideRig.Play(armRig, { Glide.Hold(0, GlideRig.Value(armRig)) })
			if ride then
				ride:Destroy()
			end
		end,
	}
end

return Rocket
