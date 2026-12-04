--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Flight = require(ReplicatedStorage.World.Flight)
local Body = require(script.Parent.Parent.Body)
local Geometry = require(script.Parent.Parent.Geometry)
local Aim = require(script.Parent.Aim)
local Bursts = require(script.Parent.Bursts)
local Marks = require(script.Parent.Marks)
local Recipes = require(script.Parent.Recipes)
local Shell = require(script.Parent.Shell)
local Sounds = require(script.Parent.Sounds)

export type Context = {
	Bank: Bursts.Bank,
	Marks: Marks.Pool,
	Clock: number,
	Dt: number,
	Scale: number,
	Detail: number,
}
export type Slot = {
	Hull: Part,
	Shell: Shell.Shell,
	Emitters: { [string]: ParticleEmitter },
	Rates: { [string]: number },
	Kick: Attachment,
	Limbs: { Trail },
	Points: { Attachment },
	Wind: Sounds.Voice?,
	Roar: Sounds.Voice?,
	Scrape: Sounds.Voice?,
	Spray: Sounds.Voice?,
	Model: Model?,
	Joints: { BasePart },
	Local: boolean,
	Frame: CFrame,
	Forward: Vector3,
	Speed: number,
	Power: number,
	Air: number,
	Vapor: number,
	Blaze: number,
	Dirt: number,
	Wet: number,
	Skid: number,
	Age: number,
	Armed: boolean,
	Primed: boolean,
	Mark: Vector3?,
	Trailing: boolean,
	Span: number,
	Seen: number,
	Distance: number,
	Moved: boolean,
}

local Rig = {}
local limbNames = { "LeftHand", "RightHand", "LeftFoot", "RightFoot" }
local mach = Flight.Mach
local hidden = CFrame.new(0, -5000, 0)
local limbSide = Vector3.new(0.07, 0, 0)

local function emitters(slot: Slot, group: { [string]: Recipes.Recipe }, parent: Instance)
	for name, recipe in group do
		slot.Emitters[name] = Recipes.Forge(recipe, parent, name)
		slot.Rates[name] = 0
	end
end

local function limbTrail(hull: Part, points: { Attachment }): Trail
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = hull, hull
	table.insert(points, from)
	table.insert(points, to)
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = from, to
	trail.FaceCamera = true
	trail.Lifetime = 0.2
	trail.MinLength = 0.2
	trail.Color = ColorSequence.new(Color3.fromRGB(236, 244, 255))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	trail.LightEmission = 0.4
	trail.LightInfluence = 0.3
	trail.Enabled = false
	trail.Parent = hull
	return trail
end

function Rig.New(parent: Instance, tier: number): Slot
	local hull = Geometry.Part(parent, "Aura", Vector3.new(4, 7, 4), Color3.new(1, 1, 1), hidden)
	hull.Transparency = 1
	hull.CanTouch = false
	local nose = Instance.new("Attachment")
	nose.Name = "Nose"
	nose.Position = Vector3.new(0, 2.6, 0)
	nose.Parent = hull
	local kick = Instance.new("Attachment")
	kick.Name = "Kick"
	kick.Parent = hull
	local slot: Slot = {
		Hull = hull,
		Shell = Shell.New(hull, tier),
		Emitters = {},
		Rates = {},
		Kick = kick,
		Limbs = {},
		Points = {},
		Wind = Sounds.Make("Wind", hull, 30, 700),
		Roar = Sounds.Make("Roar", hull, 40, 1400),
		Scrape = Sounds.Make("Scrape", hull, 30, 600),
		Spray = Sounds.Make("Spray", hull, 30, 700),
		Model = nil,
		Joints = {},
		Local = false,
		Frame = hidden,
		Forward = Vector3.zAxis,
		Speed = 0,
		Power = 0,
		Air = 0,
		Vapor = 0,
		Blaze = 0,
		Dirt = 0,
		Wet = 0,
		Skid = 0,
		Age = 0,
		Armed = true,
		Primed = true,
		Mark = nil,
		Trailing = false,
		Span = 0.2,
		Seen = 0,
		Distance = 0,
		Moved = false,
	}
	emitters(slot, Recipes.Hull, hull)
	emitters(slot, Recipes.Nose, nose)
	emitters(slot, Recipes.Kick, kick)
	for index = 1, #limbNames do
		slot.Limbs[index] = limbTrail(hull, slot.Points)
	end
	return slot
end

function Rig.Bind(slot: Slot, body: Body.Body)
	slot.Model = body.Model
	slot.Local = body.Local
	slot.Speed, slot.Power = body.Speed, body.Power
	slot.Armed = body.Speed < mach
	slot.Primed = body.Power < 0.04
	slot.Age = 0
	slot.Mark = nil
	table.clear(slot.Joints)
	for _, name in limbNames do
		local part = body.Model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(slot.Joints, part)
		end
	end
end

local function rate(slot: Slot, name: string, wanted: number)
	local last = slot.Rates[name]
	local emitter = slot.Emitters[name]
	if wanted < 0.2 then
		if last > 0 then
			slot.Rates[name] = 0
			emitter.Enabled = false
		end
		return
	end
	if last == 0 or math.abs(wanted - last) > math.max(0.5, last * 0.1) then
		slot.Rates[name] = wanted
		emitter.Rate = wanted
		emitter.Enabled = true
	end
end

local function place(slot: Slot, body: Body.Body, dt: number)
	local velocity = body.Velocity
	local magnitude = velocity.Magnitude
	if (body.Root.Position - slot.Frame.Position).Magnitude > math.max(80, magnitude * dt * 4) then
		for _, trail in slot.Limbs do
			trail:Clear()
		end
		Shell.Cut(slot.Shell)
		slot.Mark = nil
	end
	if magnitude > 6 then
		slot.Forward = slot.Forward:Lerp(velocity / magnitude, 0.5).Unit
	end
	slot.Frame = Aim.Around(body.Root.Position, slot.Forward)
	slot.Moved = true
end

local function events(slot: Slot, body: Body.Body, context: Context)
	local at = body.Root.Position
	if slot.Armed and body.Speed >= mach and slot.Speed < mach and slot.Age > 0.25 then
		slot.Armed = false
		Bursts.Boom(context.Bank, at, slot.Forward)
	elseif body.Speed < mach * 0.92 then
		slot.Armed = true
	end
	if slot.Primed and body.Power > 0.04 then
		slot.Primed = false
		Bursts.Ignite(context.Bank, at, slot.Forward, if body.Ground < 30 then body.Surface else nil)
	elseif body.Power < 0.01 then
		slot.Primed = true
	end
end

local function stages(slot: Slot, body: Body.Body?, dt: number)
	local speed = if body then body.Speed else 0
	local power = if body then body.Power else 0
	local blaze = Aim.Ramp(0.8, 0.97, power)
	local vapor = Aim.Ramp(mach * 0.8, mach * 1.02, speed) * (1 - 0.6 * blaze)
	local air = Aim.Ramp(6, 45, speed)
	local near, fast, skid = 0, 0, 0
	if body and body.Ground < 60 then
		near = math.clamp(1 - body.Ground / 40, 0, 1)
		fast = Aim.Ramp(20, 160, speed)
		if body.Ragdoll and body.Ground < 6 then
			skid = math.clamp(speed / 45, 0, 1)
		end
	end
	local wet = body ~= nil and body.Water
	slot.Air = Aim.Approach(slot.Air, air, 4, dt)
	slot.Vapor = Aim.Approach(slot.Vapor, vapor, if vapor > slot.Vapor then 3 else 2, dt)
	slot.Blaze = Aim.Approach(slot.Blaze, blaze, if blaze > slot.Blaze then 1.4 else 2.2, dt)
	slot.Dirt = Aim.Approach(slot.Dirt, if wet then 0 else math.max(near * fast, skid * 0.8), 6, dt)
	slot.Wet = Aim.Approach(slot.Wet, if wet then near * fast else 0, 6, dt)
	slot.Skid = Aim.Approach(slot.Skid, skid, 8, dt)
end

local function limbs(slot: Slot, body: Body.Body?, context: Context)
	local wanted = body ~= nil and context.Detail >= 3 and slot.Air > 0.3 and #slot.Joints == 4
	if wanted ~= slot.Trailing then
		slot.Trailing = wanted
		for _, trail in slot.Limbs do
			trail.Enabled = wanted
		end
	end
	if not wanted or not body then
		return
	end
	local span = math.clamp(50 / math.max(body.Velocity.Magnitude, 1), 0.05, 0.3)
	if math.abs(span - slot.Span) > slot.Span * 0.15 then
		slot.Span = span
		for _, trail in slot.Limbs do
			trail.Lifetime = span
		end
	end
	local frame = slot.Frame
	local points = slot.Points
	for index, joint in slot.Joints do
		local at = frame:PointToObjectSpace(joint.Position)
		points[index * 2 - 1].Position = at - limbSide
		points[index * 2].Position = at + limbSide
	end
end

local function air(slot: Slot, body: Body.Body?, context: Context)
	local scale, detail = context.Scale, context.Detail
	rate(slot, "Streaks", if detail >= 3 then 46 * slot.Air * (1 - 0.5 * slot.Blaze) * scale else 0)
	rate(slot, "Wisps", if detail >= 2 then 40 * slot.Vapor * scale else 0)
	rate(slot, "Tongues", if detail >= 2 then 80 * slot.Blaze * scale else 0)
	rate(slot, "Ball", 36 * slot.Blaze * math.max(scale, 0.5))
	rate(slot, "Glow", 30 * slot.Blaze)
	rate(slot, "Embers", if detail >= 2 then 70 * slot.Blaze * scale else 0)
	limbs(slot, body, context)
end

local function ground(slot: Slot, body: Body.Body?, context: Context)
	local scale = if context.Detail >= 2 then context.Scale else 0
	local pace = if body then 1 + math.clamp(body.Velocity.Magnitude / 700, 0, 1.5) else 1
	local dirt, wet = slot.Dirt * scale * pace, slot.Wet * scale * pace
	rate(slot, "Dust", 44 * dirt)
	rate(slot, "Grit", if slot.Dirt > 0.35 then 22 * dirt else 0)
	rate(slot, "Rooster", 46 * wet)
	rate(slot, "Mist", 14 * wet)
	rate(slot, "Drops", 30 * wet)
	if not body or (dirt < 0.01 and wet < 0.01) then
		slot.Mark = nil
		return
	end
	local flat = Vector3.new(slot.Forward.X, 0, slot.Forward.Z)
	local tilt = Vector3.yAxis * 1.6 - (if flat.Magnitude > 0.05 then flat.Unit else Vector3.zero) * 0.9
	slot.Kick.CFrame = slot.Frame:ToObjectSpace(Aim.Around(body.Surface + Vector3.yAxis * 0.6, tilt.Unit))
	local close = body.Ground < 10 and body.Speed > 45
	if context.Detail < 2 or not (close or slot.Skid > 0.2) then
		slot.Mark = nil
		return
	end
	local surface = body.Surface + Vector3.yAxis * 0.15
	local last = slot.Mark
	local step = math.max(8, body.Velocity.Magnitude / 10)
	local gap = if last then (surface - last).Magnitude else math.huge
	local climb = if last then math.abs(surface.Y - last.Y) else 0
	if gap > step * 4 or climb > 1.5 + gap * 0.08 then
		slot.Mark = surface
	elseif gap >= step and last then
		local low = math.clamp(1 - body.Ground / 10, 0, 1)
		local rush = Aim.Ramp(40, 320, body.Speed)
		local width = if slot.Skid > 0.2 and not close then 2.6 else 4 + 5 * low
		local rise = if not close
			then 0
			elseif body.Water then 6 + 16 * rush
			else (4 + 12 * rush) * math.sqrt(low)
		Marks.Scar(context.Marks, last, surface, width, slot.Blaze, body.Water, rise, context.Clock)
		slot.Mark = surface
	end
end

local function sound(slot: Slot, body: Body.Body?, context: Context)
	local audible = context.Detail >= 2
	local speed = if body then body.Speed else slot.Speed
	local gain = if slot.Local then 1 else 0.85
	local pace = math.clamp(speed / 500, 0, 1)
	Sounds.Mix(
		slot.Wind,
		if audible then gain * slot.Air * (0.3 + 0.7 * math.clamp(speed / 220, 0, 1)) else 0,
		0.75 + 0.55 * pace + 0.1 * slot.Vapor
	)
	Sounds.Mix(slot.Roar, if audible then gain * slot.Blaze else 0, 0.8 + 0.3 * slot.Blaze)
	Sounds.Mix(
		slot.Scrape,
		if audible then gain * math.max(slot.Dirt, slot.Skid) else 0,
		0.8 + 0.5 * math.clamp(speed / 200, 0, 1)
	)
	Sounds.Mix(slot.Spray, if audible then gain * slot.Wet else 0, 0.9 + 0.3 * math.clamp(speed / 300, 0, 1))
end

function Rig.Step(slot: Slot, body: Body.Body?, context: Context)
	local dt = context.Dt
	slot.Age += dt
	slot.Moved = false
	if body then
		place(slot, body, dt)
		events(slot, body, context)
	end
	stages(slot, body, dt)
	air(slot, body, context)
	ground(slot, body, context)
	Shell.Step(slot.Shell, slot.Vapor, slot.Blaze, body and body.Speed / mach or 0, context)
	sound(slot, body, context)
	if body then
		slot.Speed, slot.Power = body.Speed, body.Power
	end
end

function Rig.Settled(slot: Slot): boolean
	return slot.Air < 0.01
		and slot.Vapor < 0.01
		and slot.Blaze < 0.01
		and slot.Dirt < 0.01
		and slot.Wet < 0.01
end

function Rig.Clear(slot: Slot)
	slot.Model = nil
	slot.Air, slot.Vapor, slot.Blaze, slot.Dirt, slot.Wet, slot.Skid = 0, 0, 0, 0, 0, 0
	for name, emitter in slot.Emitters do
		emitter.Enabled = false
		slot.Rates[name] = 0
	end
	for _, trail in slot.Limbs do
		trail.Enabled = false
	end
	slot.Trailing = false
	Shell.Clear(slot.Shell)
	Sounds.Mix(slot.Wind, 0, 1)
	Sounds.Mix(slot.Roar, 0, 1)
	Sounds.Mix(slot.Scrape, 0, 1)
	Sounds.Mix(slot.Spray, 0, 1)
end

function Rig.Collect(slot: Slot, parts: { BasePart }, frames: { CFrame })
	if not slot.Moved then
		return
	end
	table.insert(parts, slot.Hull)
	table.insert(frames, slot.Frame)
end

return Rig
