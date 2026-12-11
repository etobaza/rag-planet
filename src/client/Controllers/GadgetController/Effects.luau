--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ballistics = require(ReplicatedStorage.Sandbox.Ballistics)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Out = require(script.Parent.Out)
local Types = require(script.Parent.Types)
local Visuals = require(script.Parent.Visuals)

type State = Types.State

local Effects = {}
local fx = Gadgets.Fx
local boltColor = Color3.fromRGB(205, 225, 255)
local shockColor = Color3.fromRGB(150, 210, 255)
local random = Random.new()
local glowColors: { [number]: Color3 } = {
	[Gadgets.Glows.Shock] = shockColor,
	[Gadgets.Glows.Zombie] = Color3.fromRGB(120, 220, 80),
	[Gadgets.Glows.Poison] = Color3.fromRGB(170, 210, 60),
	[Gadgets.Glows.Sleep] = Color3.fromRGB(110, 140, 255),
	[Gadgets.Glows.Mend] = Color3.fromRGB(150, 240, 180),
	[Gadgets.Glows.Frost] = Color3.fromRGB(190, 225, 245),
}
type Handler = (state: State, subject: Instance?, a: Vector3, b: Vector3) -> ()

local handlers: { [number]: Handler } = {}

local function seedOf(point: Vector3): number
	return math.floor(math.abs(point.X * 7.3 + point.Y * 3.1 + point.Z * 11.7)) % 100000
end

local function owned(part: Instance?): BasePart?
	if part and part:IsA("BasePart") and not part.Anchored and part.ReceiveAge == 0 then
		return part
	end
	return nil
end

local function jag(
	state: State,
	from: Vector3,
	to: Vector3,
	seed: number,
	count: number,
	jitter: number,
	width: number,
	delay: number,
	parts: { BasePart },
	delays: { number }
): { Vector3 }
	local points = Fields.Bolt(from, to, seed, count, jitter)
	for index = 1, #points - 1 do
		local part = Visuals.Segment(state, points[index], points[index + 1], width, boltColor)
		if not part then
			break
		end
		table.insert(parts, part)
		table.insert(delays, delay)
	end
	return points
end

function Effects.Bolt(state: State, sky: Vector3, point: Vector3)
	local seed = seedOf(point)
	local parts, delays = {}, {}
	local main = jag(state, sky, point, seed, 12, 0.55, 0.9, 0, parts, delays)
	local axis = (point - sky).Unit
	local length = (point - sky).Magnitude
	for branch = 1, 3 do
		if #main < 6 then
			break
		end
		local start = main[3 + (seed + branch * 3) % (#main - 5)]
		local side = axis:Cross(Vector3.new(math.cos(seed + branch), 0, math.sin(seed + branch))).Unit
		local finish = start + axis * length * 0.1 + side * length * 0.07
		jag(state, start, finish, seed + branch, 3, 0.7, 0.44, 0.015 * branch, parts, delays)
	end
	table.insert(state.Bolts, { Parts = parts, Born = state.Now, Life = 0.4, Width = delays })
	local near = Out.Near(state, point, Config.Lightning.ShakeRange)
	Visuals.Ring(
		state,
		CFrame.lookAlong(point + Vector3.new(0, 0.3, 0), Vector3.yAxis),
		1,
		12,
		0.35,
		shockColor
	)
	Out.Burst(state, "ArcSparks", point, Vector3.yAxis, 24, 1.6)
	Out.Burst(state, "Arc", point, Vector3.yAxis, 3, 1.6)
	Visuals.Flash(state, 0.32 * math.max(near, 0.35), 0.3)
	Out.Shake(state, 0.7 * near)
	Out.Punch(state, 2 * near)
	Out.Sound(state, "Element", "Thunder", point)
end

handlers[fx.Bolt] = function(state, _subject, a, b)
	Effects.Bolt(state, a, b)
end

handlers[fx.Arc] = function(state, _subject, a, b)
	local parts, delays = {}, {}
	jag(state, a, b, seedOf(b), 6, 0.4, 0.3, 0, parts, delays)
	table.insert(state.Bolts, { Parts = parts, Born = state.Now, Life = 0.25, Width = delays })
	Out.Burst(state, "ArcSparks", b, a - b, 10)
	Out.Sound(state, "Element", "Zap", b)
end

handlers[fx.Twitch] = function(state, subject, a, b)
	if not subject then
		return
	end
	Visuals.Glow(state, subject, shockColor, 0.3)
	Out.Burst(state, "ArcSparks", a, Vector3.yAxis, 8)
	Out.Burst(state, "Arc", a, Vector3.yAxis, 1)
	Out.Sound(state, "Gadget", "TaserPulse", a)
	local spin = Random.new(math.floor(b.X))
	for _, item in subject:GetChildren() do
		local limb = owned(item)
		if limb then
			local kick = Vector3.new(spin:NextNumber(-1, 1), spin:NextNumber(-1, 1), spin:NextNumber(-1, 1))
			limb.AssemblyAngularVelocity += kick * Config.Taser.Kick
		end
	end
end

handlers[fx.Spin] = function(_state, subject, _a, b)
	local torso = owned(subject and subject:FindFirstChild("UpperTorso"))
	if torso then
		torso.AssemblyAngularVelocity += b
	end
end

handlers[fx.Glow] = function(state, subject, a, b)
	if not subject then
		return
	end
	local color = glowColors[math.round(b.X)] or shockColor
	Visuals.Glow(state, subject, color, b.Y)
	Out.Burst(state, "Glints", a, Vector3.yAxis, 8, 1, color)
end

handlers[fx.Scale] = function(state, _subject, a, b)
	local scale = math.max(b.X, 0.05)
	local grow = b.Y > 0.5
	Out.Burst(
		state,
		"Glints",
		a,
		Vector3.yAxis,
		12,
		math.clamp(scale, 0.5, 2),
		if grow then Color3.fromRGB(110, 240, 110) else Color3.fromRGB(180, 100, 250)
	)
	Out.Sound(state, "Gadget", if grow then "Grow" else "Shrink", a, 1, math.clamp(scale ^ -0.5, 0.5, 1.8))
end

handlers[fx.Pop] = function(state, _subject, a, b)
	local gentle = b.X + b.Y + b.Z < 0
	local color = Color3.new(math.abs(b.X), math.abs(b.Y), math.abs(b.Z))
	if gentle then
		Out.Burst(state, "Smoke", a, Vector3.yAxis, 3, 0.4)
		Out.Sound(state, "Gadget", "Deflate", a)
	else
		Out.Burst(state, "Pop", a, Vector3.yAxis, 12, 1, if b.Magnitude > 0.01 then color else nil)
		Out.Sound(state, "Gadget", "Pop", a)
	end
end

local function shotStyle(key: string): (Color3, Vector3, Enum.PartType, Enum.Material, number)
	local dart = Gadgets.Darts[key]
	if dart then
		return dart, Vector3.new(0.12, 0.12, 0.9), Enum.PartType.Block, Enum.Material.SmoothPlastic, 0
	elseif key == "BlackHole" then
		return Color3.fromRGB(12, 8, 20),
			Vector3.one * 1.4,
			Enum.PartType.Ball,
			Enum.Material.SmoothPlastic,
			0
	elseif key == "Lasso" then
		return Config.Rope.Color, Vector3.new(0.2, 3, 3), Enum.PartType.Cylinder, Enum.Material.Fabric, 9
	elseif key == "Banana" then
		return Color3.fromRGB(240, 206, 60),
			Vector3.new(1.1, 0.22, 1.3),
			Enum.PartType.Block,
			Enum.Material.SmoothPlastic,
			8
	end
	return Color3.new(1, 1, 1), Vector3.one * 0.5, Enum.PartType.Ball, Enum.Material.Neon, 0
end

function Effects.Shot(state: State, key: string, origin: Vector3, velocity: Vector3)
	local color, size, shape, material, spin = shotStyle(key)
	local part = Visuals.Ball(state, color, size, shape, material)
	local fall = if key == "BlackHole"
		then 0
		elseif key == "Lasso" then workspace.Gravity * 0.5
		else Ballistics.Fall(key)
	local life = if key == "BlackHole" then 200 / 90 elseif key == "Lasso" then Config.Lasso.Life else 3
	if key == "Banana" then
		local time = 0.45
		fall = workspace.Gravity
		velocity = (velocity - origin) / time + Vector3.yAxis * 0.5 * fall * time
		life = time
	end
	Visuals.Fly(state, part, origin, velocity, fall, life, spin)
end

handlers[fx.Shot] = function(state, subject, a, b)
	local id = subject and subject:GetAttribute("Tool")
	local tool = if type(id) == "number" then Tools.Get(id) else nil
	if tool then
		Effects.Shot(state, tool.Key, a, b)
		Out.Sound(state, "Gadget", "Throw", a)
	end
end

function Effects.Push(state: State, origin: Vector3, direction: Vector3)
	local tangent = math.tan(Config.Push.HalfAngle)
	for index, distance in Config.Push.Rings do
		local frame = CFrame.lookAlong(origin + direction * distance * 0.4, direction)
		Visuals.Ring(
			state,
			frame,
			0.5,
			math.max(1, distance * tangent),
			0.18 + index * 0.06,
			Color3.fromRGB(235, 240, 255)
		)
	end
	Out.Burst(state, "Dust", origin + direction * 3, direction, 10, 1.2)
	Out.Sound(state, "Gadget", "AirBlast", origin)
end

handlers[fx.Push] = function(state, _subject, a, b)
	Effects.Push(state, a, b)
end

handlers[fx.Swap] = function(state, _subject, a, b)
	for _, at in { a, b } do
		Out.Burst(state, "Pop", at + Vector3.new(0, 2, 0), Vector3.yAxis, 14, 1.4, Color3.new(1, 1, 1))
		Out.Burst(state, "Glints", at + Vector3.new(0, 2, 0), Vector3.yAxis, 10, 1.4)
		Out.Sound(state, "Gadget", "Swap", at)
	end
	local ray = Visuals.Ray(state, "SwapRay")
	Visuals.Aim(ray, a + Vector3.new(0, 2, 0), b + Vector3.new(0, 2, 0), state.Now)
	task.delay(0.15, function()
		Visuals.Free(state, ray)
	end)
	Visuals.Flash(state, 0.2 * Out.Near(state, a, 80), 0.2)
end

local function bubble(state: State, character: Instance?, text: string)
	local head = character and character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 48)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	gui.MaxDistance = 120
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 230, 90)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Adornee = head
	gui.Parent = state.Folder
	task.delay(1.6, function()
		gui:Destroy()
	end)
end

handlers[fx.Shout] = function(state, subject, a, b)
	local order = Gadgets.Orders[math.round(b.X)] or "Hey!"
	bubble(state, subject, order)
	local look = if subject and subject:IsA("Model") then subject:GetPivot().LookVector else Vector3.zAxis
	for index = 1, if b.Y > 0.5 then 3 else 2 do
		Visuals.Ring(
			state,
			CFrame.lookAlong(a + look * (2 + index * 3), look),
			0.5,
			2 + index * 2.5,
			0.3 + index * 0.08,
			Color3.fromRGB(255, 240, 180)
		)
	end
	Out.Sound(state, "Gadget", "Megaphone", a, if b.Y > 0.5 then 1.3 else 1)
end

handlers[fx.Snap] = function(state, _subject, a, b)
	Out.Burst(state, "Dust", a, Vector3.yAxis, 4, 0.6)
	if b.Magnitude > 0 then
		Out.Burst(state, "Dust", b, Vector3.yAxis, 4, 0.6)
	end
	Out.Sound(state, "Gadget", "Snap", a)
end

handlers[fx.Launch] = function(state, _subject, a, b)
	Out.Burst(state, "Dust", a, b, 8, 1)
	Out.Sound(state, "Gadget", "Whoosh", a)
end

handlers[fx.Collapse] = function(state, _subject, a, b)
	Out.Burst(state, "Swirl", a, Vector3.yAxis, 16, math.clamp(b.X / 10, 1, 3))
	Visuals.Ring(state, CFrame.lookAlong(a, Vector3.yAxis), b.X, 1, 0.3, Color3.fromRGB(150, 90, 255))
	local near = Out.Near(state, a, 200)
	Out.Shake(state, 0.6 * near)
	Out.Sound(state, "Gadget", "VoidCollapse", a)
end

handlers[fx.Wrap] = function(state, _subject, a, _b)
	Out.Burst(state, "Glints", a, Vector3.yAxis, 10, 1.2)
	Out.Sound(state, "Gadget", "Wrap", a)
end

handlers[fx.Bubble] = function(state, _subject, a, b)
	local pops = math.clamp(math.round(b.X), 1, 5)
	Out.Burst(state, "Pop", a, Vector3.yAxis, pops * 2, 0.4, Color3.new(1, 1, 1))
	for index = 1, pops do
		task.delay(0.05 * (index - 1), function()
			Out.Sound(state, "Gadget", "Bubble", a, 1, random:NextNumber(0.9, 1.35))
		end)
	end
end

handlers[fx.Refused] = function(state, subject, _a, _b)
	if subject and subject == state.Player.Character then
		Out.Sound(state, "UI", "Toast", nil)
	end
end

handlers[fx.Pass] = function(state, _subject, a, b)
	Out.Burst(state, "Sparks", a, b, 12)
	Out.Sound(state, "Gadget", "PortalPass", a)
end

handlers[fx.Slip] = function(state, _subject, a, b)
	Out.Burst(state, "Dust", a, b, 6, 0.8)
	Out.Sound(state, "Gadget", "Slip", a)
end

handlers[fx.Strap] = function(state, _subject, a, _b)
	Out.Burst(state, "Glints", a, Vector3.yAxis, 6)
	Out.Sound(state, "Gadget", "Strap", a)
end

function Effects.Handle(
	state: State,
	kind: number,
	subject: Instance?,
	a: Vector3,
	b: Vector3,
	extra: { [number]: Handler }
)
	local handler = handlers[kind] or extra[kind]
	if handler then
		handler(state, subject, a, b)
	end
	local more = extra[kind]
	if more and more ~= handler then
		more(state, subject, a, b)
	end
end

return Effects
