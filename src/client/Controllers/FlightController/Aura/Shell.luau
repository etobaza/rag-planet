--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)

type Ring = {
	Beams: { Beam },
	Fronts: { Attachment },
	Tails: { Attachment },
	Level: number,
	Grow: number,
	Stretch: number,
}
type Stage = { Clock: number, Detail: number }
export type Shell = {
	Cone: Ring,
	Sheath: Ring,
	Light: PointLight,
	Fire: Trail,
	Smoke: Trail,
	FireLevel: number,
	Smoking: boolean,
	Lit: boolean,
	Seed: number,
	Tier: number,
}

local Shell = {}
local steps = 12

local function levels(keys: { number }): { NumberSequence }
	local made: { NumberSequence } = {}
	for level = 0, steps do
		local strength = level / steps
		local points: { NumberSequenceKeypoint } = {}
		for at = 1, #keys, 2 do
			table.insert(points, NumberSequenceKeypoint.new(keys[at], 1 - (1 - keys[at + 1]) * strength))
		end
		made[level + 1] = NumberSequence.new(points)
	end
	return made
end

local vaporLevels = levels({ 0, 0.4, 0.04, 0, 0.3, 0.18, 0.7, 0.62, 1, 1 })
local plasmaLevels = levels({ 0, 0.35, 0.12, 0, 0.5, 0.3, 1, 1 })
local fireLevels = levels({ 0, 0.05, 0.15, 0.15, 0.6, 0.65, 1, 1 })
local fireColor = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 222)),
	ColorSequenceKeypoint.new(0.12, Color3.fromRGB(255, 184, 76)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(240, 92, 32)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(96, 40, 30)),
})
local plasmaColor = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 232)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 196, 96)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 106, 34)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 44, 22)),
})

local function ring(
	hull: Part,
	count: number,
	texture: string,
	speed: number,
	color: ColorSequence,
	glow: number
): Ring
	local made: Ring = { Beams = {}, Fronts = {}, Tails = {}, Level = 0, Grow = -1, Stretch = -1 }
	for index = 1, count do
		local front, tail = Instance.new("Attachment"), Instance.new("Attachment")
		front.Parent, tail.Parent = hull, hull
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = front, tail
		beam.FaceCamera = false
		beam.Segments = 1
		beam.Texture = texture
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = speed * (0.8 + 0.4 * ((index * 0.618) % 1))
		beam.Color = color
		beam.LightEmission = glow
		beam.LightInfluence = 1 - glow
		beam.Enabled = false
		beam.Parent = hull
		made.Beams[index], made.Fronts[index], made.Tails[index] = beam, front, tail
	end
	return made
end

local function shape(item: Ring, ahead: number, near: number, behind: number, far: number)
	local count = #item.Beams
	local overlap = 2 * math.pi / count * 1.3
	for index = 1, count do
		local turn = (index - 0.5) / count * 2 * math.pi
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local side = Vector3.new(-math.sin(turn), 0, math.cos(turn))
		local front = out * near + Vector3.yAxis * ahead
		local tail = out * far + Vector3.yAxis * behind
		local axis = (tail - front).Unit
		item.Fronts[index].CFrame = CFrame.fromMatrix(front, axis, side)
		item.Tails[index].CFrame = CFrame.fromMatrix(tail, axis, side)
		item.Beams[index].Width0 = near * overlap
		item.Beams[index].Width1 = far * overlap
	end
end

local function show(item: Ring, level: number, sequences: { NumberSequence })
	if level == item.Level then
		return
	end
	local visible = level > 0
	for _, beam in item.Beams do
		beam.Transparency = sequences[level + 1]
		if (item.Level > 0) ~= visible then
			beam.Enabled = visible
		end
	end
	item.Level = level
end

local function trail(hull: Part, offset: number, back: number): Trail
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Position, to.Position = Vector3.new(-offset, back, 0), Vector3.new(offset, back, 0)
	from.Parent, to.Parent = hull, hull
	local made = Instance.new("Trail")
	made.Attachment0, made.Attachment1 = from, to
	made.FaceCamera = true
	made.MinLength = 1
	made.TextureMode = Enum.TextureMode.Stretch
	made.Enabled = false
	made.Parent = hull
	return made
end

function Shell.New(hull: Part, tier: number): Shell
	local heart = Instance.new("Attachment")
	heart.Name = "Heart"
	heart.Position = Vector3.new(0, 1.5, 0)
	heart.Parent = hull
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 70)
	light.Shadows = false
	light.Enabled = false
	light.Parent = heart
	local fire = trail(hull, 1.3, -2.4)
	fire.Lifetime = 0.45
	fire.Texture = Images.Flight.Plasma
	fire.Color = fireColor
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Brightness = 2
	fire.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 1.8),
		NumberSequenceKeypoint.new(1, 2.6),
	})
	local smoke = trail(hull, 1.8, -3)
	smoke.Lifetime = 2.2
	smoke.Texture = Images.Flight.Vapor
	smoke.Color = ColorSequence.new(Color3.fromRGB(92, 86, 82), Color3.fromRGB(156, 150, 144))
	smoke.LightInfluence = 1
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.08, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.WidthScale =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 5) })
	local beams = ({ 6, 8, 10 })[tier]
	return {
		Cone = ring(
			hull,
			beams,
			Images.Flight.Vapor,
			1.2,
			ColorSequence.new(Color3.fromRGB(238, 245, 255)),
			0.35
		),
		Sheath = ring(hull, beams - 2, Images.Flight.Plasma, 2.4, plasmaColor, 0.5),
		Light = light,
		Fire = fire,
		Smoke = smoke,
		FireLevel = 0,
		Smoking = false,
		Lit = false,
		Seed = math.random() * 100,
		Tier = tier,
	}
end

local function cone(shell: Shell, vapor: number, speed: number, stage: Stage)
	local item = shell.Cone
	local flicker = 0.78 + 0.44 * (math.noise(stage.Clock * 11, shell.Seed) + 0.5)
	local level = math.round(math.clamp(vapor * flicker, 0, 1) * steps)
	if level > 0 then
		local grow = 0.55 + 0.45 * vapor
		local stretch = math.clamp(speed, 0.8, 2.5)
		if math.abs(grow - item.Grow) > 0.02 or math.abs(stretch - item.Stretch) > 0.04 then
			item.Grow, item.Stretch = grow, stretch
			local length = 9.5 * grow * (1 + 0.35 * math.clamp(stretch - 1, 0, 1.5))
			shape(item, 1.6, 1.2, 1.6 - length, 1.2 + length * 0.48 / math.max(stretch, 1))
		end
	end
	show(item, level, vaporLevels)
end

local function sheath(shell: Shell, blaze: number, stage: Stage)
	local item = shell.Sheath
	local flicker = 0.8 + 0.4 * (math.noise(stage.Clock * 17, shell.Seed + 7) + 0.5)
	local level = math.round(math.clamp(blaze * flicker, 0, 1) * steps)
	if level > 0 and math.abs(blaze - item.Grow) > 0.03 then
		item.Grow = blaze
		shape(item, 3.6, 0.9, -4, 2.4 * (0.6 + 0.4 * blaze))
	end
	show(item, level, plasmaLevels)
	local lit = blaze > 0.05 and stage.Detail >= 3
	if lit ~= shell.Lit then
		shell.Lit = lit
		shell.Light.Enabled = lit
	end
	if lit then
		shell.Light.Brightness = 3 * blaze * flicker
		shell.Light.Range = 26 + 30 * blaze
	end
end

local function trails(shell: Shell, blaze: number)
	local level = math.round(blaze * steps)
	if level ~= shell.FireLevel then
		shell.Fire.Transparency = fireLevels[level + 1]
		if (shell.FireLevel > 0) ~= (level > 0) then
			shell.Fire.Enabled = level > 0
		end
		shell.FireLevel = level
	end
	local smoking = blaze > 0.35 and shell.Tier >= 2
	if smoking ~= shell.Smoking then
		shell.Smoking = smoking
		shell.Smoke.Enabled = smoking
	end
end

function Shell.Step(shell: Shell, vapor: number, blaze: number, speed: number, stage: Stage)
	cone(shell, vapor, speed, stage)
	sheath(shell, blaze, stage)
	trails(shell, blaze)
end

function Shell.Cut(shell: Shell)
	shell.Fire:Clear()
	shell.Smoke:Clear()
end

function Shell.Clear(shell: Shell)
	show(shell.Cone, 0, vaporLevels)
	show(shell.Sheath, 0, plasmaLevels)
	shell.Lit, shell.Smoking, shell.FireLevel = false, false, 0
	shell.Light.Enabled, shell.Fire.Enabled, shell.Smoke.Enabled = false, false, false
end

return table.freeze(Shell)
