--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)

local FoamPit = {}

local depth = 7
local soak = 0.65
local fastFall = 20
local cooldown = 1
local cubes = {
	Color3.fromRGB(240, 120, 160),
	Color3.fromRGB(120, 200, 240),
	Color3.fromRGB(250, 220, 90),
	Color3.fromRGB(140, 220, 140),
}

local function standIn(zone: Types.Zone): (model: Model) -> ()
	local hole = zone.Options.Hole :: { number }
	local w, d = hole[1], hole[2]
	return function(model: Model)
		local colors = Shape.Colors
		local floor = Shape.Part(
			model,
			"Floor",
			Vector3.new(w, 1, d),
			CFrame.new(0, -depth - 0.5, 0),
			cubes[1],
			Enum.Material.Fabric
		)
		Surfaces.Apply(floor, "Foam")
		for _, sign in { -1, 1 } do
			Shape.Part(
				model,
				"Walls",
				Vector3.new(1.5, depth, d),
				CFrame.new(sign * (w / 2 - 0.75), -depth / 2, 0),
				colors.White,
				Enum.Material.SmoothPlastic
			)
			Shape.Part(
				model,
				"Walls",
				Vector3.new(w - 3, depth, 1.5),
				CFrame.new(0, -depth / 2, sign * (d / 2 - 0.75)),
				colors.White,
				Enum.Material.SmoothPlastic
			)
		end
		local foam = Shape.Part(
			model,
			"Foam",
			Vector3.new(w - 3, depth - 2, d - 3),
			CFrame.new(0, -depth / 2 - 1, 0),
			cubes[2],
			Enum.Material.Fabric,
			false
		)
		foam.CanTouch = true
		for index, color in cubes do
			local angle = index * math.pi / 2 + 0.4
			Shape.Part(
				model,
				"Cubes",
				Vector3.new(2.4, 2.4, 2.4),
				CFrame.new(math.cos(angle) * 6, -1.6, math.sin(angle) * 6) * CFrame.Angles(0.3, index, 0.2),
				color,
				Enum.Material.Fabric,
				false
			)
		end
		Shape.Part(
			model,
			"Ladder",
			Vector3.new(2.4, depth + 1, 0.3),
			CFrame.new(0, -depth / 2 + 0.5, -d / 2 + 1.7),
			colors.Steel,
			Enum.Material.Metal,
			false
		)
		Shape.Marker(model, "Exit", CFrame.new(0, 0, -d / 2 - 1))
	end
end

function FoamPit.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "FoamPit", Shape.Place(context, zone), context.Root, standIn(zone))
	model.Name = zone.Name
	local hole = zone.Options.Hole :: { number }
	local root = Shape.Root(model)
	local exit = Shape.At(model, "Exit")
	local offset = root.CFrame:ToObjectSpace(exit).Position
	Bed.Truss(model, CFrame.new(offset.X, -depth / 2, -hole[2] / 2 + 2.6), depth + 1)
	Shape.Spot(context, "Climb", exit)
	Shape.Area(
		context,
		zone.Name,
		"Pit",
		root.CFrame * CFrame.new(0, -depth / 2, 0),
		Vector3.new(hole[1], depth, hole[2]),
		false
	)
	local foam = Shape.Find(model, "Foam")
	local recent: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local touch: RBXScriptConnection? = nil

	local function soften(part: BasePart)
		local now = os.clock()
		local body = Crowd.Npc(part)
		if body then
			if (recent[body] or 0) > now then
				return
			end
			local torso = Crowd.Torso(body)
			local velocity = if torso then torso.AssemblyLinearVelocity else Vector3.zero
			if velocity.Y > -fastFall then
				return
			end
			recent[body] = now + cooldown
			Crowd.Launch(context, body, -velocity * soak)
			Crowd.Fx(context, Wire.Dust, part.Position, Vector3.yAxis, 5)
			Sfx.Play(context, root, "Hit", "Soft", math.clamp(-velocity.Y / 80, 0.3, 1))
			Crowd.Caption(body, "Soft landing")
			return
		end
		local player = Crowd.Victim(part)
		if not player or (recent[player] or 0) > now then
			return
		end
		local rootPart = Crowd.Root(player)
		local velocity = if rootPart then rootPart.AssemblyLinearVelocity else Vector3.zero
		if velocity.Y > -fastFall then
			return
		end
		recent[player] = now + cooldown
		Crowd.Bounce(player, -velocity * soak, 0.1)
		Crowd.Fx(context, Wire.Dust, part.Position, Vector3.yAxis, 5)
	end

	if foam then
		touch = foam.Touched:Connect(soften)
	end
	return {
		Name = zone.Name,
		Model = model,
		Stop = function()
			if touch then
				touch:Disconnect()
				touch = nil
			end
		end,
	}
end

return FoamPit
