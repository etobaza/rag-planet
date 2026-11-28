--!strict

local PhysicsService = game:GetService("PhysicsService")
local Pieces = require(script.Parent.Pieces)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Chip = Types.Chip
type Clump = Types.Clump

local Rubble = {}

local splitFlag, stickyFlag, briefFlag, shatterFlag = 1, 2, 4, 8
local cap, lowCap = 320, 120
local stickyCap, lowStickyCap = 160, 60
local fullRange, lowFullRange = 260, 150
local puffRange, lowPuffRange = 520, 300
local tickSeconds = 0.1
local settleSpeed, settleAfter, turnReach = 2.2, 0.5, 4
local landAfter, landSpeed, landDrop = 0.25, 15, 0.55
local debrisLife, shardLife, briefLife, fadeSeconds = 28, 9, 4, 0.6
local groupName, fallbackGroup = "SandboxRubble", "SandboxDebris"
local vectorScale = 1 / 100
local puffs: { [string]: string } = {
	Wood = "Wood",
	WoodPlanks = "Wood",
	Brick = "Brick",
	Metal = "Metal",
	DiamondPlate = "Metal",
	CorrodedMetal = "Metal",
	Ice = "Ice",
	Glass = "Glass",
	Concrete = "Concrete",
	Slate = "Stone",
	Rock = "Stone",
	Granite = "Stone",
	Cobblestone = "Stone",
	Plastic = "Plastic",
	SmoothPlastic = "Plastic",
}
local random = Random.new()

function Rubble.New(): Types.Rubble
	return {
		Chips = {},
		Clumps = {},
		Topples = {},
		Sources = setmetatable({}, { __mode = "k" }) :: any,
		Group = nil,
		Last = os.clock(),
	}
end

local function jitter(size: number): Vector3
	return Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)) * size
end

local function motion(part: BasePart): number
	return math.max(part.AssemblyLinearVelocity.Magnitude, part.AssemblyAngularVelocity.Magnitude * turnReach)
end

local function scan(model: Instance): { [number]: BasePart }
	local found: { [number]: BasePart } = {}
	for _, child in model:GetChildren() do
		local index = child:GetAttribute("Chunk")
		if child:IsA("BasePart") and type(index) == "number" then
			found[index] = child
		end
	end
	return found
end

local function source(rubble: Types.Rubble, model: Instance, index: number): BasePart?
	local map = rubble.Sources[model]
	local part = map and map[index]
	if part and part.Parent == model then
		return part
	end
	map = scan(model)
	rubble.Sources[model] = map
	return map[index]
end

local function oldestFirst(a: Chip, b: Chip): boolean
	if a.Settled ~= b.Settled then
		return a.Settled
	end
	return a.Born < b.Born
end

local function expire(list: { Chip }, first: number, count: number, now: number): number
	local last = math.min(first + count - 1, #list)
	for index = first, last do
		list[index].Life = now - list[index].Born
	end
	return math.max(last - first + 1, 0)
end

local function room(context: Context, wanted: number, sticky: boolean): boolean
	local low = context.Settings.Low
	local limit = if low then lowCap else cap
	local stickyLimit = if low then lowStickyCap else stickyCap
	local now = os.clock()
	local loose: { Chip } = {}
	local stuck: { Chip } = {}
	for _, chip in context.Rubble.Chips do
		if chip.Fade == 0 and now - chip.Born < chip.Life then
			table.insert(if chip.Life == math.huge then stuck else loose, chip)
		end
	end
	table.sort(stuck, oldestFirst)
	local freed = 0
	if sticky and #stuck + wanted > stickyLimit then
		freed = expire(stuck, 1, #stuck + wanted - stickyLimit, now)
	end
	local over = #loose + #stuck - freed + wanted - limit
	if over > 0 then
		table.sort(loose, oldestFirst)
		over -= expire(loose, 1, over, now)
		expire(stuck, freed + 1, over, now)
	end
	return #context.Rubble.Chips + wanted <= limit * 2
end

local function groupFor(context: Context): string
	local rubble = context.Rubble
	if rubble.Group == nil then
		rubble.Group = PhysicsService:IsCollisionGroupRegistered(groupName)
	end
	return if rubble.Group then groupName else fallbackGroup
end

local function puff(context: Context, original: BasePart, velocity: Vector3)
	local up = if velocity.Magnitude > 1 then velocity.Unit else Vector3.yAxis
	local preset = puffs[original.Material.Name] or "Concrete"
	Pieces.Burst(context, preset, original.Position, up, 3, 16, 0.8, original.Color)
end

local function reach(context: Context, original: BasePart): number
	local distance = (original.Position - context.Eye).Magnitude
	local low = context.Settings.Low
	if distance <= (if low then lowFullRange else fullRange) then
		return 2
	end
	return if distance <= (if low then lowPuffRange else puffRange) then 1 else 0
end

local function prepare(part: BasePart, group: string, shadow: boolean)
	local alpha = part:GetAttribute("Alpha")
	for name in part:GetAttributes() do
		part:SetAttribute(name, nil)
	end
	part.Transparency = if type(alpha) == "number" then alpha else 0
	part.CanCollide = true
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = false
	part.CastShadow = shadow and part.CastShadow
	part.CollisionGroup = group
end

local function visual(item: Instance): boolean
	return item:IsA("FaceInstance") or item:IsA("SurfaceAppearance") or item:IsA("DataModelMesh")
end

local function copy(original: BasePart, group: string, shadow: boolean, folder: Instance): { BasePart }
	local root = original:Clone()
	local parts = { root }
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			prepare(item, group, shadow)
			item.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = item
			weld.Parent = item
			table.insert(parts, item)
		elseif not visual(item) then
			item:Destroy()
		end
	end
	prepare(root, group, shadow)
	root.Anchored = true
	root.Parent = folder
	return parts
end

local function track(rubble: Types.Rubble, part: BasePart, model: Instance, life: number, settled: boolean)
	table.insert(rubble.Chips, {
		Part = part,
		Model = model,
		Build = model:GetAttribute("Build"),
		Born = os.clock(),
		Life = life,
		Still = 0,
		Settled = settled,
		Fade = 0,
		Alpha = part.Transparency,
	})
end

local function lifeOf(flags: number, volume: number): number
	if bit32.band(flags, stickyFlag) ~= 0 then
		return math.huge
	elseif bit32.band(flags, briefFlag) ~= 0 then
		return briefLife
	end
	return if volume < 1 then shardLife else debrisLife
end

local function fly(
	context: Context,
	model: Instance,
	list: { BasePart },
	velocity: Vector3,
	spin: Vector3,
	flags: number
)
	local rubble = context.Rubble
	local group = groupFor(context)
	local shadow = not context.Settings.Low
	local now = os.clock()
	local roots: { BasePart } = {}
	local main: BasePart? = nil
	local biggest = -1
	for _, original in list do
		local parts = copy(original, group, shadow, context.Folder)
		local root = parts[1]
		local size = root.Size
		local volume = size.X * size.Y * size.Z
		if volume > biggest then
			main, biggest = root, volume
		end
		table.insert(roots, root)
		local life = lifeOf(flags, volume)
		for _, part in parts do
			track(rubble, part, model, life, false)
		end
	end
	local anchor = main :: BasePart
	local welds: { Instance } = {}
	for _, root in roots do
		if root ~= anchor then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = anchor
			weld.Part1 = root
			weld.Parent = root
			table.insert(welds, weld)
		end
	end
	for _, root in roots do
		root.Anchored = false
	end
	anchor.AssemblyLinearVelocity = velocity
	anchor.AssemblyAngularVelocity = spin
	if #roots > 1 and bit32.band(flags, splitFlag) ~= 0 then
		table.insert(
			rubble.Clumps,
			{ Root = anchor, Parts = roots, Welds = welds, Born = now, Speed = velocity.Magnitude }
		)
	end
end

local function shatter(
	context: Context,
	model: Instance,
	original: BasePart,
	direction: Vector3,
	count: number
)
	local total = if context.Settings.Low then math.ceil(count / 2) else count
	if total <= 0 or not room(context, total, false) then
		return
	end
	local aim = if direction.Magnitude > 0.05 then direction.Unit else Vector3.zero
	local rubble = context.Rubble
	local group = groupFor(context)
	local alpha = original:GetAttribute("Alpha")
	local base = math.min(if type(alpha) == "number" then alpha else 0, 0.7)
	local size = original.Size
	for _ = 1, total do
		local turn = jitter(1)
		local shard = Instance.new("WedgePart")
		shard.Size = (size * random:NextNumber(0.21, 0.44)):Max(Vector3.one * 0.08):Min(Vector3.one * 2.8)
		shard.CFrame = original.CFrame
			* CFrame.new(jitter(0.36) * size)
			* CFrame.Angles(turn.X, turn.Y, turn.Z)
		shard.Material = original.Material
		shard.Color = original.Color
		shard.Transparency = base
		shard.CanQuery = false
		shard.CanTouch = false
		shard.CastShadow = false
		shard.CollisionGroup = group
		shard.Parent = context.Folder
		shard.AssemblyLinearVelocity = aim * random:NextNumber(10, 23) + turn * 7 + Vector3.yAxis * 8
		shard.AssemblyAngularVelocity = turn * 9
		track(rubble, shard, model, random:NextNumber(6, 8), false)
	end
end

local function readVector(bytes: buffer, at: number): Vector3
	return Vector3.new(
		buffer.readi16(bytes, at),
		buffer.readi16(bytes, at + 2),
		buffer.readi16(bytes, at + 4)
	) * vectorScale
end

function Rubble.Spawn(context: Context, model: Instance, groups: buffer)
	local rubble = context.Rubble
	local size = buffer.len(groups)
	local at = 0
	while at + 2 <= size do
		local flags = buffer.readu8(groups, at)
		local stop = at + 2 + buffer.readu8(groups, at + 1)
		if stop + 12 > size then
			return
		end
		local list: { BasePart } = {}
		for offset = at + 2, stop - 1 do
			local part = source(rubble, model, buffer.readu8(groups, offset))
			if part then
				table.insert(list, part)
			end
		end
		local velocity = readVector(groups, stop)
		local spin = readVector(groups, stop + 6)
		at = stop + 12
		local level = if #list > 0 then reach(context, list[1]) else 0
		local full = level == 2
		if level == 0 then
			continue
		elseif full and bit32.band(flags, shatterFlag) ~= 0 then
			shatter(context, model, list[1], velocity, flags // 16)
		elseif full and room(context, #list, bit32.band(flags, stickyFlag) ~= 0) then
			fly(context, model, list, velocity, spin, flags)
		else
			puff(context, list[1], velocity)
		end
	end
end

function Rubble.Anchored(context: Context, model: Instance, indices: buffer): { BasePart }
	local rubble = context.Rubble
	local list: { BasePart } = {}
	for offset = 0, buffer.len(indices) - 1 do
		local part = source(rubble, model, buffer.readu8(indices, offset))
		if part then
			table.insert(list, part)
		end
	end
	if #list == 0 then
		return {}
	elseif not room(context, #list, true) then
		puff(context, list[1], Vector3.zero)
		return {}
	end
	local group = groupFor(context)
	local shadow = not context.Settings.Low
	local roots: { BasePart } = {}
	for _, original in list do
		local parts = copy(original, group, shadow, context.Folder)
		for _, part in parts do
			track(rubble, part, model, math.huge, true)
		end
		table.insert(roots, parts[1])
	end
	return roots
end

local function split(clump: Clump)
	for _, weld in clump.Welds do
		weld:Destroy()
	end
	local base = clump.Root.AssemblyLinearVelocity
	local spread = math.max(4, clump.Speed * 0.3)
	for _, part in clump.Parts do
		if part.Parent and not part.Anchored then
			part.AssemblyLinearVelocity = base + jitter(spread)
			part.AssemblyAngularVelocity = jitter(4)
		end
	end
end

local function stepClumps(rubble: Types.Rubble, now: number)
	local clumps = rubble.Clumps
	for index = #clumps, 1, -1 do
		local clump = clumps[index]
		local root = clump.Root
		local done = root.Parent == nil or root.Anchored
		if not done then
			local speed = motion(root)
			if
				now - clump.Born > landAfter
				and clump.Speed >= landSpeed
				and speed < clump.Speed * landDrop
			then
				split(clump)
				done = true
			else
				clump.Speed = speed
			end
		end
		if done then
			clumps[index] = clumps[#clumps]
			clumps[#clumps] = nil
		end
	end
end

local function stepChips(rubble: Types.Rubble, now: number, dt: number)
	local chips = rubble.Chips
	local floor = workspace.FallenPartsDestroyHeight + 20
	for index = #chips, 1, -1 do
		local chip = chips[index]
		local part = chip.Part
		local age = now - chip.Born
		local gone = part.Parent == nil
		if not gone then
			if
				chip.Fade == 0
				and (chip.Model.Parent == nil or chip.Model:GetAttribute("Build") ~= chip.Build)
			then
				chip.Life = math.min(chip.Life, age)
			end
			if not chip.Settled then
				if part.Anchored then
					chip.Settled = true
				elseif motion(part) < settleSpeed then
					chip.Still += dt
					if chip.Still >= settleAfter then
						chip.Settled = true
						part.Anchored = true
					end
				else
					chip.Still = 0
				end
				if part.Position.Y < floor then
					chip.Life = math.min(chip.Life, age)
				end
			end
			if age >= chip.Life then
				chip.Fade += dt / fadeSeconds
				part.Transparency = chip.Alpha + (1 - chip.Alpha) * math.min(chip.Fade, 1)
				gone = chip.Fade >= 1
			end
		end
		if gone then
			part:Destroy()
			chips[index] = chips[#chips]
			chips[#chips] = nil
		end
	end
end

function Rubble.Step(context: Context)
	local rubble = context.Rubble
	local now = os.clock()
	if #rubble.Chips == 0 then
		rubble.Last = now
		return
	end
	stepClumps(rubble, now)
	local dt = now - rubble.Last
	if dt >= tickSeconds then
		rubble.Last = now
		stepChips(rubble, now, math.min(dt, 0.5))
	end
end

function Rubble.Clear(context: Context)
	local rubble = context.Rubble
	for _, chip in rubble.Chips do
		chip.Part:Destroy()
	end
	table.clear(rubble.Chips)
	table.clear(rubble.Clumps)
	table.clear(rubble.Topples)
	table.clear(rubble.Sources)
end

return Rubble
