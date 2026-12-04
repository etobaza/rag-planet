--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Body = require(script.Parent.Body)
local Geometry = require(script.Parent.Geometry)
local Pace = require(script.Parent.Pace)
local Bursts = require(script.Bursts)
local Marks = require(script.Marks)
local Rig = require(script.Rig)

export type Aura = {
	Root: Folder,
	Slots: { Rig.Slot },
	Bound: { [Model]: Rig.Slot },
	Bank: Bursts.Bank,
	Marks: Marks.Pool,
	Context: Rig.Context,
	Parts: { BasePart },
	Frames: { CFrame },
	Frame: number,
	Busy: number,
}

local Aura = {}
local rooms = { 2, 3, 4 }
local scales = { 0.4, 0.7, 1 }
local reach = 2800
local sea = Planet.RenderHeight + Planet.SeaLevel * Planet.SurfaceScale

local function detail(distance: number): number
	return if distance < 170 then 3 elseif distance < 750 then 2 else 1
end

function Aura.New(parent: Instance): Aura
	local tier = Pace.Tier()
	local root = Instance.new("Folder")
	root.Name = "Aura"
	local anchor = Geometry.Part(root, "Marks", Vector3.one, Color3.new(1, 1, 1), CFrame.identity)
	anchor.Transparency = 1
	anchor.CanTouch = false
	local slots: { Rig.Slot } = {}
	for index = 1, rooms[tier] do
		slots[index] = Rig.New(root, tier)
	end
	local bank = Bursts.New(anchor)
	local marks = Marks.New(anchor, ({ 20, 32, 48 })[tier], ({ 2, 3, 4 })[tier])
	root.Parent = parent
	task.spawn(function()
		ContentProvider:PreloadAsync({ root })
	end)
	return {
		Root = root,
		Slots = slots,
		Bound = {},
		Bank = bank,
		Marks = marks,
		Context = { Bank = bank, Marks = marks, Clock = 0, Dt = 0, Scale = 1, Detail = 1 },
		Parts = {},
		Frames = {},
		Frame = 0,
		Busy = 0,
	}
end

local function release(aura: Aura, slot: Rig.Slot)
	local model = slot.Model
	if model and aura.Bound[model] == slot then
		aura.Bound[model] = nil
	end
	slot.Model = nil
	if Rig.Settled(slot) then
		Rig.Clear(slot)
	end
end

local function claim(aura: Aura, body: Body.Body, distance: number): Rig.Slot?
	local room = math.min(rooms[Pace.Tier()], #aura.Slots)
	local spare: Rig.Slot? = nil
	for index = 1, room do
		local slot = aura.Slots[index]
		if slot.Model == nil and (spare == nil or Rig.Settled(slot)) then
			spare = slot
		end
	end
	if not spare then
		for index = 1, room do
			local slot = aura.Slots[index]
			if
				not slot.Local
				and slot.Distance > distance
				and (spare == nil or slot.Distance > spare.Distance)
			then
				spare = slot
			end
		end
		if spare then
			release(aura, spare)
		end
	end
	if spare then
		Rig.Clear(spare)
		Rig.Bind(spare, body)
		aura.Bound[body.Model] = spare
	end
	return spare
end

local function bind(aura: Aura, bodies: { Body.Body }, eye: Vector3)
	local frame = aura.Frame
	for _, body in bodies do
		local distance = (body.Root.Position - eye).Magnitude
		if distance > reach and not body.Local then
			continue
		end
		local slot = aura.Bound[body.Model] or claim(aura, body, distance)
		if slot then
			slot.Seen, slot.Distance = frame, distance
		end
	end
	for _, slot in aura.Slots do
		if slot.Model and slot.Seen ~= frame then
			release(aura, slot)
		end
	end
end

local function find(bodies: { Body.Body }, model: Model?): Body.Body?
	if not model then
		return nil
	end
	for _, body in bodies do
		if body.Model == model then
			return body
		end
	end
	return nil
end

function Aura.Step(aura: Aura, bodies: { Body.Body }, eye: Vector3, dt: number)
	local context = aura.Context
	context.Clock += dt
	if #bodies == 0 and aura.Busy == 0 and aura.Marks.Live <= 0 then
		return
	end
	debug.profilebegin("Perigee aura")
	aura.Frame += 1
	local bank = aura.Bank
	bank.Frame += 1
	bank.Eye = eye
	local tier = Pace.Tier()
	context.Dt, context.Scale = dt, scales[tier] * Pace.Scale
	bank.Scale = context.Scale
	bind(aura, bodies, eye)
	local parts, frames = aura.Parts, aura.Frames
	table.clear(parts)
	table.clear(frames)
	local busy = 0
	for _, slot in aura.Slots do
		if slot.Model == nil and Rig.Settled(slot) then
			continue
		end
		local body = find(bodies, slot.Model)
		context.Detail = detail(slot.Distance)
		Rig.Step(slot, body, context)
		Rig.Collect(slot, parts, frames)
		if not body and Rig.Settled(slot) then
			Rig.Clear(slot)
		else
			busy += 1
		end
	end
	aura.Busy = busy
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	Marks.Step(aura.Marks, context.Clock)
	debug.profileend()
end

function Aura.Burst(aura: Aura, kind: "Slam" | "Smash", at: Vector3, strength: number)
	local bank, power = aura.Bank, math.clamp(strength, 0, 1)
	local camera = workspace.CurrentCamera
	bank.Frame += 1
	bank.Eye = if camera then camera.CFrame.Position else at
	if kind == "Smash" then
		Bursts.Smash(bank, at, power)
		return
	end
	local wet = math.abs(at.Y - sea) < 6
	Bursts.Slam(bank, at, power, wet)
	if not wet and power > 0.2 then
		Marks.Crater(aura.Marks, at, 6 + 20 * power, power, aura.Context.Clock)
	end
end

function Aura.Breach(
	aura: Aura,
	phase: "Enter" | "Inside" | "Exit",
	at: Vector3,
	forward: Vector3,
	speed: number,
	strength: number,
	wall: Color3
)
	local bank = aura.Bank
	bank.Frame += 1
	if phase == "Enter" then
		Bursts.Breach(bank, at, forward, speed, strength, wall)
	elseif phase == "Exit" then
		Bursts.Burstout(bank, at, forward, speed, strength, wall)
	else
		Bursts.Plough(bank, at, forward, speed, wall)
	end
end

function Aura.Destroy(aura: Aura)
	for _, slot in aura.Slots do
		Rig.Clear(slot)
	end
	table.clear(aura.Bound)
	aura.Root:Destroy()
end

return Aura
