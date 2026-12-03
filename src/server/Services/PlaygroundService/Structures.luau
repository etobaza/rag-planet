--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Crowd = require(script.Parent.Crowd)
local Habitats = require(script.Parent.Habitats)
local Motion = require(script.Parent.Motion)
local Shape = require(script.Parent.Shape)
local Sfx = require(script.Parent.Sfx)
local Types = require(script.Parent.Types)

local Structures = {}
local colors = Shape.Colors
local metal = Enum.Material.Metal
local concrete = Enum.Material.Concrete
local wood = Enum.Material.WoodPlanks

type Builder = (model: Model, zone: Types.Zone) -> ()

local function upright(height: number, at: Vector3): CFrame
	return CFrame.new(at + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
end

local function fence(
	model: Model,
	name: string,
	w: number,
	d: number,
	height: number,
	gap: number,
	color: Color3
)
	local thick = 0.6
	local side = (w - gap) / 2
	Shape.Part(
		model,
		name,
		Vector3.new(side, height, thick),
		CFrame.new(-(gap + side) / 2, height / 2, -d / 2),
		color,
		metal
	)
	Shape.Part(
		model,
		name,
		Vector3.new(side, height, thick),
		CFrame.new((gap + side) / 2, height / 2, -d / 2),
		color,
		metal
	)
	Shape.Part(model, name, Vector3.new(w, height, thick), CFrame.new(0, height / 2, d / 2), color, metal)
	Shape.Part(model, name, Vector3.new(thick, height, d), CFrame.new(-w / 2, height / 2, 0), color, metal)
	Shape.Part(model, name, Vector3.new(thick, height, d), CFrame.new(w / 2, height / 2, 0), color, metal)
end

local builders: { [string]: Builder } = {
	SpawnPlaza = function(model)
		local deck = Shape.Part(
			model,
			"Deck",
			Vector3.new(60, 3, 44),
			CFrame.new(0, 1.5, 0),
			colors.Concrete,
			concrete
		)
		Surfaces.Apply(deck, "Tile")
		Shape.Wedge(
			model,
			"Steps",
			Vector3.new(40, 3, 6),
			CFrame.new(0, 1.5, -25) * CFrame.Angles(0, math.pi, 0),
			colors.Concrete,
			concrete
		)
		Shape.Part(
			model,
			"Kerb",
			Vector3.new(60.6, 0.6, 44.6),
			CFrame.new(0, 3.1, 0),
			colors.Stone,
			concrete,
			false
		).Transparency =
			0.7
		for _, x in { -26, 26 } do
			Shape.Part(model, "Planter", Vector3.new(6, 3, 6), CFrame.new(x, 4.5, 18), colors.Stone, concrete)
			Shape.Ball(model, "Shrub", 5, CFrame.new(x, 7, 18), colors.Green, Enum.Material.Grass, false)
			Shape.Cylinder(
				model,
				"Flagpole",
				26,
				0.6,
				upright(26, Vector3.new(x, 3, -18)),
				colors.Steel,
				metal
			)
			Shape.Part(
				model,
				"Flag",
				Vector3.new(0.2, 4, 7),
				CFrame.new(x, 26, -14.5),
				colors.Blue,
				Enum.Material.Fabric,
				false
			)
		end
		for index, x in { -12, -4, 4, 12 } do
			Shape.Marker(model, "Spawn" .. index, CFrame.new(x, 3, 0) * CFrame.Angles(0, math.pi, 0))
		end
		Shape.Marker(model, "Sign", CFrame.new(0, 8, 21))
	end,
	Leaderboard = function(model)
		for _, x in { -7.5, 7.5 } do
			Shape.Part(model, "Frame", Vector3.new(1, 20, 1), CFrame.new(x, 10, 0), colors.Dark, metal)
		end
		Shape.Part(
			model,
			"Screen",
			Vector3.new(14, 11, 0.6),
			CFrame.new(0, 12.5, 0),
			colors.Rubber,
			Enum.Material.SmoothPlastic
		)
		Shape.Part(model, "Header", Vector3.new(16, 2.4, 0.8), CFrame.new(0, 19.2, 0), colors.Yellow)
		Shape.Marker(model, "Screen", CFrame.new(0, 12.5, -0.35))
	end,
	DisplayStand = function(model)
		Shape.Cylinder(model, "Plinth", 3, 8, upright(3, Vector3.zero), colors.White, concrete)
		Shape.Cylinder(model, "Top", 0.8, 7, upright(0.8, Vector3.new(0, 3, 0)), colors.Dark, metal)
		Shape.Marker(model, "Item", CFrame.new(0, 5.5, 0))
	end,
	Bench = function(model)
		local seat = Shape.Part(
			model,
			"Slats",
			Vector3.new(6.1, 0.42, 1.6),
			CFrame.new(0, 1.79, -0.18),
			colors.Wood,
			wood
		)
		Surfaces.Apply(seat, "Wood")
		Shape.Part(
			model,
			"Slats",
			Vector3.new(6, 1.7, 0.34),
			CFrame.new(0, 3.08, 0.6) * CFrame.Angles(math.rad(12.3), 0, 0),
			colors.Wood,
			wood
		)
		for _, x in { -3.1, 3.1 } do
			Shape.Part(
				model,
				"Frame",
				Vector3.new(0.5, 2.8, 3),
				CFrame.new(x, 1.4, -0.05),
				colors.Dark,
				metal
			)
		end
		Shape.Marker(model, "Seat1", CFrame.new(-1.6, 2, -0.1))
		Shape.Marker(model, "Seat2", CFrame.new(1.6, 2, -0.1))
	end,
	LogBench = function(model)
		Shape.Part(model, "Log", Vector3.new(7.72, 1.15, 2.2), CFrame.new(0, 0.875, 0), colors.Wood, wood)
		Shape.Part(model, "Seat", Vector3.new(8, 0.15, 2.2), CFrame.new(0, 1.525, 0), colors.Wood, wood)
		for _, x in { -2.64, 2.64 } do
			Shape.Part(
				model,
				"Cradles",
				Vector3.new(1.28, 0.68, 2.08),
				CFrame.new(x, 0.34, 0),
				colors.Wood,
				wood
			)
		end
		Shape.Marker(model, "Seat1", CFrame.new(-1.8, 1.6, 0))
		Shape.Marker(model, "Seat2", CFrame.new(1.8, 1.6, 0))
	end,
	VehiclePad = function(model)
		Shape.Marker(model, "Spawn", CFrame.new(0, 1, 0) * CFrame.Angles(0, math.pi, 0))
	end,
	Bleachers = function(model)
		for tier = 0, 2 do
			local y = 2 + tier * 3
			local z = -4 + tier * 4
			Shape.Part(model, "Frame", Vector3.new(32, y, 4), CFrame.new(0, y / 2, z), colors.Steel, metal)
			Shape.Part(
				model,
				"Seats",
				Vector3.new(32, 0.4, 3.6),
				CFrame.new(0, y + 0.2, z),
				colors.Blue,
				Enum.Material.SmoothPlastic
			)
			for index, x in { -12, -4, 4, 12 } do
				Shape.Marker(model, "Seat" .. (tier * 4 + index), CFrame.new(x, y + 0.6, z))
			end
		end
		Shape.Part(model, "Rails", Vector3.new(32, 3, 0.3), CFrame.new(0, 9.5, 6), colors.Dark, metal)
		Shape.Marker(model, "Aisle", CFrame.new(-17, 0, -6))
	end,
	Bullseye = function(model)
		local sizes = { 30, 22, 14, 6 }
		for index, size in sizes do
			local part = Shape.Cylinder(
				model,
				"Ring" .. index,
				0.3,
				size,
				upright(0.3, Vector3.new(0, (index - 1) * 0.05, 0)),
				if index % 2 == 1 then colors.White else colors.Red,
				Enum.Material.Fabric
			)
			Surfaces.Apply(part, "Foam")
		end
		Shape.Marker(model, "Center", CFrame.new(0, 0.5, 0))
	end,
	Paddock = function(model, zone)
		fence(model, "PaddockFence", zone.W, zone.D, 16, 28, colors.Steel)
		local leafL = Shape.Part(
			model,
			"LeafL",
			Vector3.new(14, 16, 0.8),
			CFrame.new(-7, 8, -zone.D / 2),
			colors.Dark,
			metal
		)
		local leafR = Shape.Part(
			model,
			"LeafR",
			Vector3.new(14, 16, 0.8),
			CFrame.new(7, 8, -zone.D / 2),
			colors.Dark,
			metal
		)
		Shape.Moving(leafL, "Hinge", Vector3.yAxis, 100, leafL.CFrame * CFrame.new(-7, 0, 0))
		Shape.Moving(leafR, "Hinge", Vector3.yAxis, -100, leafR.CFrame * CFrame.new(7, 0, 0))
		Shape.Marker(model, "Gate", CFrame.new(0, 0, -zone.D / 2))
		Shape.Marker(model, "Control", CFrame.new(18, 0, -zone.D / 2 - 3))
	end,
	Pen = function(model, zone)
		fence(model, "PenFence", zone.W, zone.D, 6, 10, colors.Wood)
		Shape.Marker(model, "Gate", CFrame.new(0, 0, -zone.D / 2))
	end,
	BoulderRun = function(model, zone)
		local strip = Shape.Part(
			model,
			"Path",
			Vector3.new(zone.W, 0.2, zone.D),
			CFrame.new(0, 0.1, 0),
			colors.Dirt,
			Enum.Material.Ground
		)
		Surfaces.Apply(strip, "Dirt")
	end,
	SiteCabin = function(model)
		Shape.Part(model, "Box", Vector3.new(20, 9, 9), CFrame.new(0, 4.5, 0), colors.Yellow, metal)
		Shape.Part(
			model,
			"Door",
			Vector3.new(3, 6.5, 0.2),
			CFrame.new(-5, 3.25, -4.55),
			colors.Dark,
			metal,
			false
		)
		Shape.Part(
			model,
			"Windows",
			Vector3.new(8, 2.4, 0.2),
			CFrame.new(4, 5.5, -4.55),
			colors.Glass,
			Enum.Material.SmoothPlastic,
			false
		).Transparency =
			0.4
		Shape.Marker(model, "Door", CFrame.new(-5, 0, -6))
	end,
	Skip = function(model)
		Shape.Part(model, "Skip", Vector3.new(12, 0.6, 6), CFrame.new(0, 0.3, 0), colors.Yellow, metal)
		Shape.Part(model, "Skip", Vector3.new(12, 5, 0.5), CFrame.new(0, 2.5, -2.75), colors.Yellow, metal)
		Shape.Part(model, "Skip", Vector3.new(12, 5, 0.5), CFrame.new(0, 2.5, 2.75), colors.Yellow, metal)
		Shape.Part(model, "Skip", Vector3.new(0.5, 5, 6), CFrame.new(-5.75, 2.5, 0), colors.Yellow, metal)
		Shape.Part(model, "Skip", Vector3.new(0.5, 5, 6), CFrame.new(5.75, 2.5, 0), colors.Yellow, metal)
	end,
	SitePile = function(model)
		Shape.Wedge(
			model,
			"Pile",
			Vector3.new(12, 4, 5),
			CFrame.new(0, 2, -2.5),
			colors.Dirt,
			Enum.Material.Ground
		)
		Shape.Wedge(
			model,
			"Pile",
			Vector3.new(12, 4, 5),
			CFrame.new(0, 2, 2.5) * CFrame.Angles(0, math.pi, 0),
			colors.Dirt,
			Enum.Material.Ground
		)
	end,
	PinWall = function(model, zone)
		local panel = Shape.Part(
			model,
			"Panel",
			Vector3.new(zone.W - 4, 42, 4),
			CFrame.new(0, 23, 0),
			colors.Wood,
			wood
		)
		Surfaces.Apply(panel, "Wood")
		for _, x in { -zone.W / 2 + 1, zone.W / 2 - 1 } do
			Shape.Part(model, "Frame", Vector3.new(2, 44, 6), CFrame.new(x, 22, 0), colors.Dark, metal)
		end
		Shape.Part(model, "Frame", Vector3.new(zone.W, 2, 6), CFrame.new(0, 1, 0), colors.Dark, metal)
		Shape.Marker(model, "Face", CFrame.new(0, 22, -2.1))
	end,
	Plinth = function(model)
		Shape.Part(model, "Plinth", Vector3.new(8, 6, 8), CFrame.new(0, 3, 0), colors.White, concrete)
		Shape.Marker(model, "Top", CFrame.new(0, 6, 0))
	end,
	Partition = function(model)
		Shape.Part(
			model,
			"Panel",
			Vector3.new(16, 11, 1),
			CFrame.new(0, 6.5, 0),
			colors.White,
			Enum.Material.SmoothPlastic
		)
		for _, x in { -6, 6 } do
			Shape.Part(model, "Feet", Vector3.new(1.5, 1, 4), CFrame.new(x, 0.5, 0), colors.Dark, metal)
		end
	end,
	Lookout = function(model)
		Shape.Part(model, "Tower", Vector3.new(10, 30, 10), CFrame.new(0, 15, 0), colors.White, concrete)
		Shape.Part(model, "Gallery", Vector3.new(16, 1, 16), CFrame.new(0, 30.5, 0), colors.Dark, metal)
		for index = 0, 3 do
			local turn = CFrame.Angles(0, index * math.pi / 2, 0)
			Shape.Part(
				model,
				"Gallery",
				Vector3.new(16, 3, 0.4),
				turn * CFrame.new(0, 32.5, 7.8),
				colors.Dark,
				metal
			)
		end
		Shape.Neon(
			Shape.Ball(model, "Lamp", 4, CFrame.new(0, 34, 0), colors.Yellow, nil, false),
			colors.Yellow
		)
		local ladder = Instance.new("TrussPart")
		ladder.Name = "Ladder"
		ladder.Size = Vector3.new(2, 30, 2)
		ladder.CFrame = Shape.Root(model).CFrame * CFrame.new(0, 15, 6)
		ladder.Anchored = true
		ladder.CanTouch = false
		ladder.CastShadow = false
		ladder.Color = colors.Steel
		ladder.Parent = model
		Shape.Marker(model, "Top", CFrame.new(0, 31, -6))
		Shape.Marker(model, "Climb", CFrame.new(0, 0, 8))
	end,
}

local function harvest(context: Types.Context, model: Model, zone: Types.Zone)
	local name = zone.Model :: string
	if name == "Bench" or name == "LogBench" then
		for _, at in Shape.Numbered(model, "Seat") do
			Shape.Spot(context, "Seat", at)
		end
	elseif name == "Bleachers" then
		for _, at in Shape.Numbered(model, "Seat") do
			Shape.Spot(context, if zone.Options.Ring then "Ring" else "Watch", at)
		end
		if zone.Options.Ring then
			for _, at in Shape.Numbered(model, "Watch") do
				Shape.Spot(context, "RingWatch", at)
			end
		end
		Shape.Spot(context, "Climb", Shape.At(model, "Aisle"))
	elseif name == "SpawnPlaza" then
		for _, at in Shape.Numbered(model, "Spawn") do
			Shape.Spot(context, "Plaza", at)
		end
	elseif name == "Leaderboard" then
		local kind = zone.Options.Board :: string
		model:SetAttribute("Board", kind)
		context.Boards[kind] = model
		CollectionService:AddTag(model, "SandboxBoard")
	elseif name == "DisplayStand" then
		CollectionService:AddTag(model, "SandboxShowcase")
		Shape.Spot(context, "Showcase", Shape.At(model, "Item"))
	elseif name == "VehiclePad" then
		local spawn = Shape.Place(context, zone) * CFrame.Angles(0, math.pi, 0)
		local vehicles = context.Services.VehicleService
		if vehicles and vehicles.Pad then
			vehicles:Pad(zone.Options.Vehicle :: string, spawn)
		end
		Shape.Spot(context, "VehiclePad", spawn)
	elseif name == "Bullseye" then
		Shape.Spot(context, "Target", Shape.At(model, "Center"))
	elseif name == "Plinth" then
		Shape.Spot(context, "Plinth", Shape.At(model, "Top"))
	elseif name == "BoulderRun" then
		Shape.Area(context, zone.Name, "Lane", model:GetPivot(), Vector3.new(zone.W, 8, zone.D), false)
	end
end

local function kitEnclosure(context: Types.Context, zone: Types.Zone, name: string): (Model?, Model?)
	local paddock = name == "Paddock"
	local kit = context.Kit
	local key = if paddock then "PaddockFence" else "PenFence"
	if not kit or not kit.Has(key) or (paddock and not kit.Has("PaddockGate")) then
		return nil, nil
	end
	local footing = Shape.Place(context, zone)
	local model = Shape.Model(zone.Name, footing)
	local gateAt = CFrame.new(0, 0, -zone.D / 2)
	local animated: Model? = nil
	local opening = 11
	if paddock then
		animated = kit.Spawn("PaddockGate", footing * gateAt, model)
		if not animated then
			model:Destroy()
			return nil, nil
		end
		opening = 30.9
	end
	local nominal = if paddock then 16 else 12
	local halfWidth, halfDepth = zone.W / 2, zone.D / 2
	local function segments(from: Vector3, to: Vector3): boolean
		local distance = (to - from).Magnitude
		local count = math.max(1, math.round(distance / nominal))
		local length = distance / count
		local direction = (to - from).Unit
		for index = 1, count do
			local point = from + direction * length * (index - 0.5)
			local frame = footing * CFrame.fromMatrix(point, direction, Vector3.yAxis)
			local segment: Model? = kit.Spawn(key, frame, model)
			if not segment then
				return false
			end
			local root = Shape.Root(segment)
			local scale = length / nominal
			for _, part in segment:GetChildren() do
				if part:IsA("BasePart") and part ~= root then
					local offset = frame:ToObjectSpace(part.CFrame)
					local position = offset.Position
					part.Size = Vector3.new(part.Size.X * scale, part.Size.Y, part.Size.Z)
					part.CFrame = frame
						* CFrame.new(position.X * scale, position.Y, position.Z)
						* offset.Rotation
				end
			end
		end
		return true
	end
	local a = Vector3.new(-halfWidth, 0, -halfDepth)
	local b = Vector3.new(halfWidth, 0, -halfDepth)
	local c = Vector3.new(halfWidth, 0, halfDepth)
	local d = Vector3.new(-halfWidth, 0, halfDepth)
	if
		not (
			segments(a, Vector3.new(-opening / 2, 0, -halfDepth))
			and segments(Vector3.new(opening / 2, 0, -halfDepth), b)
			and segments(b, c)
			and segments(c, d)
			and segments(d, a)
		)
	then
		model:Destroy()
		return nil, nil
	end
	Shape.Marker(model, "Gate", gateAt)
	model.Parent = context.Root
	return model, animated
end

local function gate(context: Types.Context, model: Model, moving: Model): Types.Machine
	local leaves = { Motion.Group(moving, { "LeafL" }), Motion.Group(moving, { "LeafR" }) }
	local open = false
	local control = Shape.Attachment(moving, "Control") or Shape.Root(moving)
	local prompt: ProximityPrompt
	prompt = Shape.Prompt(control, "Open gate", "Paddock", 0.5, 12, function(player: Player)
		if open then
			return
		end
		open = true
		prompt.Enabled = false
		Sfx.Play(context, Shape.Root(model), "World", "GateCreak")
		for _, leaf in leaves do
			local angle = leaf.Primary:GetAttribute("Range") :: number? or 100
			if moving ~= model then
				-- The authored leaves touch the jamb just before 88 degrees.
				angle = math.clamp(angle, -84, 84)
			end
			Motion.Swing(leaf, angle, 1.4)
			local hinge = leaf.Hinge
			if hinge then
				hinge.LowerAngle = math.min(0, angle)
				hinge.UpperAngle = math.max(0, angle)
				hinge.LimitsEnabled = true
			end
		end
		Crowd.Caption(model, "Gate open!")
		Crowd.Seen(context, model:GetPivot().Position, "Gate", 80)
		context.Emit("Gate", player, model)
		context.Stunt(player, "PaddockGate")
	end)
	local function reset()
		open = false
		for _, leaf in leaves do
			Motion.Park(leaf)
		end
		prompt.Enabled = true
	end
	return { Name = model.Name, Model = model, Reset = reset }
end

function Structures.Build(context: Types.Context, zone: Types.Zone): Types.Machine?
	local name = zone.Model :: string
	local builder = builders[name]
	if not builder then
		warn(`[PlaygroundService] no structure builder for {name}`)
		return nil
	end
	if name == "VehiclePad" then
		local marker = Shape.Model(zone.Name, Shape.Place(context, zone))
		harvest(context, marker, zone)
		marker:Destroy()
		return nil
	end
	local assembled: Model? = nil
	local animated: Model? = nil
	if name == "Paddock" or name == "Pen" then
		assembled, animated = kitEnclosure(context, zone, name)
	end
	local model = assembled
		or Shape.Spawn(context, name, Shape.Place(context, zone), context.Root, function(made: Model)
			builder(made, zone)
		end)
	model.Name = zone.Name
	harvest(context, model, zone)
	if name == "Paddock" or name == "Pen" then
		local size = Vector3.new(zone.W, 20, zone.D)
		Shape.Area(context, zone.Options.Animal :: string, "Animal", model:GetPivot(), size, false)
	end
	if name == "Pen" then
		Habitats.Dress(context, model, zone.Options.Animal :: string, zone.D)
	elseif name == "Paddock" then
		return gate(context, model, animated or model)
	end
	return nil
end

function Structures.Point(context: Types.Context, kind: string, x: number, z: number)
	Shape.Spot(context, kind, context.Origin * CFrame.new(x, 0, z))
end

return Structures
