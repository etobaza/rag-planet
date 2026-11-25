--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Folders = require(script.Parent.Parent.Parent.Utils.SandboxFolders)
local Hits = require(script.Parent.Hits)
local Types = require(script.Parent.Types)

type Zone = { Part: BasePart, Ends: number, Live: boolean }

local Zones = {}
local open: { Zone } = {}
local limit = 10
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 120

local looks = {
	[Body.Fire] = {
		Color = Color3.fromRGB(255, 120, 30),
		Glow = Color3.fromRGB(255, 200, 80),
		Tick = 0.5,
		Height = 3,
		Effect = Wire.Fire,
	},
	[Body.Poison] = {
		Color = Color3.fromRGB(120, 200, 70),
		Glow = Color3.fromRGB(170, 230, 120),
		Tick = 0.2,
		Height = 0.6,
		Effect = Wire.Gas,
	},
}

local function close(zone: Zone)
	if not zone.Live then
		return
	end
	zone.Live = false
	zone.Part:Destroy()
	local index = table.find(open, zone)
	if index then
		table.remove(open, index)
	end
end

local function visual(center: Vector3, radius: number, kind: number): BasePart
	local look = looks[kind]
	local gas = kind == Body.Poison
	local part = Instance.new("Part")
	part.Name = if gas then "GasCloud" else "FirePool"
	part.Shape = if gas then Enum.PartType.Ball else Enum.PartType.Cylinder
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	part.Material = if gas then Enum.Material.SmoothPlastic else Enum.Material.Neon
	part.Color = look.Color
	part.Transparency = if gas then 0.82 else 0.6
	part.Size = if gas then Vector3.one else Vector3.new(0.12, radius * 2, radius * 2)
	part.CFrame = if gas then CFrame.new(center) else CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(look.Color, look.Glow)
	particles.LightEmission = if gas then 0.2 else 1
	particles.Rate = math.clamp(radius * (if gas then 1.6 else 4), 6, 48)
	particles.Lifetime = NumberRange.new(if gas then 1.6 else 0.6, if gas then 2.6 else 1)
	particles.Speed = NumberRange.new(if gas then 1 else 2, if gas then 2.5 else 4)
	particles.Acceleration = Vector3.new(0, if gas then 0.4 else 6, 0)
	particles.Size = NumberSequence.new(if gas then 3 else 1.6, if gas then 5 else 0.4)
	particles.Transparency = NumberSequence.new(if gas then 0.55 else 0.15, 1)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Shape = Enum.ParticleEmitterShape.Cylinder
	particles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	particles.Parent = part
	part.Parent = Folders.Get("Zones")
	if gas then
		TweenService
			:Create(part, TweenInfo.new(1, Enum.EasingStyle.Quad), { Size = Vector3.one * radius * 2 })
			:Play()
	end
	return part
end

local function tick(
	context: Types.Context,
	center: Vector3,
	radius: number,
	kind: number,
	amount: number,
	by: Player?
)
	local roots: { Instance } = {}
	local npcs = workspace:FindFirstChild("Sandbox")
	local folder = npcs and npcs:FindFirstChild("Npcs")
	if folder then
		table.insert(roots, folder)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(roots, player.Character)
		end
	end
	overlap.FilterDescendantsInstances = roots
	local ceiling = center.Y + looks[kind].Height
	local seen: { [Instance]: boolean } = {}
	for _, part in workspace:GetPartBoundsInRadius(center, radius, overlap) do
		local owner = part.Parent
		if owner and not seen[owner] and part.Position.Y <= ceiling then
			seen[owner] = true
			Hits.Apply(context, part, kind, amount, part.Position, Vector3.yAxis, 0, by, false)
		end
	end
end

function Zones.Open(
	context: Types.Context,
	center: Vector3,
	radius: number,
	kind: number,
	amount: number,
	seconds: number,
	by: Player?
)
	while #open >= limit do
		close(open[1])
	end
	local zone: Zone = { Part = visual(center, radius, kind), Ends = os.clock() + seconds, Live = true }
	table.insert(open, zone)
	context.Services.FxService:Emit(looks[kind].Effect, center, Vector3.yAxis, radius, nil)
	task.spawn(function()
		local step = looks[kind].Tick
		while zone.Live and os.clock() < zone.Ends do
			debug.profilebegin("Sandbox Zones Tick")
			tick(context, center, radius, kind, amount, by)
			debug.profileend()
			task.wait(step)
		end
		close(zone)
	end)
end

function Zones.Clear()
	for _, zone in table.clone(open) do
		close(zone)
	end
end

return Zones
