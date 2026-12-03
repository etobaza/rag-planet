--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Cues = require(script.Parent.Cues)
local Emitters = require(script.Parent.Emitters)
local Goo = require(script.Parent.Goo)
local GoreRules = require(script.Parent.GoreRules)
local Marks = require(script.Parent.Marks)
local Pieces = require(script.Parent.Pieces)
local Splats = require(script.Parent.Splats)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Surface = "Stone" | "Metal" | "Wood" | "Glass" | "Soil" | "Sand" | "Water" | "Soft"

local Impacts = {}
local random = Random.new()
local hullRed = Color3.fromRGB(200, 58, 48)
local woodDust = Color3.fromRGB(200, 180, 150)
local soilDust = Color3.fromRGB(150, 124, 96)
local metalChips = Color3.fromRGB(150, 152, 158)
local surfaces: { [Enum.Material]: Surface } = {
	[Enum.Material.Metal] = "Metal",
	[Enum.Material.DiamondPlate] = "Metal",
	[Enum.Material.CorrodedMetal] = "Metal",
	[Enum.Material.Foil] = "Metal",
	[Enum.Material.Wood] = "Wood",
	[Enum.Material.WoodPlanks] = "Wood",
	[Enum.Material.Glass] = "Glass",
	[Enum.Material.Ice] = "Glass",
	[Enum.Material.Glacier] = "Glass",
	[Enum.Material.Neon] = "Glass",
	[Enum.Material.Grass] = "Soil",
	[Enum.Material.LeafyGrass] = "Soil",
	[Enum.Material.Ground] = "Soil",
	[Enum.Material.Mud] = "Soil",
	[Enum.Material.Sand] = "Sand",
	[Enum.Material.Snow] = "Sand",
	[Enum.Material.Salt] = "Sand",
	[Enum.Material.Water] = "Water",
	[Enum.Material.Fabric] = "Soft",
	[Enum.Material.Cardboard] = "Soft",
	[Enum.Material.Leather] = "Soft",
	[Enum.Material.Rubber] = "Soft",
	[Enum.Material.Carpet] = "Soft",
	[Enum.Material.Plaster] = "Soft",
}
local hard: { [string]: boolean } = { Stone = true, Metal = true, Wood = true, Glass = true }
local breakPresets: { [number]: string } = {
	[Wire.Debris.Wood] = "Wood",
	[Wire.Debris.Brick] = "Brick",
	[Wire.Debris.Metal] = "Metal",
	[Wire.Debris.Ice] = "Ice",
	[Wire.Debris.Glass] = "Glass",
	[Wire.Debris.Concrete] = "Concrete",
	[Wire.Debris.Stone] = "Stone",
	[Wire.Debris.Plastic] = "Plastic",
	[Wire.Debris.Rubber] = "Rubber",
}
local breakDust: { [string]: Color3 } = {
	Wood = woodDust,
	Brick = Color3.fromRGB(190, 140, 120),
	Metal = Color3.fromRGB(180, 180, 184),
	Ice = Color3.fromRGB(220, 240, 250),
	Glass = Color3.fromRGB(230, 240, 244),
	Concrete = Color3.fromRGB(214, 210, 202),
	Stone = Color3.fromRGB(190, 186, 180),
	Plastic = Color3.fromRGB(230, 228, 222),
	Rubber = Color3.fromRGB(120, 118, 116),
}

local function tone(result: RaycastResult): Color3?
	local part = result.Instance
	return if part:IsA("Terrain") then nil else part.Color
end

local function facing(position: Vector3, direction: Vector3): CFrame
	return CFrame.lookAt(
		position,
		position + (if direction.Magnitude > 0.05 then direction.Unit else Vector3.yAxis)
	)
end

local function surfaceOf(result: RaycastResult): Surface
	local part = result.Instance
	if
		result.Material == Enum.Material.SmoothPlastic
		and part:IsA("BasePart")
		and part.Transparency >= 0.25
		and part.Transparency < 0.95
	then
		return "Glass"
	end
	return surfaces[result.Material] or "Stone"
end

function Impacts.Surface(context: Context, result: RaycastResult, power: number, bullet: boolean)
	local position = result.Position
	local frame = CFrame.lookAt(position, position + result.Normal)
	local kind = surfaceOf(result)
	local scale = math.clamp(0.6 + power / 60, 0.6, 1.8)
	local color = tone(result)
	if kind == "Stone" then
		Emitters.Burst(context, "Chips", frame, 5, scale, color)
		Emitters.Burst(context, "HitDust", frame, 2, scale, color and color:Lerp(Color3.new(1, 1, 1), 0.4))
	elseif kind == "Metal" then
		Emitters.Burst(context, "Sparks", frame, 8, scale)
		Emitters.Burst(context, "Chips", frame, 2, scale * 0.6, metalChips)
	elseif kind == "Wood" then
		Emitters.Burst(context, "Splinters", frame, 5, scale)
		Emitters.Burst(context, "HitDust", frame, 1, scale, woodDust)
	elseif kind == "Glass" then
		Emitters.Burst(context, "Shards", frame, 6, scale)
		Emitters.Burst(context, "Glints", frame, 2, scale)
	elseif kind == "Soil" then
		Emitters.Burst(context, "Dirt", frame, 5, scale)
		Emitters.Burst(context, "HitDust", frame, 2, scale, soilDust)
	elseif kind == "Sand" then
		Emitters.Burst(context, "Grit", frame, 4, scale, color)
	elseif kind == "Water" then
		Emitters.Burst(context, "Spray", frame, 2, scale * 0.5)
		Emitters.Burst(context, "Droplets", frame, 6, scale)
	else
		Emitters.Burst(context, "Lint", frame, 3, scale, color)
	end
	if bullet and hard[kind] then
		Splats.Hole(context, result, 0.22)
		if kind ~= "Glass" then
			Emitters.Burst(context, "Sparks", frame, 3, scale * 0.7)
		end
		if kind == "Metal" and random:NextNumber() < 0.35 then
			context.Audio:Play(Cues.Ricochet, position)
		end
	end
	context.Audio:Play(Cues.Surfaces[kind], position)
end

local function probe(context: Context, position: Vector3, direction: Vector3): RaycastResult?
	local back = if direction.Magnitude > 0.05 then direction.Unit else Vector3.yAxis
	return workspace:Raycast(position + back * 0.6, -back * 1.6, context.Params)
end

function Impacts.Spark(context: Context, position: Vector3, direction: Vector3, amount: number)
	if not Goo.Token(context) then
		return
	end
	local result = probe(context, position, direction)
	if result then
		Impacts.Surface(context, result, amount * 10, true)
	else
		Emitters.Burst(context, "Sparks", facing(position, direction), 6)
	end
end

function Impacts.Dust(context: Context, position: Vector3, direction: Vector3, amount: number)
	if not Goo.Token(context) then
		return
	end
	local result = probe(context, position, direction)
	if result then
		Impacts.Surface(context, result, amount * 10, false)
	end
	Emitters.Burst(context, "Dust", facing(position, direction), 1, math.clamp(amount / 3, 0.5, 2))
end

local function bruise(context: Context, position: Vector3, power: number)
	local nearest: BasePart? = nil
	local best = math.huge
	for _, part in workspace:GetPartBoundsInRadius(position, 1.5, context.Bodies) do
		local distance = (part.Position - position).Magnitude
		if distance < best then
			nearest, best = part, distance
		end
	end
	if nearest then
		Marks.Bruise(context, nearest, power)
	end
end

function Impacts.Thud(context: Context, position: Vector3, direction: Vector3, amount: number)
	local power = math.min(amount * 5, 400)
	bruise(context, position, power)
	if not Goo.Token(context) then
		return
	end
	local scale = GoreRules.PunchScale(power)
	local frame = facing(position, direction)
	Emitters.Burst(context, "HitStar", frame, 1, scale)
	if scale >= 0.9 then
		Emitters.Burst(context, "HitRing", frame, 1, scale)
	end
	if scale >= 1.4 then
		Emitters.Burst(context, "HitDust", frame, 3, scale * 0.6)
	end
	if power >= 40 and context.Settings.Gore then
		Emitters.Burst(context, "GooSpray", frame, 1, 0.8)
		Emitters.Burst(context, "GooDrops", frame, 3, 0.9)
	end
	local audio = context.Audio
	audio:Play(
		if power < 25 then Cues.ThudSmall elseif power < 60 then Cues.ThudMedium else Cues.ThudLarge,
		position
	)
	if power < 150 then
		audio:Play(Cues.Punch, position, 0.8)
	end
	if power >= 45 then
		audio:Play(
			if power < 70 then Cues.CrackSmall elseif power < 110 then Cues.CrackMedium else Cues.CrackLarge,
			position
		)
	end
end

function Impacts.Break(context: Context, position: Vector3, direction: Vector3, amount: number)
	local code = amount % 16
	local size = amount // 16
	local preset = breakPresets[code] or "Concrete"
	local up = if direction.Magnitude > 0.05 then direction.Unit else Vector3.yAxis
	Pieces.Burst(context, preset, position, up, 4 + size, 22, 0.8)
	local frame = CFrame.lookAt(position, position + up)
	Emitters.Burst(context, "Dust", frame, 3, 1 + size * 0.15, breakDust[preset])
	if preset == "Glass" or preset == "Ice" then
		Emitters.Burst(
			context,
			"Shards",
			frame,
			8,
			1 + size * 0.1,
			if preset == "Ice" then breakDust.Ice else nil
		)
	elseif preset == "Wood" then
		Emitters.Burst(context, "Splinters", frame, 8, 1 + size * 0.1)
	else
		Emitters.Burst(context, "Chips", frame, 8, 1 + size * 0.1, breakDust[preset])
	end
	context.Audio:Play(Cues.Breaks[code] or Cues.Breaks[6], position)
end

function Impacts.Dig(context: Context, position: Vector3, direction: Vector3, amount: number)
	local radius = math.clamp(amount / 10, 0.5, 4)
	local result = workspace:Raycast(position + Vector3.yAxis, Vector3.new(0, -4, 0), context.Params)
	local spot = if result then result.Position else position
	if result and result.Instance.Anchored then
		Splats.Scar(context, result, radius, true)
	end
	local up = (Vector3.yAxis + direction * 0.3).Unit
	Pieces.Burst(context, "Clod", spot, up, 5, 16, 0.6)
	Emitters.Burst(context, "Dirt", CFrame.lookAt(spot, spot + up), 8)
	Emitters.Burst(context, "Dust", CFrame.lookAt(spot, spot + up), 2, 0.8, soilDust)
	context.Audio:Play(Cues.Dig, spot)
end

function Impacts.Wreckage(context: Context, position: Vector3, _direction: Vector3, amount: number)
	local total = if context.Settings.Low then math.ceil(amount / 2) else amount
	for index = 1, total do
		local flat = random:NextUnitVector() * Vector3.new(1, 0, 1)
		local launch = flat * random:NextNumber(40, 80) + Vector3.new(0, 45, 0)
		Pieces.Spawn(context, "Hull", position, launch, 12, if index % 3 == 0 then hullRed else nil)
	end
end

return table.freeze(Impacts)
