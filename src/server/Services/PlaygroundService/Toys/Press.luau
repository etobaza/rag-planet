--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Body = require(ReplicatedStorage.Sandbox.Body)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Press = {}

local windUp = 0.9
local damage = 26
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	for _, x in { -22.5, 22.5 } do
		for _, z in { -22.5, 22.5 } do
			Shape.Part(model, "Frame", Vector3.new(3, 36, 3), CFrame.new(x, 18, z), colors.Steel, metal)
		end
	end
	Shape.Part(model, "Crown", Vector3.new(46, 4, 46), CFrame.new(0, 33, 0), colors.Yellow, metal)
	Shape.Part(model, "Hydraulics", Vector3.new(9, 5, 9), CFrame.new(0, 36.5, 0), colors.Dark, metal)
	local bed = Shape.Part(
		model,
		"Bed",
		Vector3.new(46, 1.5, 46),
		CFrame.new(0, 0.75, 0),
		colors.Concrete,
		Enum.Material.DiamondPlate
	)
	Surfaces.Apply(bed, "Metal")
	local ram = Shape.Part(model, "Ram", Vector3.new(38, 3.8, 36), CFrame.new(0, 20.9, 0), colors.Dark, metal)
	Shape.Moving(ram, "Slide", -Vector3.yAxis, 17.25, Shape.Root(model).CFrame * CFrame.new(0, 19, 0))
	Shape.Part(model, "Rod", Vector3.new(4, 9.7, 4), CFrame.new(0, 27.5, 0), colors.Steel, metal, false)
	Shape.Marker(model, "Bed", CFrame.new(0, 1.5, 0))
	Shape.Marker(model, "RamTop", CFrame.new(0, 19, 0))
	Shape.Marker(model, "RamBottom", CFrame.new(0, 1.75, 0))
	Shape.Marker(model, "Control", CFrame.new(13.8, 1.5, -21.15))
end

local function rig(model: Model)
	local names = { "Ram" }
	if Shape.Find(model, "Stripes") then
		table.insert(names, "Stripes")
	end
	local ram = Motion.Group(model, names)
	local root = Shape.Root(model)
	local joint = Instance.new("Weld")
	joint.Name = "PressStroke"
	joint.C0 = root.CFrame:ToObjectSpace(ram.Pivot)
	joint.C1 = ram.Primary.CFrame:ToObjectSpace(ram.Pivot)
	joint.Part0 = root
	joint.Part1 = ram.Primary
	joint.Parent = ram.Primary
	local colliders: { BasePart } = {}
	for _, part in ram.Parts do
		if part.CanCollide then
			table.insert(colliders, part)
		end
		part.Anchored = false
	end
	return ram.Primary, joint, colliders
end

local function awayFrom(bed: CFrame, position: Vector3): Vector3
	local offset = position - bed.Position
	local out = Vector3.new(offset.X, 0, offset.Z)
	return if out.Magnitude > 0.1 then out.Unit else bed.LookVector
end

local function openExit(character: Model, colliders: { BasePart }, passes: Folder)
	for _, limb in character:GetChildren() do
		if limb:IsA("BasePart") then
			for _, solid in colliders do
				local clearance = Instance.new("NoCollisionConstraint")
				clearance.Part0, clearance.Part1 = solid, limb
				clearance.Parent = passes
			end
		end
	end
end

local function eject(context: Types.Context, body: Model, velocity: Vector3, player: Player, passes: Folder)
	context.Services.NpcService:Ragdoll(body, 1.6)
	task.spawn(function()
		RunService.Heartbeat:Wait()
		local torso = Crowd.Torso(body)
		if not passes.Parent or not body.Parent or not torso or body:GetAttribute("Mode") == "Held" then
			return
		end
		if torso:CanSetNetworkOwnership() then
			torso:SetNetworkOwner(nil)
		end
		Crowd.Launch(context, body, velocity, player, nil, true)
		task.delay(0.4, function()
			if
				torso.Parent == body
				and torso:CanSetNetworkOwnership()
				and torso:GetNetworkOwner() == nil
				and body:GetAttribute("Mode") ~= "Held"
			then
				torso:SetNetworkOwnershipAuto()
			end
		end)
	end)
end

local function impactBodies(
	context: Types.Context,
	slice: CFrame,
	size: Vector3,
	bed: CFrame,
	player: Player,
	hit: { [Instance]: boolean },
	allowExit: (Model) -> Folder
)
	local bodies, people = Crowd.Query(context, slice, size, true)
	for index, body in bodies do
		local torso = Crowd.Torso(body)
		if not torso or hit[body] then
			continue
		end
		local passes = allowExit(body)
		if index > 8 then
			continue
		end
		hit[body] = true
		local direction = awayFrom(bed, torso.Position)
		Crowd.Hurt(context, body, torso, Body.Crush, damage, Vector3.zero, player)
		eject(context, body, direction * 48 + Vector3.yAxis * 19, player, passes)
		Crowd.Caption(body, "Flattened!")
		Crowd.Say(context, body, "Hurt")
	end
	for _, victim in people do
		local root = Crowd.Root(victim)
		local character = victim.Character
		if not root or not character or hit[victim] then
			continue
		end
		hit[victim] = true
		allowExit(character)
		Crowd.Knock(context, victim, awayFrom(bed, root.Position) * 48 + Vector3.yAxis * 19, "Press")
	end
end

local function impactProps(
	context: Types.Context,
	model: Model,
	slice: CFrame,
	size: Vector3,
	params: OverlapParams,
	player: Player,
	hit: { [Instance]: boolean }
)
	local combat = context.Services.CombatService
	for _, part in workspace:GetPartBoundsInBox(slice, size, params) do
		if part.Anchored or hit[part] or part:IsDescendantOf(model) then
			continue
		end
		hit[part] = true
		combat.Hits.Prop(combat:Context(), part, part.Position, Vector3.yAxis * -200, 60, player)
	end
end

function Press.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "CrusherPress", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local pad = Shape.Attachment(model, "Bed") or root
	local bed = CFrame.new(Shape.At(model, "Bed").Position) * root.CFrame.Rotation
	local platen, joint, colliders = rig(model)
	local rest = joint.C0
	local raised = Shape.At(model, "RamTop").Position.Y - bed.Position.Y
	local depth = raised - (Shape.At(model, "RamBottom").Position.Y - bed.Position.Y)
	local width, length = platen.Size.X, platen.Size.Z
	local ram = GlideRig.new(joint, CFrame.identity, -Vector3.yAxis, false, rest)
	local rod = Shape.Find(model, "Rod")
	local piston = if rod
		then GlideRig.new(rod, CFrame.identity, Vector3.yAxis * -0.5, false, rod.CFrame)
		else nil
	if piston then
		GlideRig.Grow(piston, Vector3.yAxis)
	end
	local downTime, holdTime, upTime = 0.52, 0.64, 1.24
	local stroke = {
		Glide.Ease("QuadIn", downTime, 0, depth),
		Glide.Hold(holdTime, depth),
		Glide.Ease("SineInOut", upTime, depth, 0),
	}
	local sweepJob: Types.Job? = nil
	local activePasses: Folder? = nil
	local token = 0
	local busy = false
	local fetching = false
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local sendPrompt: ProximityPrompt
	local props = OverlapParams.new()
	props.FilterType = Enum.RaycastFilterType.Include
	props.FilterDescendantsInstances = { context.Root }
	props.MaxParts = 40

	local function collide(on: boolean)
		for _, part in colliders do
			part.CanCollide = on
		end
	end

	local function refresh()
		control.Enable(not busy)
		sendPrompt.Enabled = not busy and not fetching
	end

	local function closeExits()
		if activePasses then
			activePasses:Destroy()
			activePasses = nil
		end
	end

	local function strike(player: Player, run: number)
		local hit: { [Instance]: boolean } = {}
		local previous = 0
		local passes = Instance.new("Folder")
		passes.Name = "PressEgress"
		passes.Parent = model
		activePasses = passes
		local opened: { [Model]: boolean } = {}
		local function allowExit(character: Model): Folder
			if not opened[character] then
				opened[character] = true
				openExit(character, colliders, passes)
			end
			return passes
		end
		local function sweep(position: number)
			local distance = position - previous
			if distance <= 0 then
				return
			end
			local slice = bed * CFrame.new(0, raised - (previous + position) / 2, 0)
			local size = Vector3.new(width, distance + 0.06, length)
			impactBodies(context, slice, size, bed, player, hit, allowExit)
			impactProps(context, model, slice, size, props, player, hit)
			previous = position
		end
		collide(false)
		sweepJob = Jobs.Every(context, "Press", 0.1, function()
			sweep(math.clamp(GlideRig.Value(ram), 0, depth))
			return true
		end)
		GlideRig.Play(ram, stroke)
		if piston then
			GlideRig.Play(piston, stroke)
		end
		task.wait(downTime)
		if run ~= token then
			return
		end
		GlideRig.Apply(ram, depth)
		Jobs.Stop(sweepJob)
		sweepJob = nil
		sweep(depth)
		collide(true)
		Crowd.Shake(context, bed.Position, 0.84)
		for _, x in { -width * 0.43, width * 0.43 } do
			for _, z in { -length * 0.43, length * 0.43 } do
				Crowd.Fx(context, Wire.Dust, bed:PointToWorldSpace(Vector3.new(x, 0, z)), Vector3.yAxis, 6)
			end
		end
		Sfx.Play(context, root, "Hit", "Slam")
		Crowd.Seen(context, bed.Position, "Crush", 90)
	end

	local function slam(player: Player)
		if busy then
			return
		end
		busy, fetching = true, false
		token += 1
		local run = token
		refresh()
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Press")
		end
		Crowd.Caption(model, "Stand clear!")
		Sfx.Play(context, root, "World", "Alarm")
		Crowd.Seen(context, bed.Position, "Toy", 80)
		task.wait(windUp)
		if token ~= run then
			return
		end
		strike(player, run)
		task.wait(holdTime)
		if token ~= run then
			return
		end
		Sfx.Play(context, root, "World", "Hydraulic")
		collide(false)
		task.wait(upTime)
		if token == run then
			GlideRig.Apply(ram, 0)
			collide(true)
			closeExits()
			busy = false
			refresh()
		end
	end

	local function send(player: Player)
		if busy or fetching then
			return
		end
		fetching = true
		local run = token
		refresh()
		Crowd.Fetch(context, {
			At = bed * CFrame.new(0, 3, 0),
			Walk = bed.Position,
			Near = math.min(width, length) * 0.46,
			Owner = model,
			IsCurrent = function()
				return fetching and not busy and run == token
			end,
			Board = function(dummy: Model)
				fetching = false
				refresh()
				Crowd.Caption(dummy, "Napping on the press")
				Crowd.Launch(context, dummy, Vector3.new(0, 8, 0), player)
			end,
			Fail = function()
				fetching = false
				refresh()
			end,
		})
	end

	control = Controls.Add(context, "Button", Shape.At(model, "Control"), "Crush", "Crusher press", 0.3, slam)
	sendPrompt = Shape.Prompt(pad, "Send a dummy", "Crusher press", 0.3, 26, send)

	local function reset()
		token += 1
		Jobs.Stop(sweepJob)
		sweepJob = nil
		GlideRig.Snap(ram, 0)
		if piston then
			GlideRig.Snap(piston, 0)
		end
		closeExits()
		collide(true)
		busy, fetching = false, false
		refresh()
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Press
