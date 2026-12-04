--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)

export type Recipe = {
	Texture: string,
	Grid: number?,
	Play: number?,
	Life: { number },
	Speed: { number },
	Carry: { number }?,
	Spread: Vector2?,
	Drag: number?,
	Force: Vector3?,
	Size: { number },
	Vary: number?,
	Fade: { number },
	Spin: number?,
	Roll: number?,
	Turn: number?,
	Glow: number?,
	Bright: number?,
	Lit: number?,
	Color: (Color3 | ColorSequence)?,
	Facing: Enum.ParticleOrientation?,
	Toward: Enum.NormalId?,
	Near: number?,
	Locked: boolean?,
	Exact: boolean?,
	Count: number?,
}

local Recipes = {}
local white = Color3.new(1, 1, 1)
local mist = Color3.fromRGB(236, 243, 255)
local dust = Color3.fromRGB(212, 202, 186)
local foam = Color3.fromRGB(226, 240, 246)
local streak = Enum.ParticleOrientation.VelocityParallel
local flat = Enum.ParticleOrientation.VelocityPerpendicular
local back = Enum.NormalId.Bottom
local up = Enum.NormalId.Top
local disc = Vector2.new(0, 180)
local flame = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 220)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 176, 72)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 66, 28)),
})

Recipes.Hull = table.freeze({
	Streaks = {
		Texture = Images.Flight.AirLines,
		Grid = 2,
		Life = { 0.16, 0.3 },
		Speed = { 120, 200 },
		Spread = Vector2.new(2, 2),
		Size = { 0, 3, 0.5, 6, 1, 4 },
		Fade = { 0, 1, 0.2, 0.5, 0.7, 0.6, 1, 1 },
		Glow = 0.35,
		Bright = 1.4,
		Color = mist,
		Facing = streak,
		Turn = 90,
		Toward = back,
		Locked = true,
	},
	Wisps = {
		Texture = Images.Effects.WaterMist,
		Life = { 0.2, 0.4 },
		Speed = { 30, 60 },
		Spread = Vector2.new(12, 12),
		Size = { 0, 1.4, 0.35, 3.6, 1, 6 },
		Fade = { 0, 1, 0.15, 0.62, 0.6, 0.85, 1, 1 },
		Spin = 80,
		Roll = 180,
		Lit = 0.4,
		Color = mist,
		Toward = back,
		Locked = true,
	},
	Tongues = {
		Texture = Images.Flight.FlameTongues,
		Grid = 2,
		Life = { 0.1, 0.18 },
		Speed = { 60, 120 },
		Spread = Vector2.new(5, 5),
		Size = { 0, 2.6, 0.3, 5.5, 1, 3 },
		Fade = { 0, 0.5, 0.15, 0.05, 0.7, 0.35, 1, 1 },
		Turn = -90,
		Glow = 0.55,
		Bright = 1.6,
		Color = Color3.fromRGB(255, 196, 140),
		Facing = streak,
		Toward = back,
		Locked = true,
	},
	Ball = {
		Texture = Images.Effects.Fireball,
		Grid = 4,
		Play = -1,
		Life = { 0.3, 0.45 },
		Speed = { 3, 12 },
		Spread = Vector2.new(30, 30),
		Size = { 0, 2.6, 0.35, 5, 1, 6.5 },
		Vary = 0.8,
		Fade = { 0, 0.4, 0.15, 0, 0.7, 0.35, 1, 1 },
		Spin = 120,
		Roll = 180,
		Glow = 0.45,
		Bright = 1.5,
		Toward = back,
		Locked = true,
	},
} :: { [string]: Recipe })

Recipes.Nose = table.freeze({
	Glow = {
		Texture = Images.Effects.Flare,
		Life = { 0.07, 0.13 },
		Speed = { 0, 0 },
		Size = { 0, 7, 1, 11 },
		Vary = 2,
		Fade = { 0, 0.2, 1, 1 },
		Roll = 180,
		Glow = 1,
		Bright = 2.2,
		Color = Color3.fromRGB(255, 196, 120),
		Near = 2,
		Locked = true,
	},
	Embers = {
		Texture = Images.Effects.Sparks,
		Grid = 2,
		Life = { 0.5, 1.1 },
		Speed = { 8, 30 },
		Spread = Vector2.new(180, 180),
		Drag = 1,
		Force = Vector3.new(0, -18, 0),
		Size = { 0, 1.1, 1, 0.2 },
		Fade = { 0, 0, 0.7, 0.2, 1, 1 },
		Turn = 90,
		Glow = 1,
		Bright = 3,
		Color = flame,
		Facing = streak,
	},
} :: { [string]: Recipe })

Recipes.Kick = table.freeze({
	Dust = {
		Texture = Images.Effects.WaterMist,
		Life = { 1.4, 2.6 },
		Speed = { 18, 60 },
		Spread = Vector2.new(55, 55),
		Drag = 1.6,
		Force = Vector3.new(0, 6, 0),
		Size = { 0, 6, 0.3, 18, 1, 30 },
		Fade = { 0, 0.35, 0.35, 0.5, 1, 1 },
		Spin = 25,
		Roll = 180,
		Lit = 0.6,
		Color = dust,
		Toward = up,
	},
	Grit = {
		Texture = Images.Effects.Debris,
		Grid = 4,
		Life = { 0.8, 1.6 },
		Speed = { 40, 110 },
		Spread = Vector2.new(40, 40),
		Force = Vector3.new(0, -140, 0),
		Size = { 0, 0.9, 1, 0.9 },
		Vary = 0.5,
		Fade = { 0, 0, 0.85, 0, 1, 1 },
		Spin = 400,
		Roll = 180,
		Lit = 1,
		Color = Color3.fromRGB(170, 164, 156),
		Toward = up,
	},
	Rooster = {
		Texture = Images.Effects.WaterJet,
		Life = { 0.9, 1.6 },
		Speed = { 50, 115 },
		Spread = Vector2.new(14, 14),
		Drag = 0.6,
		Force = Vector3.new(0, -110, 0),
		Size = { 0, 8, 0.4, 26, 1, 42 },
		Fade = { 0, 0.2, 0.5, 0.45, 1, 1 },
		Roll = 18,
		Lit = 0.7,
		Color = foam,
		Toward = up,
	},
	Mist = {
		Texture = Images.Effects.WaterMist,
		Life = { 1.2, 2.2 },
		Speed = { 10, 32 },
		Spread = Vector2.new(60, 60),
		Drag = 1,
		Force = Vector3.new(0, 4, 0),
		Size = { 0, 10, 1, 38 },
		Fade = { 0, 0.4, 1, 1 },
		Spin = 20,
		Roll = 180,
		Lit = 0.6,
		Color = white,
		Toward = up,
	},
	Drops = {
		Texture = Images.Effects.WaterDroplets,
		Life = { 0.6, 1.1 },
		Speed = { 40, 95 },
		Spread = Vector2.new(35, 35),
		Force = Vector3.new(0, -150, 0),
		Size = { 0, 4, 1, 9 },
		Fade = { 0, 0.1, 1, 1 },
		Roll = 180,
		Lit = 0.6,
		Color = foam,
		Toward = up,
	},
} :: { [string]: Recipe })

Recipes.Burst = table.freeze({
	Ring = {
		Texture = Images.Effects.ShockRing,
		Life = { 0.55, 0.75 },
		Speed = { 0.5, 0.5 },
		Size = { 0, 8, 1, 190 },
		Fade = { 0, 0.05, 0.5, 0.55, 1, 1 },
		Glow = 0.4,
		Bright = 1.5,
		Color = mist,
		Facing = flat,
		Exact = true,
		Count = 3,
	},
	Flash = {
		Texture = Images.Effects.Flare,
		Life = { 0.1, 0.18 },
		Speed = { 0, 0 },
		Size = { 0, 26, 1, 80 },
		Fade = { 0, 0, 1, 1 },
		Roll = 180,
		Glow = 1,
		Bright = 3,
		Near = 3,
		Exact = true,
		Count = 2,
	},
	Cloud = {
		Texture = Images.Effects.WaterMist,
		Life = { 0.45, 0.9 },
		Speed = { 70, 160 },
		Spread = disc,
		Drag = 3,
		Size = { 0, 8, 0.3, 22, 1, 34 },
		Fade = { 0, 0.15, 0.4, 0.5, 1, 1 },
		Spin = 40,
		Roll = 180,
		Lit = 0.4,
		Color = mist,
		Near = 4,
		Count = 2,
	},
	Puff = {
		Texture = Images.Effects.WaterMist,
		Life = { 0.3, 0.55 },
		Speed = { 40, 90 },
		Spread = disc,
		Drag = 4,
		Size = { 0, 3, 0.4, 8, 1, 12 },
		Fade = { 0, 0.3, 0.5, 0.6, 1, 1 },
		Spin = 60,
		Roll = 180,
		Lit = 0.4,
		Color = mist,
		Count = 2,
	},
	Spread = {
		Texture = Images.Effects.DustPuffs,
		Grid = 4,
		Life = { 1.6, 3 },
		Speed = { 60, 170 },
		Spread = disc,
		Drag = 2.2,
		Force = Vector3.new(0, 6, 0),
		Size = { 0, 8, 0.25, 26, 1, 46 },
		Fade = { 0, 0.15, 0.4, 0.45, 1, 1 },
		Spin = 20,
		Roll = 180,
		Lit = 0.4,
		Color = dust,
		Near = 4,
		Count = 2,
	},
	Shock = {
		Texture = Images.Effects.ShockRing,
		Life = { 0.7, 0.95 },
		Speed = { 0.5, 0.5 },
		Size = { 0, 10, 1, 240 },
		Fade = { 0, 0.1, 0.6, 0.55, 1, 1 },
		Lit = 0.5,
		Color = dust,
		Facing = flat,
		Toward = up,
		Exact = true,
		Count = 2,
	},
	Chunks = {
		Texture = Images.Effects.Debris,
		Grid = 4,
		Life = { 1.4, 2.6 },
		Speed = { 60, 170 },
		Spread = Vector2.new(50, 50),
		Drag = 0.3,
		Force = Vector3.new(0, -150, 0),
		Size = { 0, 2.6, 1, 2.6 },
		Vary = 1.4,
		Fade = { 0, 0, 0.85, 0, 1, 1 },
		Spin = 420,
		Roll = 180,
		Lit = 1,
		Color = Color3.fromRGB(176, 170, 162),
		Toward = up,
		Count = 2,
	},
	Billow = {
		Texture = Images.Effects.DustBillows,
		Grid = 2,
		Life = { 3.5, 5 },
		Speed = { 14, 30 },
		Spread = Vector2.new(25, 25),
		Drag = 0.8,
		Force = Vector3.new(0, 3, 0),
		Size = { 0, 20, 0.3, 60, 1, 95 },
		Fade = { 0, 0.2, 0.5, 0.45, 1, 1 },
		Spin = 6,
		Roll = 15,
		Lit = 0.5,
		Color = dust,
		Near = 6,
		Toward = up,
		Exact = true,
		Count = 2,
	},
	Sparks = {
		Texture = Images.Effects.Sparks,
		Grid = 2,
		Life = { 0.3, 0.8 },
		Speed = { 90, 260 },
		Spread = Vector2.new(60, 60),
		Drag = 1.4,
		Force = Vector3.new(0, -110, 0),
		Size = { 0, 2.8, 1, 0.5 },
		Fade = { 0, 0, 0.7, 0, 1, 1 },
		Turn = 90,
		Glow = 1,
		Bright = 3,
		Color = flame,
		Facing = streak,
		Toward = up,
		Count = 2,
	},
	Column = {
		Texture = Images.Effects.WaterJet,
		Life = { 1.3, 2 },
		Speed = { 90, 170 },
		Spread = Vector2.new(10, 10),
		Drag = 0.5,
		Force = Vector3.new(0, -120, 0),
		Size = { 0, 14, 0.4, 44, 1, 70 },
		Fade = { 0, 0.1, 0.5, 0.4, 1, 1 },
		Roll = 12,
		Lit = 0.7,
		Color = foam,
		Toward = up,
		Count = 2,
	},
	Splash = {
		Texture = Images.Effects.WaterDroplets,
		Life = { 0.8, 1.4 },
		Speed = { 60, 150 },
		Spread = Vector2.new(45, 45),
		Force = Vector3.new(0, -150, 0),
		Size = { 0, 6, 1, 14 },
		Fade = { 0, 0.1, 1, 1 },
		Roll = 180,
		Lit = 0.6,
		Color = foam,
		Toward = up,
		Count = 2,
	},
	Shrapnel = {
		Texture = Images.Effects.Debris,
		Grid = 4,
		Life = { 0.6, 1 },
		Speed = { 300, 660 },
		Carry = { 1, 2.2 },
		Spread = Vector2.new(9, 9),
		Drag = 5,
		Force = Vector3.new(0, -60, 0),
		Size = { 0, 3.6, 1, 3.6 },
		Vary = 2,
		Fade = { 0, 0, 0.8, 0, 1, 1 },
		Spin = 480,
		Roll = 180,
		Lit = 1,
		Color = Color3.fromRGB(176, 170, 162),
		Toward = up,
		Count = 2,
	},
	Splinters = {
		Texture = Images.Effects.GlassShards,
		Grid = 4,
		Life = { 0.5, 0.9 },
		Speed = { 300, 720 },
		Carry = { 1, 2.4 },
		Spread = Vector2.new(12, 12),
		Drag = 5.5,
		Force = Vector3.new(0, -60, 0),
		Size = { 0, 2.4, 1, 2.4 },
		Vary = 1.2,
		Fade = { 0, 0.05, 0.8, 0.1, 1, 1 },
		Spin = 600,
		Roll = 180,
		Glow = 0.6,
		Bright = 1.6,
		Toward = up,
		Count = 2,
	},
	Tracers = {
		Texture = Images.Effects.Sparks,
		Grid = 2,
		Life = { 0.3, 0.6 },
		Speed = { 330, 780 },
		Carry = { 1.1, 2.6 },
		Spread = Vector2.new(14, 14),
		Drag = 6,
		Size = { 0, 4, 1, 0.8 },
		Fade = { 0, 0, 0.7, 0, 1, 1 },
		Turn = 90,
		Glow = 1,
		Bright = 3,
		Color = flame,
		Facing = streak,
		Toward = up,
		Count = 2,
	},
	Gust = {
		Texture = Images.Effects.DustPuffs,
		Grid = 4,
		Life = { 0.5, 0.9 },
		Speed = { 285, 510 },
		Carry = { 0.95, 1.7 },
		Spread = Vector2.new(7, 7),
		Drag = 6,
		Size = { 0, 10, 0.3, 34, 1, 58 },
		Fade = { 0, 0.25, 0.4, 0.45, 1, 1 },
		Spin = 30,
		Roll = 180,
		Lit = 0.5,
		Color = dust,
		Toward = up,
		Count = 2,
	},
} :: { [string]: Recipe })

local function curve(points: { number }, vary: number): NumberSequence
	local keys: { NumberSequenceKeypoint } = {}
	for at = 1, #points, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(points[at], points[at + 1], vary))
	end
	return NumberSequence.new(keys)
end

function Recipes.Forge(recipe: Recipe, parent: Instance, name: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	local grid, play = recipe.Grid, recipe.Play or 0
	local spin, roll, turn = recipe.Spin or 0, recipe.Roll or 0, recipe.Turn or 0
	local color = recipe.Color or white
	emitter.Name = name
	emitter.Enabled = false
	emitter.Texture = recipe.Texture
	emitter.FlipbookLayout = if grid == 4
		then Enum.ParticleFlipbookLayout.Grid4x4
		elseif grid == 2 then Enum.ParticleFlipbookLayout.Grid2x2
		else Enum.ParticleFlipbookLayout.None
	emitter.FlipbookMode = if play < 0
		then Enum.ParticleFlipbookMode.OneShot
		else Enum.ParticleFlipbookMode.Loop
	emitter.FlipbookFramerate = NumberRange.new(math.max(play, 0))
	emitter.FlipbookStartRandom = grid ~= nil and play >= 0
	emitter.Lifetime = NumberRange.new(recipe.Life[1], recipe.Life[2])
	emitter.Speed = NumberRange.new(recipe.Speed[1], recipe.Speed[2])
	emitter.SpreadAngle = recipe.Spread or Vector2.zero
	emitter.Drag = recipe.Drag or 0
	emitter.Acceleration = recipe.Force or Vector3.zero
	emitter.Size = curve(recipe.Size, recipe.Vary or 0)
	emitter.Transparency = curve(recipe.Fade, 0)
	emitter.RotSpeed = NumberRange.new(-spin, spin)
	emitter.Rotation = NumberRange.new(turn - roll, turn + roll)
	emitter.LightEmission = recipe.Glow or 0
	emitter.LightInfluence = if recipe.Glow then 0 else recipe.Lit or 0.3
	emitter.Brightness = recipe.Bright or 1
	emitter.Color = if typeof(color) == "Color3" then ColorSequence.new(color) else color
	emitter.Orientation = recipe.Facing or Enum.ParticleOrientation.FacingCamera
	emitter.ZOffset = recipe.Near or 0
	emitter.EmissionDirection = recipe.Toward or Enum.NormalId.Front
	emitter.LockedToPart = recipe.Locked == true
	emitter.Rate = 0
	emitter.Parent = parent
	return emitter
end

return table.freeze(Recipes)
