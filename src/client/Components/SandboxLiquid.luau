--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Images = require(ReplicatedStorage.Assets.Images)

type Liquid = {
	Instance: BasePart,
	Fine: Texture?,
	Broad: Texture?,
	Vapor: ParticleEmitter?,
	Rate: number?,
	Viscous: boolean?,
}

local function sheet(part: BasePart, image: string, size: number, transparency: number, tint: Color3): Texture
	local texture = Instance.new("Texture")
	texture.Name = "LiquidWaves"
	texture.Face = Enum.NormalId.Top
	texture.Texture = image
	texture.StudsPerTileU, texture.StudsPerTileV = size, size
	texture.Transparency = transparency
	texture.Color3 = tint
	texture.Parent = part
	return texture
end

local function vapor(part: BasePart, lava: boolean): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = if lava then "Embers" else "AcidVapor"
	emitter.Texture = if lava then Images.Effects.Flare else Images.Effects.DustPuffs
	if not lava then
		emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	emitter.Color = ColorSequence.new(
		if lava then Color3.fromRGB(255, 210, 111) else Color3.fromRGB(218, 243, 157),
		if lava then Color3.fromRGB(241, 103, 38) else Color3.fromRGB(145, 174, 94)
	)
	emitter.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	emitter.Size = NumberSequence.new(if lava then 0.26 else 0.55, if lava then 0.07 else 2.1)
	emitter.Speed = if lava then NumberRange.new(2.5, 6) else NumberRange.new(0.7, 2.1)
	emitter.Acceleration = Vector3.new(0, if lava then -1.5 else 1.2, 0)
	emitter.Lifetime = NumberRange.new(0.9, 2.2)
	emitter.SpreadAngle = Vector2.new(19, 19)
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.LightEmission = if lava then 0.9 else 0.08
	emitter.Parent = part
	return emitter
end

local function drip(feed: Attachment): ParticleEmitter
	local drops = Instance.new("ParticleEmitter")
	drops.Name = "HoneyDrips"
	drops.Texture = Images.Goo.Drops
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Color = ColorSequence.new(Color3.fromRGB(252, 183, 54), Color3.fromRGB(180, 69, 15))
	drops.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.82, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	drops.Size = NumberSequence.new(0.32, 0.36)
	drops.Speed = NumberRange.new(0.4, 1.0)
	drops.Acceleration = Vector3.new(0, -11, 0)
	drops.Lifetime = NumberRange.new(0.59, 0.67)
	drops.SpreadAngle = Vector2.new(6, 6)
	drops.Enabled = false
	drops.Parent = feed
	return drops
end

return function(_services: { [string]: any })
	local SandboxLiquid = Component.new({ Tag = "SandboxLiquid" }) :: any

	function SandboxLiquid.Start(self: Liquid)
		local part = self.Instance
		local kind = part:GetAttribute("Liquid")
		local lava, acid = kind == "Lava", kind == "Acid"
		local honey = kind == "Honey"
		self.Viscous = honey
		local fineTint = if lava
			then Color3.fromRGB(172, 57, 22)
			elseif acid then Color3.fromRGB(183, 219, 108)
			elseif honey then Color3.fromRGB(224, 112, 26)
			else Color3.new(1, 1, 1)
		local broadTint = if lava
			then Color3.fromRGB(255, 179, 62)
			elseif acid then Color3.fromRGB(237, 251, 180)
			elseif honey then Color3.fromRGB(245, 157, 52)
			else Color3.new(1, 1, 1)
		self.Fine = sheet(
			part,
			Images.Water.Ripples,
			15,
			if lava then 0.28 elseif honey then 0.82 else 0.57,
			fineTint
		)
		self.Broad = sheet(
			part,
			if acid then Images.Water.Foam else Images.Water.Swell,
			35,
			if honey then 0.77 else 0.7,
			broadTint
		)
		if lava or acid then
			self.Vapor = vapor(part, lava)
			self.Rate = if lava then 11 else 6
		elseif honey then
			local model = part.Parent
			local root = if model and model:IsA("Model") then model.PrimaryPart else nil
			local feed = root and root:FindFirstChild("HoneyFeed")
			if feed and feed:IsA("Attachment") then
				self.Vapor = drip(feed)
				self.Rate = 6
			end
		end
	end

	function SandboxLiquid.RenderSteppedUpdate(self: Liquid)
		local camera = workspace.CurrentCamera
		local near = camera ~= nil and (camera.CFrame.Position - self.Instance.Position).Magnitude <= 300
		if self.Vapor and self.Vapor.Enabled ~= near then
			self.Vapor.Enabled = near
			self.Vapor.Rate = if near then self.Rate or 0 else 0
		end
		if not near then
			return
		end
		if camera and self.Instance:GetAttribute("Liquid") == "Water" then
			local localY = self.Instance.CFrame:PointToObjectSpace(camera.CFrame.Position).Y
			self.Instance.LocalTransparencyModifier = if localY < -0.25 then 0.28 else 0
		end
		local now = workspace:GetServerTimeNow()
		local speed = if self.Viscous then now * 0.24 else now
		local fine, broad = self.Fine, self.Broad
		if fine and broad then
			fine.OffsetStudsU, fine.OffsetStudsV = speed * 0.65 % 15, speed * 0.33 % 15
			broad.OffsetStudsU, broad.OffsetStudsV = speed * -0.32 % 35, speed * 0.22 % 35
			if self.Vapor and not self.Viscous then
				broad.Transparency = 0.64 + math.sin(now * 1.4) * 0.1
			end
		end
	end

	function SandboxLiquid.Stop(self: Liquid)
		self.Instance.LocalTransparencyModifier = 0
		if self.Fine then
			self.Fine:Destroy()
		end
		if self.Broad then
			self.Broad:Destroy()
		end
		if self.Vapor then
			self.Vapor:Destroy()
		end
	end

	return SandboxLiquid
end
