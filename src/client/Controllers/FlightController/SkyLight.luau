--!strict

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local Trove = require(game:GetService("ReplicatedStorage").Packages.Trove)
local RunService = game:GetService("RunService")
local SkyLight = {}
local size = 192
local dirs = {
	CFrame.lookAt(Vector3.zero, Vector3.zAxis),
	CFrame.lookAt(Vector3.zero, -Vector3.zAxis),
	CFrame.lookAt(Vector3.zero, -Vector3.xAxis),
	CFrame.lookAt(Vector3.zero, Vector3.xAxis),
	CFrame.lookAt(Vector3.zero, Vector3.yAxis, Vector3.zAxis),
	CFrame.lookAt(Vector3.zero, -Vector3.yAxis, -Vector3.zAxis),
}

local function vapor(x: number, z: number): number
	return math.noise(x, z, 4) * 0.55
		+ math.noise(x * 2.13, z * 2.13, 8) * 0.27
		+ math.noise(x * 4.35, z * 4.35, 3) * 0.12
		+ math.noise(x * 9.4, z * 9.4, 7) * 0.06
end

local function skyColor(dir: Vector3, sun: Vector3): Color3
	local up = math.max(0, dir.Y)
	local forward = math.max(0, dir:Dot(sun))
	local horizon = Color3.fromRGB(196, 214, 232):Lerp(Color3.fromRGB(255, 238, 210), forward ^ 5)
	local zenith = Color3.fromRGB(70, 124, 196)
	local sky = horizon:Lerp(zenith, math.clamp(up ^ 0.69, 0, 1))
	if dir.Y < 0 then
		return horizon:Lerp(Color3.fromRGB(118, 136, 156), math.min(1, -dir.Y * 3))
	end
	local x, z = dir.X / (up + 0.12) * 1.13 + 7.3, dir.Z / (up + 0.12) * 1.13 - 4.8
	local field = vapor(x, z)
	local cutoff = 0.028 + 0.18 * math.exp(-up * 11)
	local dense = math.clamp((field - cutoff) * 9, 0, 1) * math.clamp(up * 25, 0, 1)
	local light = math.clamp((field - vapor(x - sun.X * 0.12, z - sun.Z * 0.12)) * 3 + 0.18, 0, 1)
	local rim = math.clamp(1 - (field - cutoff) * 7, 0, 1) * forward ^ 2
	local cloud = Color3.fromRGB(156, 168, 190)
		:Lerp(Color3.fromRGB(240, 242, 246), light)
		:Lerp(Color3.fromRGB(255, 250, 236), rim * 0.82)
	local halo = forward ^ 180 * 0.68 + math.clamp((forward - 0.99945) * 4600, 0, 1)
	return sky:Lerp(Color3.fromRGB(255, 250, 230), math.min(1, halo)):Lerp(cloud, dense)
end

local function assign(sky: Sky, images: { Content })
	sky.SkyboxBackContent, sky.SkyboxFrontContent = images[1], images[2]
	sky.SkyboxLeftContent, sky.SkyboxRightContent = images[3], images[4]
	sky.SkyboxUpContent, sky.SkyboxDownContent = images[5], images[6]
end

local function panorama(cleanup: typeof(Trove.new()), sun: Vector3, hub: Part)
	local radius, columns = 18000, 96
	local function attach(pos: Vector3): Attachment
		local node = Instance.new("Attachment")
		node.Position = pos
		node.Parent = hub
		return node
	end
	for j = 1, columns do
		local angle = j * math.pi * 2 / columns
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local colors: { ColorSequenceKeypoint } = {}
		local warmth = math.max(0, dir:Dot(sun)) ^ 4
		local horizon = Color3.fromRGB(190, 208, 228):Lerp(Color3.fromRGB(255, 236, 206), warmth)
		local base = Color3.fromRGB(122, 140, 160)
		local top = Color3.fromRGB(66, 116, 186)
		for i = 0, 15 do
			local t = i / 15
			local h = t * 2 - 0.4
			local color = if h < 0
				then horizon:Lerp(base, math.min(1, -h * 1.7))
				else horizon:Lerp(top, math.clamp(h / 1.2, 0, 1) ^ 0.65)
			table.insert(colors, ColorSequenceKeypoint.new(t, color))
		end
		local beam = Instance.new("Beam")
		beam.Name = "Twilight"
		beam.Attachment0, beam.Attachment1 =
			attach((dir - Vector3.yAxis * 0.4) * radius), attach((dir + Vector3.yAxis * 1.6) * radius)
		beam.Width0, beam.Width1 =
			radius * math.tan(math.pi / columns) * 2.06, radius * math.tan(math.pi / columns) * 2.06
		beam.Segments = 16
		beam.Color = ColorSequence.new(colors)
		beam.Transparency = NumberSequence.new(0)
		beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, 0, 1.6
		beam.FaceCamera = true
		beam.Parent = hub
	end
	local sunlight = Instance.new("SphereHandleAdornment")
	sunlight.Name = "SunDisc"
	sunlight.Adornee = hub
	sunlight.CFrame = CFrame.new(sun * 10500)
	sunlight.Radius = 236
	sunlight.Color3 = Color3.fromRGB(255, 246, 215)
	sunlight.Parent = hub
	local random = Random.new(1240)
	for i = 1, 90 do
		local angle = i * 2.39996
		local elevation = random:NextNumber(0.055, 0.62)
		local ray = Vector3.new(math.cos(angle), elevation, math.sin(angle)).Unit
		if ray:Dot(sun) > 0.982 then
			continue
		end
		local node = attach(ray * random:NextNumber(8600, 13000))
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "CloudBank"
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Size = NumberSequence.new(random:NextNumber(1100, 3100))
		emitter.Squash = NumberSequence.new(-0.7)
		emitter.Color = ColorSequence.new(
			Color3.fromRGB(184, 194, 212):Lerp(Color3.fromRGB(250, 246, 236), math.max(0, ray:Dot(sun)) ^ 6)
		)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.12, 0.20),
			NumberSequenceKeypoint.new(0.84, 0.21),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Rate = 0.13
		emitter.Lifetime = NumberRange.new(17, 19)
		emitter.Speed = NumberRange.new(0)
		emitter.LightInfluence = 0
		emitter.Rotation = NumberRange.new(-5, 5)
		emitter.Parent = node
		emitter:Emit(2)
	end
	cleanup:Add(RunService.PreRender:Connect(function()
		local camera = workspace.CurrentCamera
		if hub.Parent and camera and (hub.Position - camera.CFrame.Position).Magnitude > 30 then
			hub.CFrame = CFrame.new(camera.CFrame.Position)
		end
	end))
end
function SkyLight.Create(cleanup: typeof(Trove.new()), sun: Vector3): (boolean) -> ()
	local original = Lighting:FindFirstChildOfClass("Sky")
	local sky = Instance.new("Sky")
	sky.Name = "PerigeeSky"
	sky.SunAngularSize = 8
	sky.MoonAngularSize = 0
	sky.StarCount = 3000
	cleanup:Add(sky)
	if original then
		original.Parent = nil
	end
	sky.Parent = Lighting
	local dark = sky:Clone()
	dark.Name = "DeepSky"
	dark.SkyboxBk, dark.SkyboxFt, dark.SkyboxUp, dark.SkyboxDn, dark.SkyboxLf, dark.SkyboxRt =
		"", "", "", "", "", ""
	cleanup:Add(dark)
	local hub = Instance.new("Part")
	hub.Name = "CloudPanorama"
	hub.Anchored, hub.CanCollide, hub.CanTouch, hub.CanQuery, hub.CastShadow =
		true, false, false, false, false
	hub.Transparency = 1
	cleanup:Add(hub)
	local fallback = false
	local daylight: { Content } = {}
	local night: { Content } = {}
	local ready = false
	local orbit = false
	local function switch(space: boolean)
		orbit = space
		if fallback then
			hub.Parent = if space then nil else workspace
			sky.Parent = if space then nil else Lighting
			dark.Parent = if space then Lighting else nil
		end
		if ready then
			assign(sky, if space then night else daylight)
		end
	end
	local function bake()
		local black = AssetService:CreateEditableImage({ Size = Vector2.new(2, 2) })
		assert(black, "Orbital sky image unavailable")
		cleanup:Add(function()
			black:Destroy()
		end)
		black:DrawRectangle(
			Vector2.zero,
			Vector2.new(2, 2),
			Color3.fromRGB(3, 5, 11),
			0,
			Enum.ImageCombineType.Overwrite
		)
		for i, frame in dirs do
			local img = AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
			assert(img, "Sky image unavailable")
			cleanup:Add(function()
				img:Destroy()
			end)
			local pixels = buffer.create(size * size * 4)
			local deadline = os.clock() + 0.0008
			for y = 0, size - 1 do
				for x = 0, size - 1 do
					local ray = frame:VectorToWorldSpace(
						Vector3.new(2 * (x + 0.5) / size - 1, 1 - 2 * (y + 0.5) / size, -1).Unit
					)
					local color = skyColor(ray, sun)
					local packed = math.round(color.R * 255)
						+ math.round(color.G * 255) * 256
						+ math.round(color.B * 255) * 65536
						+ 4278190080
					buffer.writeu32(pixels, 4 * (y * size + x), packed)
				end
				if os.clock() >= deadline then
					task.wait()
					deadline = os.clock() + 0.0008
				end
			end
			img:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), pixels)
			daylight[i] = Content.fromObject(img)
			night[i] = Content.fromObject(black)
		end
		ready = true
		switch(orbit)
		if original then
			original.Parent = nil
		end
		sky.Parent = Lighting
	end
	local worker = task.defer(function()
		if not pcall(bake) then
			fallback = true
			switch(orbit)
			local cam = workspace.CurrentCamera
			if cam then
				hub.CFrame = CFrame.new(cam.CFrame.Position)
			end
			panorama(cleanup, sun, hub)
		end
	end)
	cleanup:Add(function()
		if coroutine.status(worker) ~= "dead" then
			task.cancel(worker)
		end
		if original then
			original.Parent = Lighting
		end
	end)
	return switch
end

return SkyLight
