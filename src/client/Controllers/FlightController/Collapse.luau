--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Geometry = require(script.Parent.Geometry)

type Fragment =
	{ Part: Part, Start: Vector3, Velocity: Vector3, Spin: Vector3, Delay: number, Landed: number }
type Burst = {
	Model: Model,
	Time: number,
	Pieces: { Fragment },
	Dust: { Part },
	Origin: Vector3,
	Width: number,
}
type Pool = { Slots: { Burst }, Parts: { BasePart }, Frames: { CFrame } }
local Collapse = {}
local stone = Color3.fromRGB(76, 80, 91)
local glass = Color3.fromRGB(113, 157, 170)
local dustColor = Color3.fromRGB(147, 128, 111)

function Collapse.New(): Pool
	return { Slots = {}, Parts = {}, Frames = {} }
end

local function createSlot(pool: Pool): Burst
	local model = Instance.new("Model")
	model.Name = "StructuralFailure"
	local pieces: { Fragment } = {}
	local dust: { Part } = {}
	for i = 1, 25 do
		local part = Geometry.Part(
			model,
			if i <= 10 then "FloorPlate" else "FacadeShard",
			Vector3.one,
			if i <= 10 then stone else glass,
			CFrame.identity
		)
		table.insert(pieces, {
			Part = part,
			Start = Vector3.zero,
			Velocity = Vector3.zero,
			Spin = Vector3.zero,
			Delay = 0,
			Landed = 0,
		})
	end
	for _ = 1, 6 do
		table.insert(dust, Geometry.Sphere(model, "DustPlume", Vector3.one, dustColor, CFrame.identity))
	end
	local slot = { Model = model, Time = -1, Pieces = pieces, Dust = dust, Origin = Vector3.zero, Width = 0 }
	table.insert(pool.Slots, slot)
	return slot
end

function Collapse.Prepare(pool: Pool)
	if #pool.Slots < 6 then
		createSlot(pool)
	end
end

local function acquire(pool: Pool): Burst?
	for _, slot in pool.Slots do
		if slot.Time < 0 then
			return slot
		end
	end
	return if #pool.Slots < 6 then createSlot(pool) else nil
end

function Collapse.Emit(pool: Pool, parent: Instance, city: number, x: number, z: number)
	local slot = acquire(pool)
	if not slot then
		return
	end
	local w, h, d, noise = Layout.Tower(x, z, Planet.Cities[city].Seed)
	local s = Planet.SurfaceScale
	local origin = Vector3.new(x * Planet.Cell * s, Planet.RenderHeight, z * Planet.Cell * s)
	local random = Random.new((x + 61) * 191 + (z + 61) * 389)
	slot.Time, slot.Origin, slot.Width = 0, origin, w * s
	slot.Model.Parent = parent
	for i, item in slot.Pieces do
		local slab = i <= 10
		local level = if slab then (i - 0.5) / 10 else random:NextNumber(0.14, 0.96)
		local side = random:NextUnitVector()
		local offset = if slab then Vector3.zero else Vector3.new(side.X * w * 0.47, 0, side.Z * d * 0.47)
		item.Start = origin + (offset + Vector3.yAxis * h * level) * s
		item.Velocity = (side * (if slab then 14 else 70) + Vector3.yAxis * (if slab then 3 else 23)) * s
		item.Spin = side * (if slab then 0.48 else 3.8)
		item.Delay = if slab then level * 0.38 else 0
		item.Part.Size = (
			if slab
				then Vector3.new(w * (1 - level * 0.15), h * 0.095, d)
				else Vector3.new(1.5, random:NextNumber(2, 9), random:NextNumber(2, 6))
		) * s
		local floor = Planet.RenderHeight + item.Part.Size.Y * 0.28
		local drop = math.max(0, item.Start.Y - floor)
		item.Landed = (item.Velocity.Y + math.sqrt(item.Velocity.Y ^ 2 + 4 * 185 * drop)) / 370
		item.Part.Color = if slab then stone:Lerp(glass, noise * 0.63 + 0.12 * (i % 2)) else glass
		item.Part.Transparency = 0
		item.Part.CFrame = CFrame.new(item.Start)
	end
	for _, puff in slot.Dust do
		puff.Transparency = 1
	end
end

function Collapse.Update(pool: Pool, dt: number)
	table.clear(pool.Parts)
	table.clear(pool.Frames)
	for _, slot in pool.Slots do
		if slot.Time < 0 then
			continue
		end
		slot.Time += dt
		local t = slot.Time
		if t > 3.7 then
			slot.Time = -1
			slot.Model.Parent = nil
			continue
		end
		for _, item in slot.Pieces do
			local age = math.max(0, t - item.Delay)
			if t > 2.8 then
				item.Part.Transparency = math.min(1, (t - 2.8) / 0.9)
			end
			if age == 0 or t - dt > item.Delay + item.Landed then
				continue
			end
			local travel = math.min(age, item.Landed)
			local pos = item.Start + item.Velocity * travel - Vector3.yAxis * 185 * travel ^ 2
			local spin = item.Spin * travel
			table.insert(pool.Parts, item.Part)
			table.insert(pool.Frames, CFrame.new(pos) * CFrame.Angles(spin.X, spin.Y, spin.Z))
		end
		for i, puff in slot.Dust do
			local age = math.max(0, t - 0.10 * i)
			local radius = (0.3 + math.sqrt(age) * 0.7) * slot.Width
			local dir = Vector3.new(math.cos(i * 2.4), 0, math.sin(i * 2.4))
			puff.Size = Vector3.new(radius, 0.40 * radius, radius)
			puff.Transparency = 1 - math.min(age * 2, 0.54) * math.clamp(1 - (age - 1) / 2.3, 0, 1)
			table.insert(pool.Parts, puff)
			table.insert(
				pool.Frames,
				CFrame.new(slot.Origin + dir * radius * 0.63 + Vector3.yAxis * radius * 0.12)
			)
		end
	end
	if #pool.Parts > 0 then
		workspace:BulkMoveTo(pool.Parts, pool.Frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Collapse.Destroy(pool: Pool)
	for _, slot in pool.Slots do
		slot.Model:Destroy()
	end
end

return Collapse
