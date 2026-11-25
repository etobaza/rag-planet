--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Press = {}

local travel = -28
local windUp = 0.9
local slamSpeed = 70
local liftSpeed = 14
local damage = 26
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	for _, x in { -22.5, 22.5 } do
		for _, z in { -22.5, 22.5 } do
			Shape.Part(model, "Frame", Vector3.new(3, 36, 3), CFrame.new(x, 18, z), colors.Steel, metal)
		end
		Shape.Part(model, "Frame", Vector3.new(3, 3, 48), CFrame.new(x, 34.5, 0), colors.Steel, metal)
	end
	for _, z in { -22.5, 22.5 } do
		Shape.Part(model, "Frame", Vector3.new(48, 3, 3), CFrame.new(0, 34.5, z), colors.Steel, metal)
	end
	local bed = Shape.Part(
		model,
		"Bed",
		Vector3.new(40, 1.5, 40),
		CFrame.new(0, 0.75, 0),
		colors.Concrete,
		Enum.Material.DiamondPlate
	)
	Surfaces.Apply(bed, "Metal")
	for _, z in { -20.5, 20.5 } do
		Shape.Part(
			model,
			"Stripes",
			Vector3.new(42, 0.1, 1),
			CFrame.new(0, 1.55, z),
			colors.Yellow,
			nil,
			false
		)
	end
	local ram = Shape.Part(model, "Ram", Vector3.new(40, 4, 40), CFrame.new(0, 32, 0), colors.Dark, metal)
	Shape.Moving(ram, "Slide", Vector3.yAxis, travel, ram.CFrame)
	Shape.Marker(model, "Bed", CFrame.new(0, 1.5, 0))
	Shape.Marker(model, "RamTop", CFrame.new(0, 30, 0))
	Shape.Marker(model, "RamBottom", CFrame.new(0, 2, 0))
	Shape.Marker(model, "Control", CFrame.new(28, 0, -16))
end

function Press.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "CrusherPress", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local ram = Motion.Group(model, { "Ram" })
	local range = ram.Primary:GetAttribute("Range") :: number? or travel
	local bed = Shape.At(model, "Bed")
	local slot = bed * CFrame.new(0, 3.5, 0)
	local root = Shape.Root(model)
	local token = 0
	local busy = false
	local fetching = false
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local props = OverlapParams.new()
	props.FilterType = Enum.RaycastFilterType.Include
	props.FilterDescendantsInstances = { context.Root }
	props.MaxParts = 40

	local function crush(run: number)
		if run ~= token then
			return
		end
		local models, people = Crowd.Query(context, slot, Vector3.new(40, 6, 40), true)
		for index, body in models do
			local torso = Crowd.Torso(body)
			if torso and index <= 8 then
				Crowd.Hurt(context, body, torso, Body.Crush, damage, Vector3.zero, operator)
				local head = body:FindFirstChild("Head")
				if head and head:IsA("BasePart") then
					Crowd.Hurt(context, body, head, Body.Blunt, damage * 0.6, Vector3.zero, operator)
				end
				Crowd.Fx(context, Wire.Goo, torso.Position, Vector3.yAxis, 8)
				Crowd.Caption(body, "Flattened!")
				Crowd.Say(context, body, "Hurt")
			end
		end
		for _, player in people do
			local rootPart = Crowd.Root(player)
			if rootPart then
				local out = (rootPart.Position - bed.Position) * Vector3.new(1, 0, 1)
				local away = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
				Crowd.Knock(context, player, away * 30 + Vector3.yAxis * 12, "Press")
			end
		end
		local combat = context.Services.CombatService
		local broken = 0
		for _, part in workspace:GetPartBoundsInBox(slot, Vector3.new(40, 6, 40), props) do
			if not part.Anchored and broken < 10 then
				broken += 1
				combat.Hits.Prop(combat:Context(), part, part.Position, Vector3.yAxis * -200, 60, operator)
			end
		end
		Crowd.Shake(context, bed.Position, 0.9)
		for _, corner in
			{
				Vector3.new(18, 0, 18),
				Vector3.new(-18, 0, 18),
				Vector3.new(18, 0, -18),
				Vector3.new(-18, 0, -18),
			}
		do
			Crowd.Fx(context, Wire.Dust, bed:PointToWorldSpace(corner), Vector3.yAxis, 6)
		end
		Sfx.Play(context, root, "Hit", "Slam")
		Crowd.Seen(context, bed.Position, "Crush", 90)
	end

	local function slam(player: Player)
		if busy then
			return
		end
		busy = true
		operator = player
		control.Enable(false)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Press")
		end
		token += 1
		local run = token
		local models = Crowd.Query(context, slot, Vector3.new(40, 8, 40))
		for index, body in models do
			local mode = body:GetAttribute("Mode")
			if index <= 8 and mode ~= "Down" and mode ~= "Dead" then
				Crowd.Launch(
					context,
					body,
					Vector3.new(context.Random:NextNumber(-4, 4), 14, context.Random:NextNumber(-4, 4)),
					operator
				)
				Crowd.Say(context, body, "Scared")
			end
		end
		Crowd.Caption(model, "Stand clear!")
		Sfx.Play(context, root, "World", "Alarm")
		Crowd.Seen(context, bed.Position, "Toy", 80)
		task.delay(windUp, function()
			if run ~= token then
				return
			end
			Motion.Slide(ram, range, slamSpeed)
			task.delay(math.abs(range) / slamSpeed, function()
				crush(run)
				task.delay(0.8, function()
					if run ~= token then
						return
					end
					Motion.Slide(ram, 0, liftSpeed)
					Sfx.Play(context, root, "World", "Hydraulic")
					task.delay(math.abs(range) / liftSpeed + 0.1, function()
						if run == token then
							Motion.Park(ram)
							busy = false
							control.Enable(true)
						end
					end)
				end)
			end)
		end)
	end

	local function send(player: Player)
		if busy or fetching then
			return
		end
		operator = player
		fetching = true
		Crowd.Fetch(context, {
			At = slot,
			Walk = slot.Position,
			Near = 18,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				Crowd.Caption(dummy, "Napping on the press")
				Crowd.Launch(context, dummy, Vector3.new(0, 8, 0), operator)
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	control = Controls.Add(context, "Button", Shape.At(model, "Control"), "Crush", "Crusher press", 0.3, slam)
	local bedMarker = Shape.Attachment(model, "Bed") or root
	Shape.Prompt(bedMarker, "Send a dummy", "Crusher press", 0.3, 26, send)

	local function reset()
		token += 1
		busy = false
		fetching = false
		Motion.Park(ram)
		control.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Press
