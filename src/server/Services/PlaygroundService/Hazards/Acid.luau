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

local Acid = {}

type Tier = { Parts: { string }, Start: number, Caption: string }

local width, length = 48, 32
local poolW, poolD = 43.7, 27.7
local eatRate = 9
local poison = 5
local burnEvery = 1
local pale = Color3.fromRGB(226, 240, 176)
local tiers: { Tier } = {
	{
		Parts = { "LeftHand", "RightHand", "LeftFoot", "RightFoot" },
		Start = 0,
		Caption = "Hands and feet gone!",
	},
	{
		Parts = { "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg" },
		Start = 4,
		Caption = "Down to the elbows!",
	},
	{
		Parts = { "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg" },
		Start = 9,
		Caption = "Arms and legs dissolved",
	},
	{ Parts = { "Head" }, Start = 14, Caption = "Head dissolved" },
	{ Parts = { "UpperTorso", "LowerTorso" }, Start = 18, Caption = "Dissolved" },
}

local function standIn(model: Model)
	local metal = Enum.Material.DiamondPlate
	Bed.Frame(model, "Vat", width - 1, length, 1.2, 1.6, Shape.Colors.Steel, metal)
	Shape.Neon(
		Shape.Part(model, "Acid", Vector3.new(poolW, 0.3, poolD), CFrame.new(0, 0.55, 0), pale, nil, false),
		pale
	)
	Shape.Part(
		model,
		"Foam",
		Vector3.new(14, 0.2, 9),
		CFrame.new(6, 0.75, 4),
		Color3.fromRGB(238, 248, 218),
		Enum.Material.SmoothPlastic,
		false
	)
	for _, x in { -22.6, 22.6 } do
		for _, z in { -14.6, 14.6 } do
			Shape.Part(model, "Posts", Vector3.new(0.6, 3.2, 0.6), CFrame.new(x, 1.6, z), Shape.Colors.Yellow)
		end
		Shape.Part(model, "Rails", Vector3.new(0.3, 0.3, 29.2), CFrame.new(x, 3, 0), Shape.Colors.Yellow)
	end
	Shape.Part(model, "Rails", Vector3.new(45.2, 0.3, 0.3), CFrame.new(0, 3, 14.6), Shape.Colors.Yellow)
	for _, x in { -18, -13 } do
		Shape.Cylinder(
			model,
			"Drums",
			4,
			3,
			CFrame.new(x, 2, 19) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(120, 150, 60),
			Enum.Material.Metal
		)
	end
	Shape.Marker(model, "Surface", CFrame.new(0, 0.7, 0))
end

local function dissolve(context: Types.Context, model: Model, name: string): boolean
	local part = model:FindFirstChild(name)
	if not part or not part:IsA("BasePart") or part:GetAttribute("Dissolved") then
		return false
	end
	if name ~= "UpperTorso" and name ~= "LowerTorso" then
		context.Services.NpcService:Cut(part, Vector3.zero)
	end
	Crowd.Fx(context, Wire.Acid, part.Position, Vector3.yAxis, 5)
	part:SetAttribute("Dissolved", true)
	part.Anchored = true
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return true
end

function Acid.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "AcidVat", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local liquid = Shape.Need(model, "Acid")
	Shape.Liquid(liquid, "Acid")
	local root = Shape.Root(model)
	local surface = Shape.At(model, "Surface").Position.Y - root.Position.Y
	local box, size = Bed.Over(model, liquid.Size.X, liquid.Size.Z, -0.5, surface + 2.5)
	local sensor = Shape.Sensor(model, "Sensor", size, root.CFrame:ToObjectSpace(box))
	local exits: { Vector3 } = {}
	for _, point in Shape.Numbered(model, "Rescue") do
		table.insert(exits, point.Position)
	end
	Shape.Area(
		context,
		zone.Name,
		"Hazard",
		root.CFrame * CFrame.new(0, 3, 0),
		Vector3.new(width, 6, length),
		true
	)

	local function melt(bed: Bed.Bed, victim: Bed.Victim)
		local body = victim.Model
		Crowd.Fx(context, Wire.Acid, victim.Torso.Position, Vector3.yAxis, 14)
		Sfx.Play(context, root, "Element", "Hiss")
		Crowd.Caption(model, "Dissolved")
		Bed.Free(bed, victim, false)
		context.Services.NpcService:Remove(body)
	end

	local function enter(bed: Bed.Bed, victim: Bed.Victim, _now: number)
		local at = victim.Torso.Position
		Crowd.Fx(context, Wire.Acid, at, Vector3.yAxis, 8)
		Sfx.Play(context, root, "Element", "Acid")
		Crowd.Seen(context, at, "Hazard", 40, victim.Model)
		Crowd.Hurt(context, victim.Model, victim.Torso, Body.Acid, poison, Vector3.zero)
		Bed.Stage(bed, victim, 1, "Acid bath!", "Hurt")
		Bed.Rescue(bed, victim)
		victim.Data.Eaten = {}
	end

	local function step(bed: Bed.Bed, victim: Bed.Victim, dt: number, now: number)
		local body = victim.Model
		victim.Timer += dt
		if victim.Timer >= burnEvery then
			victim.Timer = 0
			local state = Bed.Body(bed, victim)
			if state and state.Alive then
				Crowd.Hurt(context, body, victim.Torso, Body.Acid, poison, Vector3.zero)
				state.Poison = math.min(100, state.Poison + poison)
			end
			if state then
				local level = math.floor(state.Acid / 5) * 5
				if body:GetAttribute("Acid") ~= level then
					body:SetAttribute("Acid", level)
				end
			end
			Crowd.Fx(context, Wire.Acid, victim.Torso.Position, Vector3.yAxis, 2)
		end
		local kept = Bed.Body(bed, victim)
		if kept and kept.Immortal then
			return
		end
		local whole = kept ~= nil and not kept.Severing
		local elapsed = now - victim.Since
		local eaten = victim.Data.Eaten :: { boolean }
		for index, tier in tiers do
			if not eaten[index] and Stages.Eaten(elapsed, tier.Start, eatRate) >= 100 then
				eaten[index] = true
				if index == #tiers then
					melt(bed, victim)
					return
				elseif whole then
					continue
				end
				local any = false
				for _, name in tier.Parts do
					any = dissolve(context, body, name) or any
				end
				if any then
					Sfx.Play(context, root, "Element", "Hiss", nil, 0.9 + index * 0.05)
					Bed.Stage(bed, victim, index + 1, tier.Caption, if index == 1 then "Hurt" else nil)
				end
			end
		end
	end

	local bed = Bed.New(context, {
		Name = "Acid",
		Box = box,
		Size = size,
		Sensor = sensor,
		Sound = root,
		Loop = { "Element", "Hiss" },
		People = true,
		PlayerInside = function(part)
			local at = box:PointToObjectSpace(part.Position)
			return math.abs(at.X) <= size.X / 2 and math.abs(at.Z) <= size.Z / 2
		end,
		Slow = 0.75,
		Hurt = 4,
		Keep = false,
		Enter = enter,
		Step = step,
		Exit = function(_bed: Bed.Bed, victim: Bed.Victim): Vector3
			local at = victim.Torso.Position
			return if #exits > 0 then Bed.Nearest(exits, at) else Bed.Edge(box, size, at, 4)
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

return Acid
