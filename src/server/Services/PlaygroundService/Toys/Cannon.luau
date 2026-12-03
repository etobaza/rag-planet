--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Cannon = {}

local fuse = 1.4
local reload = 2.85
local recoil = 0.85
local scale = 1.35
local clearanceTime = 0.2
local elevation = math.rad(38)
local fallbackRange = 300
local colors = Shape.Colors

type Load = {
	Body: Model,
	Player: Player?,
	Valid: () -> boolean,
	Release: (fired: boolean) -> (),
}

local function standIn(model: Model)
	local root = Shape.Root(model).CFrame
	local direction = Vector3.new(0, math.sin(elevation), -math.cos(elevation))
	local breech = Vector3.new(0, 5.5, 4)
	local function along(distance: number): CFrame
		return CFrame.lookAlong(breech + direction * distance, direction)
	end
	local sideways = CFrame.Angles(0, math.pi / 2, 0)
	Shape.Part(
		model,
		"Carriage",
		Vector3.new(7, 3, 12),
		CFrame.new(0, 2.5, 1),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	for _, x in { -4.4, 4.4 } do
		Shape.Cylinder(model, "Wheels", 1, 5.4, CFrame.new(x, 2.7, 2), colors.Dark, Enum.Material.Metal)
	end
	local barrel =
		Shape.Cylinder(model, "Barrel", 14, 3.4, along(7) * sideways, colors.Dark, Enum.Material.Metal, false)
	local bands = Shape.Cylinder(
		model,
		"Bands",
		0.8,
		4,
		along(12.5) * sideways,
		colors.Yellow,
		Enum.Material.Metal,
		false
	)
	Shape.Moving(barrel, "Slide", -direction, recoil, root * along(0))
	Shape.Moving(bands, "Slide", -direction, recoil, root * along(0))
	Shape.Marker(model, "Muzzle", along(14.5))
	Shape.Marker(model, "Control", CFrame.new(6, 0, 4))
end

local function fuseLamp(model: Model): BasePart
	local authored = Shape.Find(model, "Lamp")
	if authored then
		return authored
	end
	local isKit = model:GetAttribute("Kit") == true
	local mount = if isKit then CFrame.new(-4.04, 4.45, 3.85) else CFrame.new(-4.77, 4.45, 3.85)
	Shape.Cylinder(model, "FuseSocket", 0.26, 0.85, mount, colors.Dark, Enum.Material.Metal, false)
	return Shape.Cylinder(
		model,
		"FuseLamp",
		0.16,
		0.57,
		mount * CFrame.new(-0.16, 0, 0),
		colors.Green,
		Enum.Material.Neon,
		false
	)
end

local function ignoreCannon(body: Model, model: Model): Folder
	local folder = Instance.new("Folder")
	folder.Name = "CannonClearance"
	for _, solid in model:GetChildren() do
		if solid:IsA("BasePart") and solid.CanCollide then
			for _, limb in body:GetChildren() do
				if limb:IsA("BasePart") then
					local pair = Instance.new("NoCollisionConstraint")
					pair.Part0, pair.Part1 = solid, limb
					pair.Parent = folder
				end
			end
		end
	end
	folder.Parent = body
	return folder
end

local function seatAt(muzzle: CFrame, body: Model): CFrame
	return muzzle * CFrame.new(0, 0, -1.55 * body:GetScale()) * CFrame.Angles(-math.pi / 2, 0, 0)
end

local function clearMouth(body: Model, muzzle: CFrame)
	local out = muzzle.LookVector
	local clearance = 0
	for _, limb in body:GetChildren() do
		if limb:IsA("BasePart") then
			local along = limb.CFrame:VectorToObjectSpace(out)
			local half = limb.Size / 2
			local extent = math.abs(along.X) * half.X
				+ math.abs(along.Y) * half.Y
				+ math.abs(along.Z) * half.Z
			clearance = math.max(clearance, extent - (limb.Position - muzzle.Position):Dot(out))
		end
	end
	body:PivotTo(body:GetPivot() + out * (clearance + 0.15))
end

local function launchPlayer(context: Types.Context, player: Player, body: Model, velocity: Vector3)
	context.Services.CombatService:Topple(player, math.huge)
	local torso = Crowd.Torso(body)
	if torso and torso:CanSetNetworkOwnership() then
		torso:SetNetworkOwner(nil)
		task.delay(clearanceTime, function()
			if
				player.Character == body
				and torso:IsDescendantOf(workspace)
				and torso:CanSetNetworkOwnership()
				and torso:GetNetworkOwner() == nil
			then
				torso:SetNetworkOwnershipAuto()
			end
		end)
	end
	for _, limb in body:GetChildren() do
		if limb:IsA("BasePart") and not limb.Anchored then
			limb.AssemblyLinearVelocity = velocity
		end
	end
end

local function target(context: Types.Context): Vector3?
	for _, area in context.Areas do
		if area.Kind == "Water" and string.sub(area.Name, 1, 8) == "DeepPool" then
			return area.CFrame.Position + Vector3.new(0, area.Size.Y / 2, 0)
		end
	end
	return nil
end

local function aim(context: Types.Context, muzzle: CFrame): Vector3
	local gravity = workspace.Gravity
	local look = muzzle.LookVector
	local angle = math.asin(math.clamp(look.Y, -1, 1))
	local heading = (look * Vector3.new(1, 0, 1)).Unit
	local speed = math.sqrt(gravity * fallbackRange / math.sin(2 * angle))
	local goal = target(context)
	if goal then
		local offset = goal - muzzle.Position
		local planar = offset * Vector3.new(1, 0, 1)
		local range = planar.Magnitude
		local denominator = 2 * math.cos(angle) ^ 2 * (range * math.tan(angle) - offset.Y)
		if range > 20 and denominator > 0 and planar.Unit:Dot(heading) > 0.8 then
			local exact = math.sqrt(gravity * range * range / denominator)
			if exact > 40 and exact < 280 then
				speed, heading = exact, planar.Unit
			end
		end
	end
	return heading * speed * math.cos(angle) + Vector3.yAxis * speed * math.sin(angle)
end

function Cannon.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "Cannon", place, context.Root, standIn)
	model.Name = zone.Name
	model:ScaleTo(scale)
	local lamp = fuseLamp(model)
	local igniter = Shape.Attachment(model, "Fuse")
	local boardMarker = Shape.Attachment(model, "Board")
		or Shape.Marker(model, "Board", CFrame.new(-6, 2.6, 4.8))
	local names = { "Barrel" }
	for _, name in { "Bands", "MuzzleRing" } do
		if Shape.Find(model, name) then
			table.insert(names, name)
		end
	end
	local barrel = Motion.Group(model, names)
	local root = Shape.Root(model)
	local muzzle = assert(Shape.Attachment(model, "Muzzle"))
	local muzzleRest = muzzle.WorldCFrame
	muzzle.Parent = barrel.Primary
	muzzle.WorldCFrame = muzzleRest
	local joint = Instance.new("Weld")
	joint.Name = "RecoilJoint"
	local home = root.CFrame:ToObjectSpace(barrel.Primary.CFrame)
	joint.C0 = home
	joint.Part0, joint.Part1 = root, barrel.Primary
	joint.Parent = barrel.Primary
	for _, part in barrel.Parts do
		part.Anchored = false
	end
	local slide = GlideRig.new(
		joint,
		CFrame.identity,
		root.CFrame:VectorToObjectSpace(-muzzleRest.LookVector),
		false,
		home
	)
	local kick = {
		Glide.Ease("QuadOut", 0.08, 0, recoil),
		Glide.Ease("SineInOut", 0.62, recoil, 0),
	}
	local token = 0
	local state: string = "Ready"
	local loaded: Load? = nil
	local operator: Player? = nil
	local fuseSound: Sound? = nil
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local climb: ProximityPrompt

	local function ready()
		state = "Ready"
		lamp.Color = colors.Green
		control.Enable(true)
		climb.Enabled = true
	end

	local function fire(run: number)
		local load = loaded
		if run ~= token or not load then
			return
		end
		loaded = nil
		if not load.Valid() then
			load.Release(false)
			ready()
			return
		end
		state = "Reload"
		lamp.Color = colors.Red
		local frame = muzzle.WorldCFrame
		load.Release(true)
		clearMouth(load.Body, frame)
		local velocity = aim(context, frame)
		if load.Player then
			launchPlayer(context, load.Player, load.Body, velocity)
		else
			Crowd.Launch(context, load.Body, velocity, operator, "Cannon", true)
			Crowd.Caption(load.Body, "Fired from a cannon!")
			Crowd.Say(context, load.Body, "Flying")
		end
		GlideRig.Play(slide, kick)
		Crowd.Fx(context, Wire.Cannon, frame.Position, frame.LookVector, 1)
		Crowd.Shake(context, frame.Position, 0.65)
		Sfx.Play(context, muzzle, "Blast", "Cannon")
		Crowd.Seen(context, frame.Position, "Blast", 90)
		task.delay(reload, function()
			if run == token then
				Sfx.Play(context, lamp, "UI", "Lever", 0.18, 0.9)
				ready()
			end
		end)
	end

	local function arm(load: Load)
		loaded = load
		state = "Loaded"
		control.Enable(false)
		climb.Enabled = false
		lamp.Color = colors.Yellow
		fuseSound = Sfx.Play(context, igniter or lamp, "World", "Fuse")
		Crowd.Caption(model, "Fuse lit!")
		Crowd.Fx(
			context,
			Wire.Spark,
			if igniter then igniter.WorldPosition else lamp.Position,
			Vector3.yAxis,
			3
		)
		local run = token
		task.delay(fuse, function()
			fire(run)
		end)
	end

	local function board(dummy: Model)
		if not Crowd.Torso(dummy) or dummy:GetAttribute("Mode") == "Held" then
			ready()
			return
		end
		local origin = dummy:GetPivot()
		local coverage = ignoreCannon(dummy, model)
		local seat = seatAt(muzzleRest, dummy)
		local release = Crowd.Strap(context, dummy, root, root.CFrame:ToObjectSpace(seat), false, "HandsUp")
		Crowd.Caption(dummy, "Loaded into the cannon")
		Crowd.Say(context, dummy, "Scared")
		arm({
			Body = dummy,
			Player = nil,
			Valid = function()
				return dummy.Parent ~= nil and context.Busy[dummy] == "Strapped"
			end,
			Release = function(fired)
				release()
				if fired then
					task.delay(clearanceTime, coverage.Destroy, coverage)
				else
					if dummy.Parent and dummy:GetAttribute("Mode") ~= "Held" then
						dummy:PivotTo(origin)
					end
					coverage:Destroy()
				end
			end,
		})
	end

	local function stunt(player: Player)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Cannon")
		end
	end

	local function request(player: Player)
		if state ~= "Ready" then
			return
		end
		operator = player
		stunt(player)
		state = "Fetching"
		control.Enable(false)
		climb.Enabled = false
		token += 1
		local run = token
		Crowd.Fetch(context, {
			At = boardMarker.WorldCFrame,
			Walk = (place * CFrame.new(-7, 0, 8)).Position,
			Near = 9,
			Owner = model,
			Board = function(dummy)
				if run == token and (state :: string) == "Fetching" then
					board(dummy)
				end
			end,
			Fail = function()
				if run == token and (state :: string) == "Fetching" then
					ready()
				end
			end,
		})
	end

	local function enter(player: Player)
		local character = player.Character
		local rootPart = Crowd.Root(player)
		if state ~= "Ready" or not character or not rootPart or rootPart.Anchored then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if
			not humanoid
			or humanoid.Health <= 0
			or humanoid.SeatPart
			or character:GetAttribute("Ragdoll") == true
			or player:GetAttribute("Walking") ~= true
			or (rootPart.Position - boardMarker.WorldPosition).Magnitude > climb.MaxActivationDistance
		then
			return
		end
		operator = player
		stunt(player)
		token += 1
		local origin = character:GetPivot()
		local coverage = ignoreCannon(character, model)
		local seat = seatAt(muzzleRest, character)
		rootPart.Anchored = true
		character:PivotTo(seat * rootPart.CFrame:ToObjectSpace(origin))
		arm({
			Body = character,
			Player = player,
			Valid = function()
				return player.Character == character
					and humanoid.Health > 0
					and rootPart.Anchored
					and player:GetAttribute("Walking") == true
					and (rootPart.Position - seat.Position).Magnitude < 0.25
			end,
			Release = function(fired)
				if fired then
					task.delay(clearanceTime, coverage.Destroy, coverage)
				else
					if character.Parent and (rootPart.Position - seat.Position).Magnitude < 6 then
						character:PivotTo(origin)
					end
					coverage:Destroy()
				end
				rootPart.Anchored = false
			end,
		})
	end

	local function reset()
		token += 1
		if loaded then
			loaded.Release(false)
			loaded = nil
		end
		if fuseSound then
			fuseSound:Stop()
		end
		GlideRig.Snap(slide, 0)
		ready()
	end

	control =
		Controls.Add(context, "Button", Shape.At(model, "Control"), "Fire a dummy", "Cannon", 0.3, request)
	climb = Shape.Prompt(boardMarker, "Climb in", "Cannon", 0.3, 10, enter)
	ready()

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Cannon
