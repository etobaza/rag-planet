--!strict

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnatomyRig = require(ReplicatedStorage.Sandbox.AnatomyRig)
local Innards = require(ReplicatedStorage.Sandbox.Innards)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Piece = Types.Piece

type Preset = {
	Shape: "Blob" | "Block" | "Ball" | "Cylinder" | "Wedge",
	Sizes: { Vector3 },
	Scale: { number },
	Material: Enum.Material,
	Color: Color3?,
	Goo: boolean?,
	Life: number,
	Fade: number,
	Group: "Gore" | "Debris" | "Casing",
	Transparency: number?,
	Reflect: number?,
	Density: number,
	Bounce: number,
}

local Pieces = {}
local idleLimit = 80
local groupName = "SandboxDebris"
local caps = { Gore = 60, Debris = 40, Casing = 24 }
local random = Random.new()

local presets: { [string]: Preset } = {
	Gib = {
		Shape = "Blob",
		Sizes = { Vector3.new(0.8, 0.7, 0.9), Vector3.new(0.9, 0.75, 0.7), Vector3.new(0.7, 0.8, 0.85) },
		Scale = { 0.9, 1.1 },
		Material = Enum.Material.SmoothPlastic,
		Goo = true,
		Life = 7,
		Fade = 0.35,
		Group = "Gore",
		Reflect = 0.12,
		Density = 0.6,
		Bounce = 0.05,
	},
	Bone = {
		Shape = "Block",
		Sizes = { Vector3.new(0.22, 0.22, 0.7), Vector3.new(0.3, 0.2, 0.42), Vector3.new(0.18, 0.18, 0.5) },
		Scale = { 0.8, 1.2 },
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(226, 220, 204),
		Life = 7,
		Fade = 0.35,
		Group = "Gore",
		Density = 0.8,
		Bounce = 0.2,
	},
	Flesh = {
		Shape = "Block",
		Sizes = { Vector3.new(0.55, 0.4, 0.45), Vector3.new(0.4, 0.45, 0.6), Vector3.new(0.5, 0.35, 0.35) },
		Scale = { 0.8, 1.25 },
		Material = Enum.Material.SmoothPlastic,
		Color = Sandbox.SkinColor,
		Life = 7,
		Fade = 0.25,
		Group = "Gore",
		Density = 0.7,
		Bounce = 0.1,
	},
	Wood = {
		Shape = "Block",
		Sizes = { Vector3.new(0.9, 0.15, 0.3), Vector3.new(0.6, 0.18, 0.18), Vector3.new(1.2, 0.12, 0.22) },
		Scale = { 0.7, 1.3 },
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(160, 118, 76),
		Life = 5,
		Fade = 0.35,
		Group = "Debris",
		Density = 0.5,
		Bounce = 0.3,
	},
	Brick = {
		Shape = "Block",
		Sizes = { Vector3.new(0.6, 0.3, 0.3), Vector3.new(0.4, 0.3, 0.3), Vector3.new(0.3, 0.25, 0.25) },
		Scale = { 0.8, 1.3 },
		Material = Enum.Material.Brick,
		Color = Color3.fromRGB(150, 98, 76),
		Life = 5,
		Fade = 0.35,
		Group = "Debris",
		Density = 1.5,
		Bounce = 0.15,
	},
	Metal = {
		Shape = "Block",
		Sizes = { Vector3.new(0.6, 0.06, 0.4), Vector3.new(0.4, 0.08, 0.3), Vector3.new(0.8, 0.05, 0.2) },
		Scale = { 0.7, 1.4 },
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(140, 142, 148),
		Life = 5,
		Fade = 0.35,
		Group = "Debris",
		Density = 2,
		Bounce = 0.35,
	},
	Ice = {
		Shape = "Wedge",
		Sizes = { Vector3.new(0.3, 0.5, 0.4), Vector3.new(0.25, 0.35, 0.3), Vector3.new(0.4, 0.6, 0.3) },
		Scale = { 0.7, 1.3 },
		Material = Enum.Material.Ice,
		Color = Color3.fromRGB(190, 225, 250),
		Life = 3.5,
		Fade = 0.35,
		Group = "Debris",
		Transparency = 0.2,
		Density = 0.9,
		Bounce = 0.2,
	},
	Glass = {
		Shape = "Wedge",
		Sizes = { Vector3.new(0.04, 0.4, 0.3), Vector3.new(0.04, 0.3, 0.45), Vector3.new(0.04, 0.5, 0.25) },
		Scale = { 0.7, 1.4 },
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(210, 235, 240),
		Life = 3.5,
		Fade = 0.35,
		Group = "Debris",
		Transparency = 0.45,
		Density = 2.4,
		Bounce = 0.2,
	},
	Concrete = {
		Shape = "Block",
		Sizes = { Vector3.new(0.5, 0.35, 0.4), Vector3.new(0.3, 0.3, 0.25), Vector3.new(0.6, 0.25, 0.35) },
		Scale = { 0.7, 1.4 },
		Material = Enum.Material.Concrete,
		Color = Color3.fromRGB(172, 170, 164),
		Life = 5,
		Fade = 0.35,
		Group = "Debris",
		Density = 2,
		Bounce = 0.1,
	},
	Stone = {
		Shape = "Wedge",
		Sizes = { Vector3.new(0.5, 0.35, 0.45), Vector3.new(0.35, 0.3, 0.3), Vector3.new(0.45, 0.4, 0.3) },
		Scale = { 0.7, 1.4 },
		Material = Enum.Material.Slate,
		Color = Color3.fromRGB(128, 126, 122),
		Life = 5,
		Fade = 0.35,
		Group = "Debris",
		Density = 2.4,
		Bounce = 0.1,
	},
	Plastic = {
		Shape = "Block",
		Sizes = { Vector3.new(0.5, 0.08, 0.4), Vector3.new(0.3, 0.1, 0.3), Vector3.new(0.6, 0.06, 0.25) },
		Scale = { 0.7, 1.3 },
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(222, 222, 214),
		Life = 5,
		Fade = 0.35,
		Group = "Debris",
		Density = 0.7,
		Bounce = 0.4,
	},
	Rubber = {
		Shape = "Block",
		Sizes = { Vector3.new(0.4, 0.15, 0.4), Vector3.new(0.3, 0.2, 0.3), Vector3.new(0.5, 0.12, 0.25) },
		Scale = { 0.7, 1.3 },
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(42, 42, 44),
		Life = 5,
		Fade = 0.35,
		Group = "Debris",
		Density = 1.1,
		Bounce = 0.7,
	},
	Clod = {
		Shape = "Blob",
		Sizes = { Vector3.new(0.45, 0.35, 0.4), Vector3.new(0.35, 0.3, 0.3), Vector3.new(0.5, 0.3, 0.45) },
		Scale = { 0.7, 1.3 },
		Material = Enum.Material.Ground,
		Color = Color3.fromRGB(96, 74, 52),
		Life = 3,
		Fade = 0.35,
		Group = "Debris",
		Density = 1.4,
		Bounce = 0.05,
	},
	Hull = {
		Shape = "Block",
		Sizes = { Vector3.new(1.6, 0.4, 1), Vector3.new(1.6, 0.4, 1.4), Vector3.new(1.6, 0.4, 1.8) },
		Scale = { 1, 1 },
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(140, 146, 154),
		Life = 6,
		Fade = 0.4,
		Group = "Debris",
		Density = 2,
		Bounce = 0.35,
	},
	Casing = {
		Shape = "Cylinder",
		Sizes = { Vector3.new(0.3, 0.09, 0.09) },
		Scale = { 1, 1 },
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(196, 158, 84),
		Life = 1.4,
		Fade = 0.2,
		Group = "Casing",
		Density = 3,
		Bounce = 0.5,
	},
	Shell = {
		Shape = "Cylinder",
		Sizes = { Vector3.new(0.42, 0.16, 0.16) },
		Scale = { 1, 1 },
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(64, 112, 70),
		Life = 1.4,
		Fade = 0.2,
		Group = "Casing",
		Density = 1,
		Bounce = 0.45,
	},
}

for _, preset in presets do
	table.freeze(preset)
end

Pieces.Presets = table.freeze(presets)

function Pieces.New(): Types.Pieces
	return { Live = { Gore = {}, Debris = {}, Casing = {} }, Idle = {}, Kind = {}, Group = nil }
end

local function make(state: Types.Pieces, name: string, preset: Preset): BasePart
	local part: BasePart
	if preset.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		if preset.Shape == "Ball" then
			block.Shape = Enum.PartType.Ball
		elseif preset.Shape == "Cylinder" then
			block.Shape = Enum.PartType.Cylinder
		elseif preset.Shape == "Blob" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = block
		end
		part = block
	end
	part.Name = name
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = preset.Material
	part.Reflectance = preset.Reflect or 0
	part.Transparency = preset.Transparency or 0
	part.CustomPhysicalProperties = PhysicalProperties.new(preset.Density, 0.8, preset.Bounce, 1, 1)
	if state.Group == nil then
		state.Group = PhysicsService:IsCollisionGroupRegistered(groupName)
	end
	if state.Group then
		part.CollisionGroup = groupName
	end
	state.Kind[part] = name
	return part
end

local function park(state: Types.Pieces, piece: Piece)
	local part = piece.Part
	part.Anchored = true
	part.Parent = nil
	local name = state.Kind[part]
	local idle = state.Idle[name]
	if not idle then
		idle = {}
		state.Idle[name] = idle
	end
	if #idle < idleLimit then
		table.insert(idle, part)
	else
		state.Kind[part] = nil
		part:Destroy()
	end
end

function Pieces.Spawn(
	context: Context,
	name: string,
	position: Vector3,
	velocity: Vector3,
	spin: number,
	color: Color3?
): boolean
	local preset = presets[name]
	local state = context.Pieces
	local live = state.Live[preset.Group]
	local cap = caps[preset.Group]
	if context.Settings.Low then
		cap //= 2
	end
	if #live >= cap then
		local oldest = live[1]
		if preset.Group == "Debris" and context.Now - oldest.Born < 1 then
			return false
		end
		table.remove(live, 1)
		park(state, oldest)
	end
	local idle = state.Idle[name]
	local part = (idle and table.remove(idle)) or make(state, name, preset)
	local size = preset.Sizes[random:NextInteger(1, #preset.Sizes)]
		* random:NextNumber(preset.Scale[1], preset.Scale[2])
	part.Size = size
	part.Color = color or (if preset.Goo then context.Settings.Goo else preset.Color or Color3.new(1, 1, 1))
	part.Transparency = preset.Transparency or 0
	part.CFrame = CFrame.new(position)
		* CFrame.Angles(random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), random:NextNumber(0, 6.28))
	part.Anchored = false
	part.Parent = context.Folder
	part.AssemblyLinearVelocity = velocity
	part.AssemblyAngularVelocity = random:NextUnitVector() * spin
	local piece: Piece = {
		Part = part,
		Born = context.Now,
		Life = preset.Life * random:NextNumber(0.9, 1.1),
		Fade = preset.Fade,
		Group = preset.Group,
		Fading = false,
		Base = part.Transparency,
	}
	table.insert(live, piece)
	return true
end

local function shard(state: Types.Pieces, name: string): BasePart
	local idle = state.Idle[name]
	local ready = idle and table.remove(idle)
	if ready then
		return ready
	end
	local store = ReplicatedStorage:FindFirstChild("Anatomy")
	local source = store and store:FindFirstChild(name)
	local part: BasePart
	if source and source:IsA("BasePart") then
		part = source:Clone()
	else
		part = Instance.new("WedgePart")
	end
	part.Name = name
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = false
	part.Material = Enum.Material.SmoothPlastic
	part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.8, 0.1, 1, 1)
	if state.Group == nil then
		state.Group = PhysicsService:IsCollisionGroupRegistered(groupName)
	end
	if state.Group then
		part.CollisionGroup = groupName
	end
	state.Kind[part] = name
	return part
end

function Pieces.Shatter(context: Context, frame: CFrame, size: Vector3, color: Color3, push: Vector3)
	local state = context.Pieces
	local live = state.Live.Gore
	local store = ReplicatedStorage:FindFirstChild("Anatomy")
	for _, name in Innards.Shards do
		local rig = AnatomyRig[name]
		while #live >= caps.Gore do
			park(state, table.remove(live, 1) :: Piece)
		end
		local part = shard(state, name)
		local source = store and store:FindFirstChild(name)
		local turn = if source and source:IsA("BasePart") then source.CFrame.Rotation else CFrame.identity
		local center = rig.Center * size
		part.Size = rig.Size * size
		part.Color = color
		part.Transparency = 0
		part.CFrame = frame * CFrame.new(center) * turn
		part.Anchored = false
		part.CanCollide = true
		part.Parent = context.Folder
		local out = frame:VectorToWorldSpace(if center.Magnitude > 0.01 then center.Unit else Vector3.yAxis)
		part.AssemblyLinearVelocity = out * random:NextNumber(9, 18)
			+ push
			+ Vector3.yAxis * random:NextNumber(4, 12)
		part.AssemblyAngularVelocity = random:NextUnitVector() * random:NextNumber(4, 10)
		table.insert(live, {
			Part = part,
			Born = context.Now,
			Life = 7 * random:NextNumber(0.9, 1.1),
			Fade = 0.3,
			Group = "Gore",
			Fading = false,
			Base = 0,
		})
	end
end

function Pieces.Burst(
	context: Context,
	name: string,
	position: Vector3,
	direction: Vector3,
	count: number,
	speed: number,
	spread: number,
	color: Color3?
): number
	local spawned = 0
	local total = if context.Settings.Low then math.ceil(count / 2) else count
	local up = if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis
	for _ = 1, total do
		local aim = (up + random:NextUnitVector() * spread).Unit
		local launch = aim * speed * random:NextNumber(0.45, 1)
		local offset = random:NextUnitVector() * 0.3
		if Pieces.Spawn(context, name, position + offset, launch, 14, color) then
			spawned += 1
		end
	end
	return spawned
end

function Pieces.Recolor(context: Context)
	for _, piece in context.Pieces.Live.Gore do
		if presets[context.Pieces.Kind[piece.Part]].Goo then
			piece.Part.Color = context.Settings.Goo
		end
	end
end

function Pieces.Step(context: Context)
	local state = context.Pieces
	local now = context.Now
	for _, live in state.Live do
		for index = #live, 1, -1 do
			local piece = live[index]
			local age = now - piece.Born
			if age < piece.Life then
				continue
			end
			local alpha = (age - piece.Life) / piece.Fade
			if alpha >= 1 then
				table.remove(live, index)
				park(state, piece)
			else
				piece.Part.Transparency = piece.Base + (1 - piece.Base) * alpha
			end
		end
	end
end

function Pieces.Clear(context: Context)
	local state = context.Pieces
	for part in state.Kind do
		part:Destroy()
	end
	table.clear(state.Kind)
	table.clear(state.Idle)
	for _, live in state.Live do
		table.clear(live)
	end
end

function Pieces.Reset(context: Context)
	local state = context.Pieces
	for _, live in state.Live do
		for _, piece in live do
			park(state, piece)
		end
		table.clear(live)
	end
end

return table.freeze(Pieces)
