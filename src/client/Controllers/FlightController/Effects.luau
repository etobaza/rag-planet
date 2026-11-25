--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local Planet = require(ReplicatedStorage.Config.Planet)
local Geometry = require(script.Parent.Geometry)
local Pace = require(script.Parent.Pace)

type Recipe = {
	Image: string,
	Grid: number,
	Play: number?,
	Life: { number },
	Speed: { number },
	Spread: number,
	Drag: number?,
	Force: Vector3?,
	Size: { number },
	Vary: number?,
	Fade: { number },
	Spin: number?,
	Roll: number?,
	Glow: number?,
	Bright: number?,
	Lit: number?,
	Color: Color3?,
	Facing: Enum.ParticleOrientation?,
	Near: number?,
	Exact: boolean?,
	Rate: number?,
	Count: number,
}
export type Bank = {
	Root: Part,
	Emitters: { [string]: { ParticleEmitter } },
	Nozzles: { [string]: { Attachment } },
	Next: { [string]: number },
	Used: { [ParticleEmitter]: number },
	Frame: number,
	Scale: number,
}
local Effects = {}
local white = Color3.new(1, 1, 1)
local dust = Color3.fromRGB(232, 226, 216)
local streak = Enum.ParticleOrientation.VelocityParallel
local tiers = { 0.3, 0.6, 1 }
local foam = Color3.fromRGB(226, 240, 246)
local recipes: { [string]: Recipe } = {
	Spray = {
		Image = "DustPuffs",
		Grid = 4,
		Life = { 0.9, 1.6 },
		Speed = { 40, 110 },
		Spread = 50,
		Drag = 1.2,
		Force = Vector3.new(0, -90, 0),
		Size = { 0, 6, 0.3, 22, 1, 34 },
		Fade = { 0, 0.3, 0.5, 0.55, 1, 1 },
		Spin = 30,
		Roll = 180,
		Color = foam,
		Count = 6,
	},
	Splash = {
		Image = "DustPuffs",
		Grid = 4,
		Life = { 1.2, 2 },
		Speed = { 90, 210 },
		Spread = 16,
		Drag = 0.8,
		Force = Vector3.new(0, -130, 0),
		Size = { 0, 10, 0.3, 36, 1, 58 },
		Fade = { 0, 0.2, 0.5, 0.5, 1, 1 },
		Spin = 20,
		Roll = 180,
		Color = foam,
		Count = 2,
	},
	Skim = {
		Image = "DustPuffs",
		Grid = 4,
		Life = { 0.5, 1 },
		Speed = { 12, 34 },
		Spread = 75,
		Force = Vector3.new(0, -40, 0),
		Size = { 0, 4, 1, 16 },
		Fade = { 0, 0.4, 1, 1 },
		Spin = 30,
		Roll = 180,
		Color = foam,
		Rate = 30,
		Count = 1,
	},
	Dust = {
		Image = "DustPuffs",
		Grid = 4,
		Life = { 2.2, 3.6 },
		Speed = { 50, 130 },
		Spread = 42,
		Drag = 2.4,
		Force = Vector3.new(0, 5, 0),
		Size = { 0, 14, 0.2, 48, 1, 82 },
		Fade = { 0, 0.15, 0.4, 0.4, 1, 1 },
		Spin = 22,
		Roll = 180,
		Color = dust,
		Count = 6,
	},
	Surge = {
		Image = "DustBillows",
		Grid = 2,
		Life = { 5, 7.5 },
		Speed = { 60, 120 },
		Spread = 14,
		Drag = 1.3,
		Force = Vector3.new(0, 4, 0),
		Size = { 0, 50, 0.25, 140, 1, 210 },
		Fade = { 0, 0.1, 0.5, 0.3, 1, 1 },
		Spin = 5,
		Roll = 12,
		Color = Color3.fromRGB(226, 220, 210),
		Count = 6,
	},
	Haze = {
		Image = "DustPuffs",
		Grid = 4,
		Life = { 9, 13 },
		Speed = { 3, 9 },
		Spread = 80,
		Force = Vector3.new(1.5, 0.8, 0),
		Size = { 0, 90, 1, 230 },
		Fade = { 0, 1, 0.15, 0.72, 0.6, 0.8, 1, 1 },
		Spin = 4,
		Roll = 180,
		Color = dust,
		Count = 3,
	},
	Chunks = {
		Image = "Debris",
		Grid = 4,
		Life = { 1.6, 2.8 },
		Speed = { 60, 190 },
		Spread = 55,
		Drag = 0.3,
		Force = Vector3.new(0, -150, 0),
		Size = { 0, 3, 1, 3 },
		Vary = 1.6,
		Fade = { 0, 0, 0.85, 0, 1, 1 },
		Spin = 420,
		Roll = 180,
		Color = Color3.fromRGB(190, 186, 180),
		Count = 6,
	},
	Glass = {
		Image = "GlassShards",
		Grid = 4,
		Life = { 1.2, 2.2 },
		Speed = { 70, 210 },
		Spread = 60,
		Drag = 0.5,
		Force = Vector3.new(0, -150, 0),
		Size = { 0, 2, 1, 2 },
		Vary = 1.1,
		Fade = { 0, 0.05, 0.8, 0.1, 1, 1 },
		Spin = 600,
		Roll = 180,
		Glow = 0.6,
		Bright = 1.6,
		Count = 4,
	},
	Sparks = {
		Image = "Sparks",
		Grid = 2,
		Life = { 0.3, 0.8 },
		Speed = { 110, 320 },
		Spread = 50,
		Drag = 1.6,
		Force = Vector3.new(0, -110, 0),
		Size = { 0, 3.4, 1, 0.6 },
		Fade = { 0, 0, 0.7, 0, 1, 1 },
		Glow = 1,
		Bright = 3,
		Facing = streak,
		Count = 4,
	},
	Flash = {
		Image = "Flare",
		Grid = 1,
		Life = { 0.12, 0.2 },
		Speed = { 0, 0 },
		Spread = 0,
		Size = { 0, 26, 1, 70 },
		Fade = { 0, 0, 1, 1 },
		Roll = 180,
		Glow = 1,
		Bright = 3,
		Near = 3,
		Exact = true,
		Count = 3,
	},
	Blast = {
		Image = "Fireball",
		Grid = 4,
		Play = -1,
		Life = { 0.9, 1.3 },
		Speed = { 6, 24 },
		Spread = 180,
		Size = { 0, 30, 0.3, 80, 1, 110 },
		Fade = { 0, 0, 0.7, 0.15, 1, 1 },
		Roll = 180,
		Glow = 1,
		Bright = 2,
		Exact = true,
		Count = 3,
	},
	Ring = {
		Image = "ShockRing",
		Grid = 1,
		Life = { 0.9, 1.2 },
		Speed = { 0.5, 0.5 },
		Spread = 0,
		Size = { 0, 30, 1, 520 },
		Fade = { 0, 0.15, 0.6, 0.5, 1, 1 },
		Color = dust,
		Facing = Enum.ParticleOrientation.VelocityPerpendicular,
		Exact = true,
		Count = 2,
	},
	Paper = {
		Image = "Paper",
		Grid = 4,
		Play = 11,
		Life = { 6, 10 },
		Speed = { 30, 100 },
		Spread = 60,
		Drag = 2.6,
		Force = Vector3.new(3, -10, 1.5),
		Size = { 0, 1.7, 1, 1.7 },
		Vary = 0.5,
		Fade = { 0, 0, 0.9, 0, 1, 1 },
		Spin = 70,
		Roll = 180,
		Color = Color3.fromRGB(235, 232, 225),
		Count = 3,
	},
	Plume = {
		Image = "SmokeRoll",
		Grid = 4,
		Life = { 5, 7.5 },
		Speed = { 16, 28 },
		Spread = 12,
		Drag = 0.15,
		Force = Vector3.new(7, 3, 2),
		Size = { 0, 16, 0.4, 60, 1, 110 },
		Fade = { 0, 0.5, 0.5, 0.68, 1, 1 },
		Spin = 10,
		Roll = 180,
		Lit = 0.6,
		Color = Color3.fromRGB(104, 98, 94),
		Rate = 2.6,
		Count = 3,
	},
	Fire = {
		Image = "Flames",
		Grid = 4,
		Play = 18,
		Life = { 0.55, 0.9 },
		Speed = { 5, 11 },
		Spread = 8,
		Size = { 0, 13, 0.5, 20, 1, 9 },
		Fade = { 0, 0.1, 0.7, 0.3, 1, 1 },
		Glow = 0.9,
		Bright = 2.5,
		Rate = 6,
		Count = 3,
	},
	Embers = {
		Image = "Sparks",
		Grid = 2,
		Life = { 1.4, 2.6 },
		Speed = { 12, 30 },
		Spread = 35,
		Drag = 0.4,
		Force = Vector3.new(4, 9, 1),
		Size = { 0, 1.3, 1, 0.2 },
		Fade = { 0, 0, 0.7, 0.2, 1, 1 },
		Glow = 1,
		Bright = 3,
		Facing = streak,
		Rate = 5,
		Count = 3,
	},
	Wake = {
		Image = "DustPuffs",
		Grid = 4,
		Life = { 1.1, 1.7 },
		Speed = { 4, 14 },
		Spread = 180,
		Size = { 0, 7, 1, 26 },
		Fade = { 0, 0.35, 1, 1 },
		Spin = 30,
		Roll = 180,
		Color = dust,
		Rate = 30,
		Count = 1,
	},
}

local function curve(points: { number }, vary: number): NumberSequence
	local keys: { NumberSequenceKeypoint } = {}
	for at = 1, #points, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(points[at], points[at + 1], vary))
	end
	return NumberSequence.new(keys)
end

local function forge(recipe: Recipe, parent: Attachment): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	local play = recipe.Play or 0
	local spin, roll = recipe.Spin or 0, recipe.Roll or 0
	emitter.Enabled = false
	emitter.Texture = (Images.Effects :: { [string]: string })[recipe.Image]
	if recipe.Grid > 1 then
		emitter.FlipbookLayout = if recipe.Grid == 2
			then Enum.ParticleFlipbookLayout.Grid2x2
			else Enum.ParticleFlipbookLayout.Grid4x4
		emitter.FlipbookMode = if play < 0
			then Enum.ParticleFlipbookMode.OneShot
			else Enum.ParticleFlipbookMode.Loop
		emitter.FlipbookFramerate = NumberRange.new(math.max(play, 0))
		emitter.FlipbookStartRandom = play >= 0
	end
	emitter.Lifetime = NumberRange.new(recipe.Life[1], recipe.Life[2])
	emitter.Speed = NumberRange.new(recipe.Speed[1], recipe.Speed[2])
	emitter.SpreadAngle = Vector2.new(recipe.Spread, recipe.Spread)
	emitter.Drag = recipe.Drag or 0
	emitter.Acceleration = recipe.Force or Vector3.zero
	emitter.Size = curve(recipe.Size, recipe.Vary or 0)
	emitter.Transparency = curve(recipe.Fade, 0)
	emitter.RotSpeed = NumberRange.new(-spin, spin)
	emitter.Rotation = NumberRange.new(-roll, roll)
	emitter.LightEmission = recipe.Glow or 0
	emitter.LightInfluence = if recipe.Glow then 0 else recipe.Lit or 0.3
	emitter.Brightness = recipe.Bright or 1
	emitter.Color = ColorSequence.new(recipe.Color or white)
	emitter.Orientation = recipe.Facing or Enum.ParticleOrientation.FacingCamera
	emitter.ZOffset = recipe.Near or 0
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Rate = recipe.Rate or 0
	emitter.Parent = parent
	return emitter
end

function Effects.Create(parent: Instance): Bank
	local root = Geometry.Part(parent, "Effects", Vector3.one, white, CFrame.new(0, Planet.RenderHeight, 0))
	root.Transparency = 1
	local bank: Bank =
		{ Root = root, Emitters = {}, Nozzles = {}, Next = {}, Used = {}, Frame = 0, Scale = 1 }
	for name, recipe in recipes do
		local emitters: { ParticleEmitter }, nozzles: { Attachment } = {}, {}
		for index = 1, recipe.Count do
			local nozzle = Instance.new("Attachment")
			nozzle.Name = name
			nozzle.Parent = root
			emitters[index], nozzles[index] = forge(recipe, nozzle), nozzle
		end
		bank.Emitters[name], bank.Nozzles[name], bank.Next[name] = emitters, nozzles, 1
	end
	task.spawn(function()
		ContentProvider:PreloadAsync({ root })
	end)
	return bank
end

function Effects.Burst(bank: Bank, kind: string, frame: CFrame, count: number, tint: Color3?): boolean
	local emitters = bank.Emitters[kind]
	local index = bank.Next[kind]
	local emitter = emitters[index]
	if bank.Used[emitter] == bank.Frame then
		return false
	end
	bank.Used[emitter] = bank.Frame
	bank.Next[kind] = index % #emitters + 1
	bank.Nozzles[kind][index].WorldCFrame = frame
	if tint then
		emitter.Color = ColorSequence.new(tint)
	end
	emitter:Emit(if recipes[kind].Exact then count else math.max(1, math.round(count * bank.Scale)))
	return true
end

function Effects.Stream(bank: Bank, kind: string, slot: number, frame: CFrame?, rate: number?)
	local emitter = bank.Emitters[kind][slot]
	if not frame then
		if emitter.Enabled then
			emitter.Enabled = false
		end
		return
	end
	bank.Nozzles[kind][slot].WorldCFrame = frame
	local wanted = (rate or recipes[kind].Rate or 0) * bank.Scale
	if math.abs(emitter.Rate - wanted) > 0.05 then
		emitter.Rate = wanted
	end
	if not emitter.Enabled then
		emitter.Enabled = true
	end
end

function Effects.Step(bank: Bank)
	bank.Frame += 1
	bank.Scale = tiers[Pace.Tier()] * Pace.Scale
end

return Effects
