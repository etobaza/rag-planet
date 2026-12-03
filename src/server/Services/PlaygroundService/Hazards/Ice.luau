--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Crowd = require(script.Parent.Parent.Crowd)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)

local Ice = {}

local width, length = 96, 40
local rinkW, rinkD = 91.5, 35.5
local corner = 5.7745
local chill = 3
local chillCap = 40
local grumbleEvery = 8
local slipAfter = 2.5
local white = Color3.fromRGB(236, 240, 244)

local function standIn(model: Model)
	local ice = Shape.Part(
		model,
		"Ice",
		Vector3.new(rinkW, 0.6, rinkD),
		CFrame.new(0, 0.3, 0),
		Color3.fromRGB(196, 226, 240),
		Enum.Material.Ice
	)
	ice.Reflectance = 0.15
	Bed.Frame(model, "Boards", width, length, 4, 1.2, white, Enum.Material.SmoothPlastic, 8)
	Shape.Part(
		model,
		"Lines",
		Vector3.new(1, 0.05, rinkD),
		CFrame.new(0, 0.63, 0),
		Shape.Colors.Red,
		Enum.Material.SmoothPlastic,
		false
	)
	for _, x in { -24, 24 } do
		Shape.Part(
			model,
			"Marks",
			Vector3.new(0.6, 0.05, rinkD),
			CFrame.new(x, 0.63, 0),
			Shape.Colors.Blue,
			Enum.Material.SmoothPlastic,
			false
		)
	end
	Shape.Marker(model, "Gate", CFrame.new(0, 0, -18.3) * CFrame.Angles(0, math.pi, 0))
	Shape.Marker(model, "Surface", CFrame.new(0, 0.6, 0))
end

local function slippery(model: Model)
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and (child.Name == "Ice" or child:GetAttribute("Owner") == "Ice") then
			Surfaces.Apply(child, "Ice")
		end
	end
end

function Ice.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "IceRink", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	slippery(model)
	local root = Shape.Root(model)
	local gate = Shape.At(model, "Gate")
	local box, size = Bed.Over(model, rinkW, rinkD, 0, 6)
	local sensor = Shape.Sensor(model, "Sensor", Vector3.new(rinkW, 3, rinkD), CFrame.new(0, 2, 0))
	Shape.Area(
		context,
		zone.Name,
		"Hazard",
		root.CFrame * CFrame.new(0, 3, 0),
		Vector3.new(rinkW, 6, rinkD),
		false
	)
	Shape.Spot(context, "Climb", gate)
	local function inside(part: BasePart): boolean
		local at = root.CFrame:PointToObjectSpace(part.Position)
		local x, z = math.abs(at.X), math.abs(at.Z)
		return x <= rinkW / 2 and z <= rinkD / 2 and x + z <= (rinkW + rinkD) / 2 - corner
	end

	local bed = Bed.New(context, {
		Name = "Ice",
		Box = box,
		Size = size,
		Sensor = sensor,
		Sound = root,
		Loop = nil,
		People = true,
		Slow = 0.8,
		Keep = false,
		PlayerInside = inside,
		VictimInside = inside,
		Enter = function(rink: Bed.Bed, victim: Bed.Victim, _now: number)
			Bed.Stage(rink, victim, 1, "Slippery!", nil)
		end,
		Step = function(rink: Bed.Bed, victim: Bed.Victim, dt: number, _now: number)
			if not inside(victim.Torso) then
				Bed.Free(rink, victim, false)
				return
			end
			victim.Timer += dt
			victim.Value += dt
			if victim.Value >= slipAfter then
				if victim.Model:GetAttribute("Mode") ~= "Down" then
					local heading = context.Random:NextNumber(0, math.pi * 2)
					local slide = Vector3.new(math.cos(heading), 0, math.sin(heading))
						* context.Random:NextNumber(10, 18)
					Crowd.Launch(context, victim.Model, slide + Vector3.yAxis * 6, nil)
					context.Services.NpcService:Ragdoll(victim.Model, 1.4)
					Crowd.Say(context, victim.Model, "Startle")
				end
				Bed.Free(rink, victim, false)
				return
			end
			if victim.Timer < 1 then
				return
			end
			victim.Timer = 0
			local body = Bed.Body(rink, victim)
			if body and body.Alive and body.Frost < chillCap then
				body.Frost = math.min(chillCap, body.Frost + chill)
				body.FrostHold = 1
			end
			if victim.Value >= grumbleEvery then
				victim.Value = 0
				Crowd.Say(context, victim.Model, "Cold")
			end
		end,
		Exit = function(_bed: Bed.Bed, _victim: Bed.Victim): Vector3
			return gate.Position - gate.LookVector * 3.4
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

return Ice
