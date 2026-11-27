--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserGameSettings = UserSettings():GetService("UserGameSettings")
local Images = require(ReplicatedStorage.Assets.Images)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)

export type Preset =
	"Smoke"
	| "Fire"
	| "Sparks"
	| "Dust"
	| "Debris"
	| "Embers"
	| "Splash"
	| "Confetti"
	| "Ring"
	| "Frost"
	| "Goo"
	| "Glow"
	| "Shell"
	| "Swarm"

local Kit = {}

local far = CFrame.new(0, -20000, 0)
local folder: Folder? = nil
local partPools: { [string]: { BasePart } } = {}
local emitterPools: { [string]: { ParticleEmitter } } = {}
local bursts: { [string]: ParticleEmitter } = {}
local burstHolder: Attachment? = nil
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local lowFx: boolean? = nil
local trauma = 0
local punch = 0
local services: { [string]: any } = {}

local function root(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local made = Instance.new("Folder")
	made.Name = "EventFx"
	made.Parent = workspace
	folder = made
	return made
end

function Kit.Bind(registry: { [string]: any })
	services = registry
end

function Kit.Service(name: string): any
	return services[name]
end

function Kit.SetLow(on: boolean?)
	lowFx = on
end

function Kit.Low(): boolean
	if lowFx ~= nil then
		return lowFx
	end
	local level = UserGameSettings.SavedQualityLevel.Value
	return level > 0 and level <= 3
end

function Kit.Scale(): number
	return if Kit.Low() then 0.5 else 1
end

function Kit.Count(full: number): number
	return math.max(1, math.round(full * Kit.Scale()))
end

local function shapeOf(shape: string): Enum.PartType
	if shape == "Ball" then
		return Enum.PartType.Ball
	elseif shape == "Cylinder" then
		return Enum.PartType.Cylinder
	elseif shape == "Wedge" then
		return Enum.PartType.Wedge
	end
	return Enum.PartType.Block
end

local function makePart(shape: string): BasePart
	local part = Instance.new("Part")
	part.Shape = shapeOf(shape)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Locked = true
	return part
end

function Kit.Part(shape: string, size: Vector3, color: Color3, material: Enum.Material?): BasePart
	local pool = partPools[shape]
	local part = pool and table.remove(pool) or makePart(shape)
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = 0
	part.Reflectance = 0
	part.CastShadow = false
	part.CFrame = far
	part.Parent = root()
	return part
end

function Kit.Free(part: BasePart?)
	if not part then
		return
	end
	part.Parent = nil
	local shape = if part:IsA("Part") then part.Shape.Name else "Block"
	local pool = partPools[shape]
	if not pool then
		pool = {}
		partPools[shape] = pool
	end
	for _, child in part:GetChildren() do
		child.Parent = nil
	end
	if #pool < 160 then
		table.insert(pool, part)
	else
		part:Destroy()
	end
end

function Kit.FreeAll(parts: { BasePart })
	for _, part in parts do
		Kit.Free(part)
	end
	table.clear(parts)
end

function Kit.Move(part: BasePart, cframe: CFrame)
	local count = #moveParts + 1
	moveParts[count] = part
	moveFrames[count] = cframe
end

function Kit.Flush()
	if #moveParts == 0 then
		return
	end
	debug.profilebegin("Sandbox Events Move")
	workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(moveParts)
	table.clear(moveFrames)
	debug.profileend()
end

local function sequence(values: { number }): NumberSequence
	local points = table.create(#values)
	for index, value in values do
		points[index] = NumberSequenceKeypoint.new((index - 1) / math.max(#values - 1, 1), value)
	end
	return NumberSequence.new(points)
end

local presets: { [string]: (ParticleEmitter) -> () } = {
	Smoke = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.SmokeRoll)
		emitter.Color = ColorSequence.new(Color3.fromRGB(70, 66, 64), Color3.fromRGB(150, 146, 140))
		emitter.Size = sequence({ 4, 10, 16 })
		emitter.Transparency = sequence({ 0.35, 0.55, 1 })
		emitter.Lifetime = NumberRange.new(2.5, 4)
		emitter.Speed = NumberRange.new(6, 14)
		emitter.Drag = 1.5
		emitter.RotSpeed = NumberRange.new(-30, 30)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Acceleration = Vector3.new(0, 4, 0)
	end,
	Fire = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.Fireball, -1)
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 92, 30))
		emitter.LightEmission = 0.9
		emitter.Size = sequence({ 3, 6, 1 })
		emitter.Transparency = sequence({ 0.1, 0.3, 1 })
		emitter.Lifetime = NumberRange.new(0.5, 0.9)
		emitter.Speed = NumberRange.new(4, 10)
		emitter.RotSpeed = NumberRange.new(-90, 90)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Acceleration = Vector3.new(0, 14, 0)
	end,
	Sparks = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.Sparks)
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 240, 200))
		emitter.LightEmission = 1
		emitter.Size = sequence({ 0.5, 0.2 })
		emitter.Lifetime = NumberRange.new(0.4, 0.9)
		emitter.Speed = NumberRange.new(30, 70)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Drag = 2
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	end,
	Dust = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.DustPuffs)
		emitter.Color = ColorSequence.new(Color3.fromRGB(176, 160, 136))
		emitter.Size = sequence({ 3, 9 })
		emitter.Transparency = sequence({ 0.4, 1 })
		emitter.Lifetime = NumberRange.new(1.2, 2.2)
		emitter.Speed = NumberRange.new(10, 26)
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.Drag = 3
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Acceleration = Vector3.new(0, 2, 0)
	end,
	Debris = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.Debris)
		emitter.Color = ColorSequence.new(Color3.fromRGB(90, 80, 72))
		emitter.Size = sequence({ 1.2, 0.8 })
		emitter.Lifetime = NumberRange.new(1.2, 2)
		emitter.Speed = NumberRange.new(30, 60)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.RotSpeed = NumberRange.new(-300, 300)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Acceleration = Vector3.new(0, -60, 0)
	end,
	Embers = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.Sparks)
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 170, 70), Color3.fromRGB(255, 80, 20))
		emitter.LightEmission = 1
		emitter.Size = sequence({ 0.35, 0.1 })
		emitter.Lifetime = NumberRange.new(2, 4)
		emitter.Speed = NumberRange.new(4, 10)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, 6, 0)
	end,
	Splash = function(emitter)
		ParticleTexture.Apply(emitter, Images.Water.Foam)
		emitter.Color = ColorSequence.new(Color3.fromRGB(225, 240, 245))
		emitter.Size = sequence({ 2, 6 })
		emitter.Transparency = sequence({ 0.2, 1 })
		emitter.Lifetime = NumberRange.new(0.6, 1.2)
		emitter.Speed = NumberRange.new(20, 40)
		emitter.SpreadAngle = Vector2.new(35, 35)
		emitter.Acceleration = Vector3.new(0, -60, 0)
		emitter.Rotation = NumberRange.new(0, 360)
	end,
	Confetti = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.Paper, 11)
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 120)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 80)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(90, 200, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 255, 140)),
		})
		emitter.Size = sequence({ 0.6, 0.5 })
		emitter.Lifetime = NumberRange.new(2, 3.5)
		emitter.Speed = NumberRange.new(20, 40)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.RotSpeed = NumberRange.new(-400, 400)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Drag = 1.5
		emitter.Acceleration = Vector3.new(0, -14, 0)
	end,
	Ring = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.ShockRing)
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 240, 220))
		emitter.LightEmission = 0.4
		emitter.Size = sequence({ 2, 40 })
		emitter.Transparency = sequence({ 0.1, 1 })
		emitter.Lifetime = NumberRange.new(0.6, 0.6)
		emitter.Speed = NumberRange.new(0.01, 0.01)
		emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		emitter.EmissionDirection = Enum.NormalId.Top
	end,
	Frost = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.GlassShards)
		emitter.Color = ColorSequence.new(Color3.fromRGB(210, 240, 255))
		emitter.LightEmission = 0.3
		emitter.Size = sequence({ 0.8, 0.3 })
		emitter.Lifetime = NumberRange.new(0.8, 1.6)
		emitter.Speed = NumberRange.new(12, 30)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.RotSpeed = NumberRange.new(-200, 200)
		emitter.Acceleration = Vector3.new(0, -40, 0)
	end,
	Goo = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.DustPuffs)
		emitter.Color = ColorSequence.new(Color3.fromRGB(122, 38, 196), Color3.fromRGB(70, 18, 120))
		emitter.Size = sequence({ 1.5, 3 })
		emitter.Transparency = sequence({ 0.1, 1 })
		emitter.Lifetime = NumberRange.new(0.6, 1.2)
		emitter.Speed = NumberRange.new(10, 24)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Acceleration = Vector3.new(0, -50, 0)
	end,
	Shell = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.Sparks)
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 240, 210))
		emitter.LightEmission = 1
		emitter.Size = sequence({ 1.6, 1.1, 0.2 })
		emitter.Transparency = sequence({ 0, 0.2, 1 })
		emitter.Lifetime = NumberRange.new(1.5, 2.3)
		emitter.Speed = NumberRange.new(42, 58)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Drag = 1.6
		emitter.Acceleration = Vector3.new(0, -12, 0)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	end,
	Swarm = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.Flare)
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 206, 40)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(40, 30, 20)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 206, 40)),
		})
		emitter.Size = sequence({ 0.3, 0.3 })
		emitter.Lifetime = NumberRange.new(0.5, 0.8)
		emitter.Speed = NumberRange.new(4, 9)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Shape = Enum.ParticleEmitterShape.Sphere
		emitter.LockedToPart = true
	end,
	Glow = function(emitter)
		ParticleTexture.Apply(emitter, Images.Effects.Flare)
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 236, 200))
		emitter.LightEmission = 1
		emitter.Size = sequence({ 6, 14 })
		emitter.Transparency = sequence({ 0, 1 })
		emitter.Lifetime = NumberRange.new(0.35, 0.5)
		emitter.Speed = NumberRange.new(0, 0)
	end,
}

function Kit.Configure(emitter: ParticleEmitter, preset: Preset)
	presets[preset](emitter)
end

local function holder(): Attachment
	local current = burstHolder
	if current and current.Parent then
		return current
	end
	local made = Instance.new("Attachment")
	made.Name = "EventBursts"
	made.Parent = workspace.Terrain
	burstHolder = made
	return made
end

function Kit.Burst(preset: Preset, position: Vector3, count: number, tint: Color3?, scale: number?)
	local key = preset .. (if tint then tint:ToHex() else "") .. (if scale then tostring(scale) else "")
	local emitter = bursts[key]
	if not emitter or not emitter.Parent then
		local made = Instance.new("ParticleEmitter")
		made.Enabled = false
		made.Rate = 0
		presets[preset](made)
		if tint then
			made.Color = ColorSequence.new(tint)
		end
		if scale then
			local points = {}
			for index, point in made.Size.Keypoints do
				points[index] = NumberSequenceKeypoint.new(point.Time, point.Value * scale)
			end
			made.Size = NumberSequence.new(points)
			made.Speed = NumberRange.new(made.Speed.Min * math.sqrt(scale), made.Speed.Max * math.sqrt(scale))
		end
		made.Parent = holder()
		bursts[key] = made
		emitter = made
	end
	holder().WorldPosition = position
	emitter:Emit(Kit.Count(count))
end

function Kit.Emitter(preset: Preset, parent: Instance, rate: number): ParticleEmitter
	local pool = emitterPools[preset]
	local emitter = pool and table.remove(pool)
	if not emitter then
		local made = Instance.new("ParticleEmitter")
		presets[preset](made)
		made:SetAttribute("Preset", preset)
		emitter = made
	end
	local ready = emitter :: ParticleEmitter
	ready.Rate = rate * Kit.Scale()
	ready.Enabled = true
	ready.Parent = parent
	return ready
end

function Kit.Release(emitter: ParticleEmitter?)
	if not emitter then
		return
	end
	local preset = emitter:GetAttribute("Preset")
	emitter.Enabled = false
	emitter:Clear()
	emitter.Parent = nil
	if type(preset) ~= "string" then
		emitter:Destroy()
		return
	end
	emitter.LockedToPart = false
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.zero
	emitter.Orientation = Enum.ParticleOrientation.FacingCamera
	emitter.LightEmission = 0
	emitter.Drag = 0
	presets[preset](emitter)
	local pool = emitterPools[preset]
	if not pool then
		pool = {}
		emitterPools[preset] = pool
	end
	if #pool < 24 then
		table.insert(pool, emitter)
	else
		emitter:Destroy()
	end
end

function Kit.Anchor(size: Vector3?): BasePart
	local part = Kit.Part("Block", size or Vector3.one, Color3.new(1, 1, 1))
	part.Transparency = 1
	return part
end

function Kit.Play(key: string, at: (BasePart | Vector3)?, volume: number?, pitch: number?): Sound?
	local audio = services.AudioController
	if not audio then
		return nil
	end
	return audio:Play(key, at, volume or 1, pitch or 1)
end

function Kit.Loop(key: string, at: (BasePart | Vector3)?, volume: number?, pitch: number?): () -> ()
	local audio = services.AudioController
	if not audio then
		return function() end
	end
	return audio:Loop(key, at, volume, pitch)
end

function Kit.Camera(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

function Kit.Shake(amount: number)
	trauma = math.min(1.2, trauma + amount)
end

function Kit.ShakeAt(position: Vector3, amount: number, reach: number)
	local distance = (Kit.Camera() - position).Magnitude
	if distance < reach then
		Kit.Shake(amount * (1 - distance / reach) ^ 1.4)
	end
end

function Kit.Punch(degrees: number)
	punch = math.max(punch, degrees)
end

function Kit.Trauma(): (number, number)
	return trauma, punch
end

function Kit.Settle(dt: number)
	trauma = math.max(0, trauma - dt * 1.1)
	punch = math.max(0, punch - dt * 14)
end

type Fading = { Part: BasePart, Born: number, Life: number, From: number, Grow: Vector3? }

local fading: { Fading } = {}

function Kit.Temp(part: BasePart, life: number, grow: Vector3?)
	table.insert(
		fading,
		{ Part = part, Born = os.clock(), Life = life, From = part.Transparency, Grow = grow }
	)
end

function Kit.Bolt(from: Vector3, to: Vector3, life: number, color: Color3?, width: number?)
	local segments = if Kit.Low() then 5 else 9
	local span = to - from
	local side = span:Cross(Vector3.xAxis)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.zAxis
	local other = span.Unit:Cross(side)
	local jag = span.Magnitude * 0.06
	local previous = from
	for index = 1, segments do
		local along = from + span * (index / segments)
		local point = if index == segments
			then to
			else along + side * (math.random() - 0.5) * jag * 2 + other * (math.random() - 0.5) * jag * 2
		local length = (point - previous).Magnitude
		local part = Kit.Part(
			"Block",
			Vector3.new(width or 0.9, width or 0.9, length),
			color or Color3.fromRGB(214, 226, 255),
			Enum.Material.Neon
		)
		part.CFrame = CFrame.lookAt((previous + point) / 2, point)
		Kit.Temp(part, life)
		previous = point
	end
end

function Kit.Step(dt: number)
	if #fading == 0 then
		return
	end
	debug.profilebegin("Sandbox Events Fade")
	local now = os.clock()
	for index = #fading, 1, -1 do
		local item = fading[index]
		local age = (now - item.Born) / item.Life
		if age >= 1 or not item.Part.Parent then
			Kit.Free(item.Part)
			fading[index] = fading[#fading]
			fading[#fading] = nil
		else
			item.Part.Transparency = item.From + (1 - item.From) * age * age
			if item.Grow then
				item.Part.Size += item.Grow * dt
			end
		end
	end
	debug.profileend()
end

function Kit.Busy(): boolean
	return #fading > 0 or trauma > 0 or punch > 0
end

function Kit.Clear()
	for _, pool in partPools do
		for _, part in pool do
			part:Destroy()
		end
	end
	table.clear(partPools)
	for _, pool in emitterPools do
		for _, emitter in pool do
			emitter:Destroy()
		end
	end
	table.clear(emitterPools)
	table.clear(bursts)
	if burstHolder then
		burstHolder:Destroy()
		burstHolder = nil
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(moveParts)
	table.clear(moveFrames)
	table.clear(fading)
	trauma, punch = 0, 0
end

return Kit
