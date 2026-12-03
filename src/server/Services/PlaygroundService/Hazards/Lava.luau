--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)
local Stages = require(script.Parent.Stages)

local Lava = {}

local width, length = 28, 112
local innerW, innerD = 24, 108
local heat = 3
local charRate = 8
local ashAfter = 4
local relight = 2
local glow = Color3.fromRGB(255, 150, 52)
local crust = Color3.fromRGB(64, 44, 36)
local captions = { "Scorched!", "On fire!", "Charring..." }

local function standIn(model: Model)
	Bed.Frame(model, "Rim", width, length, 1.2, 2, Color3.fromRGB(58, 52, 50), Enum.Material.Basalt)
	Shape.Neon(
		Shape.Part(model, "Lava", Vector3.new(innerW, 0.3, innerD), CFrame.new(0, 0.55, 0), glow, nil, false),
		glow
	)
	for index, z in { -32, 6, 34 } do
		Shape.Part(
			model,
			"Crust",
			Vector3.new(8 + index * 2, 0.5, 12 + index * 4),
			CFrame.new(index * 2 - 4, 0.82, z),
			crust,
			Enum.Material.CrackedLava,
			false
		)
	end
	Shape.Marker(model, "Surface", CFrame.new(0, 0.7, 0))
end

local function clearChar(context: Types.Context)
	for _, model in context.Services.NpcService:Each() do
		if model:GetAttribute("Char") ~= nil then
			model:SetAttribute("Char", nil)
		end
	end
end

function Lava.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "LavaBed", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local liquid = Shape.Need(model, "Lava")
	Shape.Liquid(liquid, "Lava")
	local root = Shape.Root(model)
	local surface = Shape.At(model, "Surface").Position.Y - root.Position.Y
	local box, size = Bed.Over(model, liquid.Size.X, liquid.Size.Z, -0.5, surface + heat)
	local sensor = Shape.Sensor(model, "Sensor", size, root.CFrame:ToObjectSpace(box))
	Shape.Area(
		context,
		zone.Name,
		"Hazard",
		root.CFrame * CFrame.new(0, 3, 0),
		Vector3.new(width, 6, length),
		true
	)

	local function ignite(victim: Bed.Victim)
		Crowd.Hurt(context, victim.Model, victim.Torso, Body.Fire, 30, Vector3.zero)
	end

	local function ash(bed: Bed.Bed, victim: Bed.Victim)
		local body = victim.Model
		local at = victim.Torso.Position
		Crowd.Fx(context, Wire.Ash, at, Vector3.yAxis, 16)
		Crowd.Fx(context, Wire.Smoke, at, Vector3.yAxis, 10)
		Sfx.Play(context, root, "Element", "Burn")
		Crowd.Caption(model, "Reduced to ash")
		Crowd.Seen(context, at, "Death", 60, body)
		Bed.Free(bed, victim, false)
		context.Services.NpcService:Remove(body)
	end

	local function enter(bed: Bed.Bed, victim: Bed.Victim, _now: number)
		victim.Value = victim.Model:GetAttribute("Char") :: number? or 0
		ignite(victim)
		local at = victim.Torso.Position
		Crowd.Fx(context, Wire.Lava, at, Vector3.yAxis, 8)
		Sfx.Play(context, root, "Element", "Sizzle")
		Crowd.Seen(context, at, "Hazard", 40, victim.Model)
		Bed.Stage(bed, victim, 1, captions[1], "Fire")
	end

	local function step(bed: Bed.Bed, victim: Bed.Victim, dt: number, now: number)
		victim.Value = math.min(100, victim.Value + charRate * dt)
		victim.Timer += dt
		if victim.Timer >= relight then
			victim.Timer = 0
			ignite(victim)
			Crowd.Fx(context, Wire.Fire, victim.Torso.Position, Vector3.yAxis, 3)
		end
		local char = victim.Value
		local rounded = math.floor(char / 5) * 5
		if victim.Model:GetAttribute("Char") ~= rounded then
			victim.Model:SetAttribute("Char", rounded)
		end
		local stage = Stages.Burn(char)
		Bed.Stage(bed, victim, stage, captions[stage], if stage == 2 then "Fire" else nil)
		local kept = Bed.Body(bed, victim)
		if char >= 60 and not (kept and kept.Immortal) then
			local since = victim.Data.Charred or now
			victim.Data.Charred = since
			if now - since >= ashAfter then
				ash(bed, victim)
			end
		end
	end

	local bed = Bed.New(context, {
		Name = "Lava",
		Box = box,
		Size = size,
		Sensor = sensor,
		Sound = root,
		Loop = { "Element", "Lava" },
		People = true,
		PlayerInside = function(part)
			local at = box:PointToObjectSpace(part.Position)
			return math.abs(at.X) <= size.X / 2 and math.abs(at.Z) <= size.Z / 2
		end,
		Slow = 0.5,
		Hurt = 8,
		Keep = false,
		Enter = enter,
		Step = step,
		Exit = function(_bed: Bed.Bed, victim: Bed.Victim): Vector3
			local edge = Bed.Edge(box, size, victim.Torso.Position, 5.6)
			return Vector3.new(edge.X, root.Position.Y + 0.55, edge.Z)
		end,
	})
	local function reset()
		Bed.Reset(bed)
		clearChar(context)
	end
	return {
		Name = zone.Name,
		Model = model,
		Reset = reset,
		Stop = function()
			Bed.Stop(bed)
		end,
	}
end

return Lava
