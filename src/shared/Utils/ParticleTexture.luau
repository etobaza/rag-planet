--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)

local ParticleTexture = {}
local grid2 = Enum.ParticleFlipbookLayout.Grid2x2
local grid4 = Enum.ParticleFlipbookLayout.Grid4x4
local layouts: { [string]: Enum.ParticleFlipbookLayout } = {
	[Images.Clouds.Mist] = grid2,
	[Images.Effects.Debris] = grid4,
	[Images.Effects.DustBillows] = grid2,
	[Images.Effects.DustPuffs] = grid4,
	[Images.Effects.Fireball] = grid4,
	[Images.Effects.Flames] = grid4,
	[Images.Effects.GlassShards] = grid4,
	[Images.Effects.HitStar] = grid2,
	[Images.Effects.Lightning] = grid2,
	[Images.Effects.Muzzle] = grid2,
	[Images.Effects.Paper] = grid4,
	[Images.Effects.SmokeRoll] = grid4,
	[Images.Effects.Sparkle] = grid2,
	[Images.Effects.Sparks] = grid2,
	[Images.Goo.Drops] = grid2,
	[Images.Goo.Spray] = grid2,
}

function ParticleTexture.Apply(emitter: ParticleEmitter, texture: string, play: number?)
	local layout = layouts[texture]
	local framesPerSecond = play or 0
	emitter.Texture = texture
	emitter.FlipbookLayout = layout or Enum.ParticleFlipbookLayout.None
	emitter.FlipbookMode = if framesPerSecond < 0
		then Enum.ParticleFlipbookMode.OneShot
		else Enum.ParticleFlipbookMode.Loop
	emitter.FlipbookFramerate = NumberRange.new(math.max(framesPerSecond, 0))
	emitter.FlipbookStartRandom = layout ~= nil and framesPerSecond >= 0
end

return table.freeze(ParticleTexture)
