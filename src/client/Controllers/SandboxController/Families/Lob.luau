--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ballistics = require(ReplicatedStorage.Sandbox.Ballistics)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Strike = require(script.Parent.Strike)
local Types = require(script.Parent.Parent.Types)

local Lob = {}
local count = 24
local pale = Color3.fromRGB(236, 240, 246)
local dots: { BasePart } = {}
local frames: { CFrame } = table.create(count + 1, CFrame.identity)
local moved: { BasePart } = {}
local ring: BasePart? = nil
local folder: Folder? = nil
local shown = false
local lastAim = Vector3.zero
local lastOrigin = Vector3.zero
local lastAt = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.CollisionGroup = Ragdoll.HitGroup
local hidden: { [Model]: number } = {}

local function holder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "ArcPreview"
	made.Parent = workspace.CurrentCamera
	folder = made
	return made
end

local function build()
	if #dots > 0 then
		return
	end
	for index = 1, count do
		local dot = Instance.new("Part")
		dot.Anchored, dot.CanCollide, dot.CanQuery, dot.CanTouch = true, false, false, false
		dot.CastShadow = false
		dot.Material = Enum.Material.Neon
		dot.Color = pale
		dot.Size = Vector3.new(0.09, 0.09, 0.5)
		dot.Transparency = 0.85 - 0.45 * index / count
		dots[index] = dot
	end
	local made = Instance.new("Part")
	made.Shape = Enum.PartType.Cylinder
	made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
	made.CastShadow = false
	made.Material = Enum.Material.Neon
	made.Color = pale
	made.Transparency = 0.7
	ring = made
end

function Lob.Hide()
	if not shown then
		return
	end
	shown = false
	for _, dot in dots do
		dot.Parent = nil
	end
	if ring then
		ring.Parent = nil
	end
end

local function filter(context: Types.Context)
	local character = context.Character()
	params.FilterDescendantsInstances = if character then { character, holder() } else { holder() }
end

function Lob.Target(context: Types.Context, tool: Tools.Tool): Vector3
	local eye, aim = context.Aim()
	local root = Strike.Root(context)
	local anchor = if root then root.Position else eye
	local along = math.max(0, (anchor - eye):Dot(aim))
	local start = eye + aim * along
	local hit = workspace:Raycast(start, aim * tool.Range, params)
	return if hit then hit.Position else start + aim * tool.Range
end

function Lob.Solve(tool: Tools.Tool, origin: Vector3, goal: Vector3): (Vector3, number)
	local gravity = Ballistics.Fall(tool.Key)
	local offset = goal - origin
	local flight = Combat.Flight(offset.Magnitude, tool.Speed, tool.Lob, tool.Range)
	local velocity = offset / flight + Vector3.new(0, 0.5 * gravity * flight, 0)
	local limit = Combat.LaunchLimit(tool.Speed, tool.Lob, tool.Range, gravity)
	if velocity.Magnitude > limit then
		velocity = velocity.Unit * limit
	end
	return velocity, limit
end

local function draw(tool: Tools.Tool, origin: Vector3, velocity: Vector3)
	build()
	local parent = holder()
	local flight = Combat.Flight(tool.Range, tool.Speed, tool.Lob, tool.Range) * 1.4
	local step = flight / count
	local previous = origin
	local landed: RaycastResult? = nil
	local used = 0
	table.clear(moved)
	for index = 1, count do
		local point = Ballistics.At(origin, velocity, step * index, tool.Key)
		local hit = workspace:Raycast(previous, point - previous, params)
		if hit then
			point = hit.Position
			landed = hit
		end
		local length = (point - previous).Magnitude
		if length > 0.05 then
			local dot = dots[index]
			dot.Size = Vector3.new(0.09, 0.09, math.max(0.1, length * 0.55))
			used += 1
			moved[used] = dot
			frames[used] = CFrame.lookAt((previous + point) * 0.5, point)
			if dot.Parent ~= parent then
				dot.Parent = parent
			end
		end
		previous = point
		if landed then
			for rest = index + 1, count do
				dots[rest].Parent = nil
			end
			break
		end
	end
	for index = used + 1, #frames do
		frames[index] = nil
	end
	if used > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local disc = ring :: BasePart
	if landed then
		local radius = math.max(tool.Radius, 1.2)
		disc.Size = Vector3.new(0.06, radius * 2, radius * 2)
		local normal = landed.Normal
		disc.CFrame = CFrame.lookAt(landed.Position + normal * 0.05, landed.Position + normal * 2)
			* CFrame.Angles(0, math.rad(90), 0)
		disc.Parent = parent
	else
		disc.Parent = nil
	end
	shown = true
end

function Lob.Preview(context: Types.Context, tool: Tools.Tool, origin: Vector3)
	debug.profilebegin("Sandbox Lob preview")
	filter(context)
	local _, aim = context.Aim()
	local now = os.clock()
	local moving = (aim - lastAim).Magnitude > 0.002 or (origin - lastOrigin).Magnitude > 0.2
	if shown and not moving and now - lastAt < 0.1 then
		debug.profileend()
		return
	end
	lastAim, lastOrigin, lastAt = aim, origin, now
	local velocity = Lob.Solve(tool, origin, Lob.Target(context, tool))
	draw(tool, origin, velocity)
	debug.profileend()
end

function Lob.Origin(context: Types.Context): Vector3
	local character = context.Character()
	local hand = character and character:FindFirstChild("RightHand")
	if hand and hand:IsA("BasePart") then
		return hand.Position + Vector3.new(0, 0.6, 0)
	end
	local root = Strike.Root(context)
	return if root then root.Position + Vector3.new(0, 1.5, 0) else context.Muzzle()
end

function Lob.Throw(context: Types.Context, tool: Tools.Tool, extra: number, speedScale: number): Vector3?
	filter(context)
	local origin = Lob.Origin(context)
	local velocity, limit = Lob.Solve(tool, origin, Lob.Target(context, tool))
	velocity *= speedScale
	if limit <= 0 or velocity.Magnitude < 0.1 then
		return nil
	end
	Packets.ToolFire:Fire(
		tool.Id,
		origin,
		velocity.Unit,
		Combat.Pack(velocity.Magnitude / limit, extra, false)
	)
	local fx = Strike.Fx(context)
	if fx and tool.Key ~= "Boomerang" then
		fx:Projectile(tool.Key, origin, velocity)
	end
	Strike.Act(context, "Throw")
	Strike.Sound(context, "Hit/Throw", origin, 0.6, 1.1 - 0.03 * tool.Weight)
	context.Feedback.Kick(-0.25)
	local held = Strike.Held(context)
	if held then
		hidden[held] = os.clock() + tool.Cooldown
		for _, item in held:GetDescendants() do
			if item:IsA("BasePart") then
				item.LocalTransparencyModifier = 1
			end
		end
	end
	Lob.Hide()
	return velocity
end

function Lob.Alt(context: Types.Context, tool: Tools.Tool)
	local root = Strike.Root(context)
	if not root then
		return
	end
	local _, aim = context.Aim()
	Packets.ToolFire:Fire(tool.Id, root.Position, aim, Combat.Pack(0, 0, true))
end

function Lob.Reveal()
	if next(hidden) == nil then
		return
	end
	local now = os.clock()
	for held, ends in hidden do
		if now >= ends or held.Parent == nil then
			hidden[held] = nil
			for _, item in held:GetDescendants() do
				if item:IsA("BasePart") then
					item.LocalTransparencyModifier = 0
				end
			end
		end
	end
end

return Lob
