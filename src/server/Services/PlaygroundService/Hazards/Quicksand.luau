--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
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

local function pin(victim: Bed.Victim)
	local torso = victim.Torso
	if not torso.Anchored then
		torso.AssemblyLinearVelocity = Vector3.zero
		torso.Anchored = true
		table.insert(victim.Anchored, torso)
	end
	local held = victim.Data.Pinned :: { [BasePart]: boolean }
	for _, child in victim.Model:GetChildren() do
		if
			child:IsA("BasePart")
			and child ~= torso
			and not held[child]
			and not child.Anchored
			and not child:GetAttribute("Severed")
			and child.AssemblyRootPart ~= torso
		then
			held[child] = true
			child.AssemblyLinearVelocity = Vector3.zero
			local weld = Instance.new("WeldConstraint")
			weld.Name = "QuicksandHold"
			weld.Part0, weld.Part1 = torso, child
			weld.Parent = child
			table.insert(victim.Holds, weld)
		end
	end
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
	local sandSurface = Shape.Need(model, "Sand")
	local box, size = Bed.Over(model, sandSurface.Size.X, sandSurface.Size.Z, -9, surface + 2.6)
	local press, pressSize = Bed.Over(model, sandSurface.Size.X, sandSurface.Size.Z, 0, surface + 2.6)
	local offset = root.CFrame:PointToObjectSpace(sandSurface.Position)
	local center = root.CFrame:VectorToWorldSpace(Vector3.new(offset.X, 0, offset.Z))
	box += center
	local sensor = Shape.Sensor(model, "Sensor", pressSize, root.CFrame:ToObjectSpace(press + center))
	local edge: { Vector2 } = {}
	for _, at in Shape.Numbered(model, "SandEdge") do
		local point = root.CFrame:PointToObjectSpace(at.Position)
		table.insert(edge, Vector2.new(point.X, point.Z))
	end

	local function contact(part: BasePart): boolean
		if #edge < 3 then
			local at = box:PointToObjectSpace(part.Position)
			return math.abs(at.X) < size.X / 2 and math.abs(at.Z) < size.Z / 2
		end
		local at = root.CFrame:PointToObjectSpace(part.Position)
		local inside = false
		local prev = edge[#edge]
		for _, corner in edge do
			if (prev.Y > at.Z) ~= (corner.Y > at.Z) then
				local cross = prev.X + (corner.X - prev.X) * (at.Z - prev.Y) / (corner.Y - prev.Y)
				if at.X < cross then
					inside = not inside
				end
			end
			prev = corner
		end
		return inside
	end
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
		local localPoint = box:PointToObjectSpace(at)
		local room = math.min(size.X / 2 - math.abs(localPoint.X), size.Z / 2 - math.abs(localPoint.Z))
		if #edge >= 3 then
			local localSpot = root.CFrame:PointToObjectSpace(at)
			local point = Vector2.new(localSpot.X, localSpot.Z)
			local prev = edge[#edge]
			for _, corner in edge do
				local span = corner - prev
				local along = math.clamp((point - prev):Dot(span) / span:Dot(span), 0, 1)
				room = math.min(room, (point - prev - span * along).Magnitude)
				prev = corner
			end
		end
		if room < 0.45 then
			return nil
		end
		local ring = table.remove(free)
		if ring then
			local diameter = math.min(room * 2 - 0.22, 7)
			ring.Size = Vector3.new(0.12, diameter, diameter)
			ring.CFrame = CFrame.new(at.X, surfaceY + 0.02, at.Z) * CFrame.Angles(0, 0, math.pi / 2)
			ring.Transparency = 0.66
		end
		return ring
	end

	local function dropRing(victim: Bed.Victim)
		local ring = victim.Data.Ring :: BasePart?
		local pit = victim.Data.Crater :: GlideRig.Rig?
		if pit then
			GlideRig.Release(pit)
			victim.Data.Crater = nil
		end
		if ring then
			ring.Transparency = 1
			table.insert(free, ring)
			victim.Data.Ring = nil
		end
	end

	local function enter(bed: Bed.Bed, victim: Bed.Victim, now: number)
		local body = victim.Model
		victim.Data.Pinned = {}
		pin(victim)
		local base = body:GetPivot()
		local height = math.max(body:GetExtentsSize().Y, 1.6)
		victim.Data.Base = base
		victim.Data.Height = height
		victim.Data.Thrash = false
		victim.Data.Until = now + 0.4
		victim.Data.Rate = 0
		victim.Data.Sink = GlideRig.new(
			victim.Torso,
			base,
			base:VectorToObjectSpace(-Vector3.yAxis),
			false,
			base:ToObjectSpace(victim.Torso.CFrame)
		)
		local at = victim.Torso.Position
		local ring = takeRing(at)
		if ring then
			local diameter = ring.Size.Y
			victim.Data.Ring = ring
			victim.Data.Diameter = diameter
			ring.Size = Vector3.new(ring.Size.X, diameter * 0.48, diameter * 0.48)
			local pit = GlideRig.new(ring, ring.CFrame, Vector3.zero, false, CFrame.identity)
			GlideRig.Grow(pit, Vector3.new(0, 1, 1) * (diameter * 0.52 / height))
			victim.Data.Crater = pit
		end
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

	local function sink(victim: Bed.Victim, depth: number, rate: number)
		local height = victim.Data.Height :: number
		local bottom = height * 1.35
		local motion = victim.Data.Sink :: GlideRig.Rig
		GlideRig.Play(motion, {
			if rate > 0 and depth < bottom
				then Glide.Ease("Linear", (bottom - depth) / rate, depth, bottom)
				else Glide.Hold(0, depth),
		})
		GlideRig.Apply(motion, depth)
		local pit = victim.Data.Crater :: GlideRig.Rig?
		local ring = victim.Data.Ring :: BasePart?
		if not pit or not ring then
			return
		end
		local from = math.min(depth, height)
		GlideRig.Play(pit, {
			if rate > 0 and from < height
				then Glide.Ease("Linear", (height - from) / rate, from, height)
				else Glide.Hold(0, from),
		})
		ring.Transparency = 0.66 - from / height * 0.29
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
		pin(victim)
		if victim.Stage < 7 then
			depth = math.min(depth + Stages.SinkRate(depth, awake and victim.Data.Thrash) * dt, height * 1.35)
			victim.Value = depth
		end
		local stage = Stages.Sand(depth, height)
		if stage >= 7 and victim.Stage < 7 then
			swallow(bed, victim, now)
		elseif stage > 0 and stage < 7 then
			Bed.Stage(bed, victim, stage, Stages.Quicksand[stage], moods[stage])
		end
		local rate = if victim.Stage < 7 and not victim.Deep
			then Stages.SinkRate(depth, awake and victim.Data.Thrash)
			else 0
		if rate ~= victim.Data.Rate then
			victim.Data.Rate = rate
			sink(victim, depth, rate)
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
		PlayerInside = contact,
		VictimInside = contact,
		Slow = 0.5,
		Sink = 1.3,
		Keep = true,
		Enter = enter,
		Step = step,
		Leave = function(_bed: Bed.Bed, victim: Bed.Victim)
			dropRing(victim)
			local motion = victim.Data.Sink :: GlideRig.Rig?
			if motion then
				GlideRig.Release(motion)
				victim.Data.Sink = nil
			end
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
