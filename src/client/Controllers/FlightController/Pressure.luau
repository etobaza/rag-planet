--!strict

local Geometry = require(script.Parent.Geometry)
local Pressure = {}

local function sound(parent: Instance, name: string, file: string, volume: number, pitch: number): Sound
	local audio = Instance.new("Sound")
	audio.Name = name
	audio.SoundId = file
	audio.Volume = volume
	audio.PlaybackSpeed = pitch
	audio.Parent = parent
	return audio
end

function Pressure.Create(root: Folder)
	local hub = Geometry.Part(root, "PressureWave", Vector3.one, Color3.new(1, 1, 1), CFrame.identity)
	hub.Transparency = 1
	local nodes: { Attachment } = {}
	local arcs: { Beam } = {}
	for _ = 1, 4 do
		local node = Instance.new("Attachment")
		node.Parent = hub
		table.insert(nodes, node)
	end
	for i, node in nodes do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = node, nodes[i % 4 + 1]
		beam.Segments = 16
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(Color3.fromRGB(255, 227, 184), Color3.fromRGB(230, 246, 255))
		beam.LightEmission = 0.85
		beam.Enabled = false
		beam.Parent = hub
		table.insert(arcs, beam)
	end
	local wind = sound(root, "Slipstream", "rbxasset://sounds/action_falling.ogg", 0, 0.75)
	wind.Looped = true
	wind:Play()
	local boom = sound(root, "PressureReport", "rbxasset://sounds/action_jump_land.mp3", 0.65, 0.46)
	local time, reach, kick, rumble = 2, 0, 0, 0
	local function trigger(origin: Vector3, radius: number, strength: number)
		hub.CFrame = CFrame.new(origin)
		time, reach, kick = 0, radius, math.max(kick, strength)
		boom.Volume = 0.45 * strength
		boom:Play()
	end
	local function update(dt: number, speed: number, air: number): CFrame
		time += dt
		kick *= math.exp(-dt * 5.8)
		rumble *= math.exp(-dt * 1.7)
		local loud = math.clamp(speed / 350, 0, 1) * air
		wind.Volume += (loud * 0.35 - wind.Volume) * (1 - math.exp(-dt * 5))
		wind.PlaybackSpeed = 0.65 + loud * 0.5
		if time < 0.85 or arcs[1].Enabled then
			local a = math.min(1, time / 0.85)
			local radius = (1 - (1 - a) ^ 2) * reach
			for i, node in nodes do
				local angle = (i - 1) * math.pi / 2
				local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
				node.CFrame = CFrame.fromMatrix(outward * radius, tangent, Vector3.yAxis)
				local beam = arcs[i]
				beam.Enabled = a < 1
				beam.CurveSize0, beam.CurveSize1 = radius * 0.552285, radius * 0.552285
				beam.Width0, beam.Width1 = 1.8 + (1 - a) * 6, 1.8 + (1 - a) * 6
				beam.Transparency = NumberSequence.new(0.12 + 0.88 * a)
			end
		end
		local t = os.clock()
		return CFrame.Angles(
			math.sin(t * 67) * kick * 0.016 + math.sin(t * 23) * rumble * 0.007,
			math.sin(t * 19) * rumble * 0.004,
			math.sin(t * 48) * kick * 0.011 + math.sin(t * 29) * rumble * 0.006
		)
	end
	local function jolt(strength: number)
		kick, rumble = math.max(kick, strength), math.max(rumble, strength)
	end
	return { Trigger = trigger, Update = update, Jolt = jolt }
end

return Pressure
