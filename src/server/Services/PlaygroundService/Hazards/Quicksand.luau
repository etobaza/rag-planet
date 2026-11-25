--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)
local Stages = require(script.Parent.Stages)

local Quicksand = {}

local width, length = 48, 48
local poolW, poolD = 43.7, 43.7
local ringCount = 6
local ringClose = 3
local sand = Color3.fromRGB(122, 102, 74)
local rimSand = Color3.fromRGB(150, 132, 100)
local crater = Color3.fromRGB(98, 80, 58)
local moods: { [number]: string } = { "Stuck", "Scared", "Help", "Help", "Drown", "Drown" }

local function standIn(model: Model)
	Bed.Frame(model, "Rim", width, length, 1, 2.2, rimSand, Enum.Material.Sandstone)
	Shape.Part(
		model,
		"Sand",
		Vector3.new(poolW, 0.45, poolD),
		CFrame.new(0, 0.625, 0),
		sand,
		Enum.Material.Sand,
		false
	)
	for _, at in { Vector3.new(-20, 1.8, -20), Vector3.new(19, 1.6, 18), Vector3.new(-18, 1.4, 19) } do
		Shape.Part(
			model,
			"Reeds",
			Vector3.new(1.6, 3.2, 1.6),
			CFrame.new(at),
			Shape.Colors.Green,
			Enum.Material.Grass,
			false
		)
	end
	Shape.Marker(model, "Surface", CFrame.new(0, 0.7, 0))
end

local function rings(model: Model, surface: number): { BasePart }
	local list: { BasePart } = {}
	for index = 1, ringCount do
		local ring = Shape.Cylinder(
			model,
			"Crater" .. index,
			0.12,
			7,
			CFrame.new(0, surface + 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2),
			crater,
			Enum.Material.Sand,
			false
		)
		ring.Transparency = 1
		table.insert(list, ring)
	end
	return list
end

function Quicksand.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "QuicksandBed", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local surface = Shape.At(model, "Surface").Position.Y - root.Position.Y
	local box, size = Bed.Over(model, poolW, poolD, -9, 3)
	local sensor = Shape.Sensor(model, "Sensor", Vector3.new(poolW, 2.5, poolD), CFrame.new(0, 1.25, 0))
	Shape.Area(
		context,
		zone.Name,
		"Hazard",
		root.CFrame * CFrame.new(0, 3, 0),
		Vector3.new(width, 6, length),
		true
	)
	local free = rings(model, surface)
	local surfaceY = root.Position.Y + surface

	local function takeRing(at: Vector3): BasePart?
		local ring = table.remove(free)
		if ring then
			ring.CFrame = CFrame.new(at.X, surfaceY + 0.02, at.Z) * CFrame.Angles(0, 0, math.pi / 2)
			ring.Transparency = 0
		end
		return ring
	end

	local function dropRing(victim: Bed.Victim)
		local ring = victim.Data.Ring :: BasePart?
		if ring then
			ring.Transparency = 1
			table.insert(free, ring)
			victim.Data.Ring = nil
		end
	end

	local function enter(bed: Bed.Bed, victim: Bed.Victim, now: number)
		local body = victim.Model
		Bed.Anchor(victim)
		victim.Data.Base = body:GetPivot()
		victim.Data.Height = math.max(body:GetExtentsSize().Y, 1.6)
		victim.Data.Thrash = false
		victim.Data.Until = now + 0.4
		local at = victim.Torso.Position
		victim.Data.Ring = takeRing(at)
		Crowd.Fx(context, Wire.Dig, Vector3.new(at.X, surfaceY, at.Z), Vector3.yAxis, 4)
		Sfx.Play(context, root, "Goo", "Squelch")
		Crowd.Seen(context, at, "Hazard", 40, body)
		Crowd.Caption(body, "Quicksand!")
		Crowd.Say(context, body, "Scared")
		Bed.Rescue(bed, victim)
	end

	local function swallow(bed: Bed.Bed, victim: Bed.Victim, now: number)
		victim.Deep = true
		victim.Data.Closed = now
		local at = victim.Torso.Position
		Crowd.Fx(context, Wire.Dig, Vector3.new(at.X, surfaceY, at.Z), Vector3.yAxis, 10)
		Sfx.Play(context, root, "Goo", "Gush")
		Crowd.Caption(model, "Swallowed!")
		Crowd.Seen(context, at, "Death", 50, victim.Model)
		if victim.Prompt then
			victim.Prompt.ActionText = "Dig out"
		end
		Bed.Stage(bed, victim, 7, nil, nil)
	end

	local function step(bed: Bed.Bed, victim: Bed.Victim, dt: number, now: number)
		local body = victim.Model
		local awake = body:GetAttribute("Awake") == true and body:GetAttribute("Alive") == true
		if awake and now >= victim.Data.Until then
			local thrash = not victim.Data.Thrash
			victim.Data.Thrash = thrash
			victim.Data.Until = now
				+ (
					if thrash
						then context.Random:NextNumber(0.9, 1.7)
						else context.Random:NextNumber(0.8, 1.5)
				)
			body:SetAttribute("Thrash", thrash)
			if thrash then
				Crowd.Fx(context, Wire.Dig, victim.Torso.Position, Vector3.yAxis, 2)
			end
		end
		local height = victim.Data.Height :: number
		local depth = victim.Value
		Bed.Anchor(victim)
		if victim.Stage < 7 then
			depth = math.min(depth + Stages.SinkRate(depth, awake and victim.Data.Thrash) * dt, height * 1.35)
			victim.Value = depth
			body:PivotTo((victim.Data.Base :: CFrame) - Vector3.new(0, depth, 0))
		end
		local stage = Stages.Sand(depth, height)
		if stage >= 7 and victim.Stage < 7 then
			swallow(bed, victim, now)
		elseif stage > 0 and stage < 7 then
			Bed.Stage(bed, victim, stage, Stages.Quicksand[stage], moods[stage])
		end
		if stage >= 5 then
			local state = Bed.Body(bed, victim)
			if state then
				state.Submerged = 0.6
			end
		end
		local closed = victim.Data.Closed :: number?
		if closed and now - closed >= ringClose then
			dropRing(victim)
		end
	end

	local bed = Bed.New(context, {
		Name = "Quicksand",
		Box = box,
		Size = size,
		Sensor = sensor,
		Sound = root,
		Loop = nil,
		People = true,
		Slow = 0.5,
		Sink = 1.3,
		Keep = true,
		Enter = enter,
		Step = step,
		Leave = function(_bed: Bed.Bed, victim: Bed.Victim)
			dropRing(victim)
		end,
		Exit = function(_bed: Bed.Bed, victim: Bed.Victim): Vector3
			return Bed.Edge(box, size, victim.Torso.Position, 4) + Vector3.new(0, 9, 0)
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

return Quicksand
