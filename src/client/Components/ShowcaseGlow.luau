--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)

export type Glow = {
	Root: BasePart,
	Pillar: Beam,
	Emitters: { ParticleEmitter },
	Near: boolean,
}

local ShowcaseGlow = {}
local settings = Sandbox.Showcase
local white = Color3.new(1, 1, 1)
local volume = Vector3.new(5, 6, 5)
local pillarHeight = 12
local leaveSlack = 15
local checkSeconds = 0.5
local live: { [Glow]: true } = {}
local watching = false

local function curve(points: { number }): NumberSequence
	local keypoints = {}
	for index = 1, #points, 2 do
		table.insert(keypoints, NumberSequenceKeypoint.new(points[index], points[index + 1]))
	end
	return NumberSequence.new(keypoints)
end

local function holder(top: Vector3): Part
	local root = Instance.new("Part")
	root.Name = "ShowcaseGlow"
	root.Size = volume
	root.CFrame = CFrame.new(top + Vector3.new(0, volume.Y / 2, 0))
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Transparency = 1
	return root
end

local function attachment(root: BasePart, name: string, height: number): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	made.Position = Vector3.new(0, height - volume.Y / 2, 0)
	made.Parent = root
	return made
end

local function pillar(root: BasePart, tint: Color3): Beam
	local beam = Instance.new("Beam")
	beam.Name = "Pillar"
	beam.Attachment0 = attachment(root, "PillarBase", 0.05)
	beam.Attachment1 = attachment(root, "PillarPeak", pillarHeight)
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Width0, beam.Width1 = 3.4, 2.4
	beam.Texture = Images.Flight.Vapor
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 7
	beam.TextureSpeed = 0.3
	beam.Color = ColorSequence.new(tint)
	beam.Transparency = curve({ 0, 1, 0.08, 0.5, 0.4, 0.62, 1, 1 })
	beam.LightEmission = 0.6
	beam.LightInfluence = 0
	beam.Brightness = 1.5
	beam.ZOffset = -2.6
	beam.Enabled = false
	beam.Parent = root
	return beam
end

local function emitter(parent: Instance, name: string, texture: string, play: number?): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	ParticleTexture.Apply(made, texture, play)
	made.LightInfluence = 0
	made.Enabled = false
	made.Parent = parent
	return made
end

local function twinkles(root: BasePart, tint: Color3): ParticleEmitter
	local made = emitter(root, "Twinkles", Images.Effects.Sparkle, 6)
	made.Color = ColorSequence.new(tint:Lerp(white, 0.5))
	made.LightEmission = 1
	made.Brightness = 2
	made.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0.9, 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	made.Lifetime = NumberRange.new(0.6, 1.1)
	made.Rate = 4
	made.Speed = NumberRange.new(0)
	made.Rotation = NumberRange.new(-20, 20)
	made.RotSpeed = NumberRange.new(-40, 40)
	made.ZOffset = 1
	return made
end

local function motes(root: BasePart, tint: Color3): ParticleEmitter
	local made = emitter(root, "Motes", Images.Effects.Sparkle)
	made.Color = ColorSequence.new(tint:Lerp(white, 0.25))
	made.LightEmission = 1
	made.Size = curve({ 0, 0.1, 0.4, 0.32, 1, 0.08 })
	made.Transparency = curve({ 0, 1, 0.25, 0.15, 0.7, 0.3, 1, 1 })
	made.Lifetime = NumberRange.new(2.5, 3.5)
	made.Rate = 3
	made.Speed = NumberRange.new(0.5, 1.1)
	made.SpreadAngle = Vector2.new(12, 12)
	made.Acceleration = Vector3.new(0, 0.35, 0)
	made.EmissionDirection = Enum.NormalId.Top
	return made
end

local function ring(root: BasePart, tint: Color3): ParticleEmitter
	local made = emitter(attachment(root, "Ring", 0.12), "Ring", Images.Effects.ShockRing)
	made.Color = ColorSequence.new(tint:Lerp(white, 0.3))
	made.LightEmission = 0.6
	made.Brightness = 1.5
	made.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	made.EmissionDirection = Enum.NormalId.Top
	made.Speed = NumberRange.new(0.01)
	made.Size = curve({ 0, 2.2, 0.5, 4.6, 1, 5.6 })
	made.Transparency = curve({ 0, 1, 0.2, 0.45, 1, 1 })
	made.Lifetime = NumberRange.new(1.8)
	made.Rate = 0.55
	made.Rotation = NumberRange.new(0, 360)
	made.RotSpeed = NumberRange.new(-15, 15)
	return made
end

local function set(glow: Glow, isNear: boolean)
	if glow.Near == isNear then
		return
	end
	glow.Near = isNear
	glow.Pillar.Enabled = isNear
	for _, made in glow.Emitters do
		made.Enabled = isNear
	end
end

local function near(glow: Glow, eye: Vector3): boolean
	local reach = if glow.Near then settings.Reach + leaveSlack else settings.Reach
	return (glow.Root.Position - eye).Magnitude <= reach
end

local function sweep()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for glow in live do
		set(glow, near(glow, eye))
	end
end

local function watch()
	while next(live) ~= nil do
		task.wait(checkSeconds)
		sweep()
	end
	watching = false
end

function ShowcaseGlow.Tint(robux: number): Color3
	local color = settings.Tiers[1].Color
	for _, tier in settings.Tiers do
		if robux >= tier.Robux then
			color = tier.Color
		end
	end
	return color
end

function ShowcaseGlow.New(parent: Instance, top: Vector3, tint: Color3): Glow
	local root = holder(top)
	local glow: Glow = {
		Root = root,
		Pillar = pillar(root, tint),
		Emitters = { twinkles(root, tint), motes(root, tint), ring(root, tint) },
		Near = false,
	}
	root.Parent = parent
	live[glow] = true
	local camera = workspace.CurrentCamera
	if camera then
		set(glow, near(glow, camera.CFrame.Position))
	end
	if not watching then
		watching = true
		task.spawn(watch)
	end
	return glow
end

function ShowcaseGlow.Destroy(glow: Glow)
	live[glow] = nil
	glow.Root:Destroy()
end

return table.freeze(ShowcaseGlow)
