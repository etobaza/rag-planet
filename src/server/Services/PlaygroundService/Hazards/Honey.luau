--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)
local Stages = require(script.Parent.Stages)

local Honey = {}

local width, length = 48, 48
local poolW, poolD = 43.7, 43.7
local grip = 1500
local pleadEvery = 6
local amber = Color3.fromRGB(214, 140, 22)

local function standIn(model: Model)
	Bed.Frame(model, "Frame", width, length, 1.2, 2.2, Shape.Colors.Wood, Enum.Material.WoodPlanks)
	local honey =
		Shape.Part(model, "Honey", Vector3.new(poolW, 0.3, poolD), CFrame.new(0, 0.6, 0), amber, nil, false)
	honey.Reflectance = 0.2
	for _, at in { Vector3.new(-17, 1.3, 17), Vector3.new(18, 1.1, -16) } do
		Shape.Part(
			model,
			"Comb",
			Vector3.new(5, 1.6, 4),
			CFrame.new(at) * CFrame.Angles(0, math.rad(30), 0),
			Color3.fromRGB(240, 186, 60),
			Enum.Material.SmoothPlastic
		)
	end
	Shape.Marker(model, "Surface", CFrame.new(0, 0.75, 0))
end

local function hold(victim: Bed.Victim, stick: number): AlignPosition
	local torso = victim.Torso
	local attachment = Instance.new("Attachment")
	attachment.Name = "HoneyHold"
	attachment.Parent = torso
	local align = Instance.new("AlignPosition")
	align.Name = "HoneyHold"
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	align.Responsiveness = 14
	align.Position = torso.Position
	local force = victim.Data.Mass * grip * stick
	align.MaxAxesForce = Vector3.new(force, 0, force)
	align.Parent = torso
	table.insert(victim.Holds, align)
	table.insert(victim.Holds, attachment)
	return align
end

function Honey.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "HoneyBed", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local liquid = Shape.Need(model, "Honey")
	local exits = Shape.Numbered(model, "Exit")
	local surface = Shape.At(model, "Surface").Position.Y - root.Position.Y
	local box, size = Bed.Over(model, liquid.Size.X, liquid.Size.Z, -0.5, surface + 2.6)
	local press, pressSize = Bed.Over(model, liquid.Size.X, liquid.Size.Z, 0, surface + 2.6)
	local sensor = Shape.Sensor(model, "Sensor", pressSize, root.CFrame:ToObjectSpace(press))
	Shape.Liquid(liquid, "Honey")
	Shape.Area(
		context,
		zone.Name,
		"Hazard",
		root.CFrame * CFrame.new(0, 3, 0),
		Vector3.new(width, 6, length),
		true
	)

	local function enter(bed: Bed.Bed, victim: Bed.Victim, _now: number)
		victim.Data.Mass = Ragdoll.Mass(victim.Model)
		victim.Data.Stick = Stages.Stick(0)
		victim.Data.Align = hold(victim, victim.Data.Stick)
		local at = victim.Torso.Position
		Crowd.Fx(context, Wire.Honey, at, Vector3.yAxis, 6)
		Sfx.Play(context, root, "Goo", "Squelch")
		Crowd.Seen(context, at, "Hazard", 30, victim.Model)
		Bed.Stage(bed, victim, 1, Stages.Honey[1] .. "!", "Stuck")
		Bed.Rescue(bed, victim)
	end

	local function step(bed: Bed.Bed, victim: Bed.Victim, dt: number, now: number)
		local elapsed = now - victim.Since
		local stick = Stages.Stick(elapsed)
		local align = victim.Data.Align :: AlignPosition
		if stick - victim.Data.Stick >= 0.05 or (stick == 1 and victim.Data.Stick < 1) then
			victim.Data.Stick = stick
			local force = victim.Data.Mass * grip * stick
			align.MaxAxesForce = Vector3.new(force, 0, force)
		end
		local tired = Stages.Tired(elapsed)
		Bed.Stage(bed, victim, tired, Stages.Honey[tired], if tired == 3 then "Help" else "Stuck")
		local thrash = tired == 2 and math.floor(elapsed * 1.2) % 2 == 0
		if victim.Model:GetAttribute("Thrash") ~= thrash then
			victim.Model:SetAttribute("Thrash", thrash)
		end
		victim.Timer += dt
		if victim.Timer >= pleadEvery and tired < 3 then
			victim.Timer = 0
			Crowd.Say(context, victim.Model, "Help")
			Crowd.Fx(context, Wire.Honey, victim.Torso.Position, Vector3.yAxis, 2)
		end
	end

	local bed = Bed.New(context, {
		Name = "Honey",
		Box = box,
		Size = size,
		Sensor = sensor,
		Sound = root,
		Loop = nil,
		People = true,
		PlayerInside = function(part)
			local at = box:PointToObjectSpace(part.Position)
			return math.abs(at.X) < size.X / 2 and math.abs(at.Z) < size.Z / 2
		end,
		Slow = 0.2,
		Sink = 0.35,
		Keep = false,
		Enter = enter,
		Step = step,
		Exit = function(_bed: Bed.Bed, victim: Bed.Victim): Vector3
			if #exits > 0 then
				local closest = exits[1].Position
				for index = 2, #exits do
					local at = exits[index].Position
					if
						(victim.Torso.Position - at).Magnitude < (victim.Torso.Position - closest).Magnitude
					then
						closest = at
					end
				end
				return closest + Vector3.yAxis * 0.7
			end
			return Bed.Edge(box, size, victim.Torso.Position, 4) + Vector3.new(0, 0.55, 0)
		end,
	})
	return {
		Name = zone.Name,
		Model = model,
		Reset = function()
			Bed.Reset(bed)
		end,
		Stop = function()
			Bed.Stop(bed)
		end,
	}
end

return Honey
