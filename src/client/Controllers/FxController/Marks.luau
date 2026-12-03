--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Cues = require(script.Parent.Cues)
local Emitters = require(script.Parent.Emitters)
local Flats = require(script.Parent.Flats)
local GoreRules = require(script.Parent.GoreRules)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Tint = Types.Tint
type FlatKind = Types.FlatKind

local Marks = {}
local reach = 400
local dripSeconds = 4
local random = Random.new()
local bruiseColor = Color3.fromRGB(122, 77, 224)
local pink = Color3.fromRGB(226, 200, 188)
local brown = Color3.fromRGB(92, 60, 42)
local char = Color3.fromRGB(24, 22, 22)
local frost = Color3.fromRGB(176, 214, 238)
local olive = Color3.fromRGB(96, 122, 78)
local hotPink = Color3.fromRGB(236, 150, 176)
local ivory = Color3.fromRGB(232, 222, 196)
local rotten = Color3.fromRGB(84, 92, 50)
local gauze = Color3.fromRGB(236, 232, 222)
local wood = Color3.fromRGB(176, 140, 96)
local levelNames: { [number]: string } = {
	[Wire.Burn] = "Burn",
	[Wire.Chill] = "Chill",
	[Wire.Poison] = "Poison",
	[Wire.Fumes] = "Fumes",
	[Wire.Scald] = "Scald",
	[Wire.Corrode] = "Corrode",
	[Wire.Infect] = "Infect",
}

function Marks.New(): Types.Marks
	return { Live = {}, Tints = {}, Drips = {}, Clock = 0 }
end

local function face(part: BasePart, offset: Vector3): Vector3
	local half = part.Size * 0.5
	local x, y, z = math.abs(offset.X) / half.X, math.abs(offset.Y) / half.Y, math.abs(offset.Z) / half.Z
	if x >= y and x >= z then
		return Vector3.xAxis * (if offset.X < 0 then -1 else 1)
	elseif y >= z then
		return Vector3.yAxis * (if offset.Y < 0 then -1 else 1)
	end
	return Vector3.zAxis * (if offset.Z < 0 then -1 else 1)
end

local function across(normal: Vector3): Vector3
	local other = if math.abs(normal.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	return other:Cross(normal).Unit
end

local function long(part: BasePart): (Vector3, number, number)
	local size = part.Size
	if size.Y >= size.X and size.Y >= size.Z then
		return Vector3.yAxis, size.Y, math.min(size.X, size.Z)
	elseif size.X >= size.Z then
		return Vector3.xAxis, size.X, math.min(size.Y, size.Z)
	end
	return Vector3.zAxis, size.Z, math.min(size.X, size.Y)
end

local function evict(context: Context, index: number, seconds: number)
	local mark = table.remove(context.Marks.Live, index) :: Types.Mark
	Flats.Fade(context.Flats, mark.Parts, seconds, context.Now)
end

local function add(context: Context, host: BasePart, kind: number, parts: { BasePart })
	local live = context.Marks.Live
	local cap = if context.Settings.Low then 90 else 180
	while #live + 1 > cap do
		evict(context, 1, GoreRules.FadeSeconds)
	end
	table.insert(live, { Parts = parts, Host = host, Born = context.Now, Kind = kind })
end

local function weld(
	context: Context,
	shape: FlatKind,
	host: BasePart,
	frame: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): BasePart
	return Flats.Weld(context.Flats, shape, host, frame, size, color, material)
end

local function skin(part: BasePart, offset: Vector3): (Vector3, Vector3)
	local half = part.Size * 0.5
	local round = GoreRules.Rounds[part.Name] or GoreRules.LimbRound
	local x, y, z, nx, ny, nz = GoreRules.Rounded(half.X, half.Y, half.Z, offset.X, offset.Y, offset.Z, round)
	return Vector3.new(x, y, z), Vector3.new(nx, ny, nz)
end

local function hole(context: Context, part: BasePart, offset: Vector3, scale: number, kind: number)
	local point, normal = skin(part, offset)
	local thin = math.min(part.Size.X, part.Size.Y, part.Size.Z)
	local core = GoreRules.HoleSize(30) * scale * random:NextNumber(0.85, 1.15)
	local size = math.min(core / GoreRules.HoleCore, thin * 1.1)
	local spin = CFrame.Angles(random:NextNumber(0, math.pi * 2), 0, 0)
	local frame = CFrame.fromMatrix(point + normal * 0.012, normal, across(normal)) * spin
	local exit = kind == Wire.Exit
	local sheet = Flats.Sheet(
		context.Flats,
		part,
		frame,
		size,
		context.Settings.Goo,
		if exit then 1 else 0,
		if exit then 1 else 0
	)
	add(context, part, kind, { sheet })
end

local function slash(context: Context, part: BasePart, offset: Vector3)
	local point, normal = skin(part, offset)
	local spin = CFrame.fromAxisAngle(normal, random:NextNumber(0, math.pi))
	local along = spin:VectorToWorldSpace(across(normal))
	local length = GoreRules.SlashLength(40) * random:NextNumber(0.8, 1.15)
	local frame = CFrame.fromMatrix(point + normal * 0.012, normal, along)
	local sheet =
		Flats.Sheet(context.Flats, part, frame, length / GoreRules.SlashSpan, context.Settings.Goo, 0, 1)
	add(context, part, Wire.Slash, { sheet })
end

local function drip(context: Context, part: BasePart, offset: Vector3)
	local cap = if context.Settings.Low then 4 else 8
	if #context.Marks.Drips >= cap then
		return
	end
	local slot = Emitters.Hold(context, "GooDrip", part, CFrame.new(offset))
	table.insert(context.Marks.Drips, {
		Slot = slot,
		Until = context.Now + dripSeconds,
		Next = context.Now + random:NextNumber(0.5, 1),
		Host = part,
	})
end

local function stump(context: Context, part: BasePart, offset: Vector3)
	local axis = if offset.Magnitude > 0.05 then face(part, offset) else Vector3.yAxis
	local size = part.Size
	local section = if math.abs(axis.Y) > 0.5
		then math.min(size.X, size.Z)
		elseif math.abs(axis.X) > 0.5 then math.min(size.Y, size.Z)
		else math.min(size.X, size.Y)
	local width = section * 0.96
	local frame = CFrame.fromMatrix(offset - axis * 0.05, axis, across(axis))
	local cap = weld(context, "Disc", part, frame, Vector3.new(0.16, width, width), context.Settings.Goo)
	local core = weld(
		context,
		"Disc",
		part,
		frame * CFrame.new(0.012, 0, 0),
		Vector3.new(0.16, width * 0.55, width * 0.55),
		context.Settings.Dark
	)
	add(context, part, Wire.Stump, { cap, core })
	drip(context, part, offset)
end

local function wrapped(context: Context, part: BasePart, kind: number): boolean
	for _, mark in context.Marks.Live do
		if mark.Host == part and mark.Kind == kind then
			return true
		end
	end
	return false
end

local function bandage(context: Context, part: BasePart)
	if wrapped(context, part, Wire.Bandage) then
		return
	end
	local axis, length = long(part)
	local size = part.Size * 1.08
	size = size - axis * (size:Dot(axis) - length * 0.42)
	local band = weld(context, "Block", part, CFrame.identity, size, gauze, Enum.Material.Fabric)
	add(context, part, Wire.Bandage, { band })
end

local function splint(context: Context, part: BasePart)
	if wrapped(context, part, Wire.Splint) then
		return
	end
	local axis, length, thick = long(part)
	local side = if math.abs(axis.X) > 0.5 then Vector3.zAxis else Vector3.xAxis
	local reachOut = part.Size:Dot(side) * 0.5 + 0.04
	local stick = side * 0.08 + axis * length * 0.85 + side:Cross(axis):Abs() * 0.16
	local left = weld(context, "Block", part, CFrame.new(side * reachOut), stick, wood, Enum.Material.Wood)
	local right = weld(context, "Block", part, CFrame.new(-side * reachOut), stick, wood, Enum.Material.Wood)
	local strap = part.Size + side * 0.2 + side:Cross(axis):Abs() * 0.06
	strap = strap - axis * (strap:Dot(axis) - math.max(thick * 0.25, 0.18))
	local band = weld(context, "Block", part, CFrame.identity, strap, gauze, Enum.Material.Fabric)
	add(context, part, Wire.Splint, { left, right, band })
end

local function clean(context: Context, part: BasePart)
	local live = context.Marks.Live
	for index = #live, 1, -1 do
		if live[index].Host == part then
			evict(context, index, GoreRules.FadeSeconds)
		end
	end
end

local function tintFor(context: Context, model: Model): Tint
	local tint = context.Marks.Tints[model]
	if tint then
		return tint
	end
	local parts: { BasePart } = {}
	local base: { [BasePart]: Color3 } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
			table.insert(parts, child)
			base[child] = child.Color
		end
	end
	local made: Tint = {
		Model = model,
		Parts = parts,
		Base = base,
		Material = {},
		Bruise = {},
		Levels = {},
		Applied = {},
		Iced = false,
		InfectedAt = nil,
	}
	context.Marks.Tints[model] = made
	return made
end

local function level(tint: Tint, name: string): number
	return tint.Levels[name] or 0
end

local function burned(color: Color3, burn: number): Color3
	local stage, fraction = GoreRules.Segment(burn, GoreRules.BurnStops)
	if stage == 0 then
		return color:Lerp(pink, fraction)
	elseif stage == 1 then
		return pink:Lerp(brown, fraction)
	elseif stage == 2 then
		return brown:Lerp(char, fraction)
	end
	return char
end

local function shade(tint: Tint, part: BasePart): Color3
	local color = tint.Base[part]
	local bruise = GoreRules.Bruise(tint.Bruise[part] or 0)
	if bruise > 0 then
		color = color:Lerp(bruiseColor, bruise)
	end
	local burn = level(tint, "Burn")
	if burn > 0 then
		color = burned(color, burn)
	end
	local charred = level(tint, "Char")
	if charred > 0 then
		color = color:Lerp(char, 0.92 * math.min(charred / 60, 1))
	end
	local chill = level(tint, "Chill")
	if chill > 0 then
		color = color:Lerp(frost, 0.85 * math.min(chill / 100, 1))
	end
	local infection = if tint.InfectedAt then level(tint, "Infect") / 100 else 0
	local sick = math.max(
		0.28 * math.min(level(tint, "Poison") / 100, 1),
		0.5 * math.min(level(tint, "Fumes") / 100, 1),
		infection,
		if level(tint, "Zombie") > 0 then 0.9 else 0
	)
	if sick > 0 then
		color = color:Lerp(olive, sick)
	end
	local scald = level(tint, "Scald")
	if scald > 0 then
		color = color:Lerp(hotPink, 0.88 * math.min(scald / 60, 1))
	end
	local acid = math.max(level(tint, "Corrode"), level(tint, "Acid"))
	if acid > 0 then
		local stage, fraction = GoreRules.Segment(acid, GoreRules.AcidStops)
		color = if stage == 0
			then color:Lerp(ivory, fraction * 0.8)
			elseif stage == 1 then ivory:Lerp(rotten, fraction):Lerp(color, 0.2)
			else rotten
	end
	return color
end

local function paint(tint: Tint, only: BasePart?)
	if only then
		if only.Parent == tint.Model then
			only.Color = shade(tint, only)
		end
		return
	end
	for _, part in tint.Parts do
		part.Color = shade(tint, part)
	end
	for name, value in tint.Levels do
		tint.Applied[name] = value
	end
end

function Marks.Level(context: Context, model: Model, name: string, value: number)
	local clamped = math.max(value, 0)
	if clamped == 0 and not context.Marks.Tints[model] then
		return
	end
	local tint = tintFor(context, model)
	tint.Levels[name] = clamped
	if name == "Infect" then
		if clamped > 0 and not tint.InfectedAt then
			tint.InfectedAt = context.Now
		elseif clamped <= 0 then
			tint.InfectedAt = nil
		end
	end
	local applied = tint.Applied[name] or 0
	if math.abs(clamped - applied) >= 2 or (clamped == 0) ~= (applied == 0) then
		paint(tint, nil)
	end
end

function Marks.Base(context: Context, model: Model, color: Color3)
	local tint = context.Marks.Tints[model]
	if not tint then
		return
	end
	for _, part in tint.Parts do
		tint.Base[part] = color
	end
	paint(tint, nil)
end

function Marks.Ice(context: Context, model: Model, on: boolean)
	local tint = tintFor(context, model)
	if tint.Iced == on then
		return
	end
	tint.Iced = on
	for _, part in tint.Parts do
		if on then
			tint.Material[part] = part.Material
			part.Material = Enum.Material.Ice
		elseif tint.Material[part] then
			part.Material = tint.Material[part]
		end
	end
	Marks.Level(context, model, "Chill", if on then 100 else 0)
end

function Marks.Bruise(context: Context, part: BasePart, power: number)
	local model = part.Parent
	if not model or not model:IsA("Model") then
		return
	end
	local tint = tintFor(context, model)
	if not tint.Base[part] then
		return
	end
	local before = tint.Bruise[part] or 0
	local after = before + power
	tint.Bruise[part] = after
	if GoreRules.Bruise(after) ~= GoreRules.Bruise(before) then
		paint(tint, part)
	end
end

function Marks.Apply(context: Context, part: BasePart, kind: number, offset: Vector3)
	if (part.Position - context.Eye).Magnitude > reach then
		return
	end
	local name = levelNames[kind]
	local model = part.Parent
	if name then
		if model and model:IsA("Model") then
			Marks.Level(context, model, name, offset.X)
		end
	elseif kind == Wire.Wound then
		hole(context, part, offset, 1, kind)
	elseif kind == Wire.Exit then
		hole(context, part, offset, 1.45, kind)
	elseif kind == Wire.Slash then
		slash(context, part, offset)
	elseif kind == Wire.Stump then
		stump(context, part, offset)
	elseif kind == Wire.Bandage then
		bandage(context, part)
	elseif kind == Wire.Splint then
		splint(context, part)
	elseif kind == Wire.Clean then
		clean(context, part)
	elseif kind == Wire.Bruise then
		if model and model:IsA("Model") then
			local tint = tintFor(context, model)
			if tint.Base[part] then
				tint.Bruise[part] = math.max(offset.X, 0)
				paint(tint, part)
			end
		end
	end
end

function Marks.Recolor(context: Context)
	for _, mark in context.Marks.Live do
		if mark.Kind == Wire.Stump then
			mark.Parts[1].Color = context.Settings.Goo
			mark.Parts[2].Color = context.Settings.Dark
		elseif mark.Kind == Wire.Wound or mark.Kind == Wire.Exit or mark.Kind == Wire.Slash then
			Flats.Tint(context.Flats, mark.Parts[1], context.Settings.Goo)
		end
	end
end

local function sweep(context: Context)
	local state = context.Marks
	local live = state.Live
	for index = #live, 1, -1 do
		if live[index].Host.Parent == nil then
			evict(context, index, 0.05)
		end
	end
	for model, tint in state.Tints do
		if model.Parent == nil then
			state.Tints[model] = nil
		elseif tint.InfectedAt then
			local ramp = GoreRules.Infection(context.Now - tint.InfectedAt) * 100
			if math.abs(ramp - (tint.Applied.Infect or 0)) >= 2 then
				tint.Levels.Infect = ramp
				paint(tint, nil)
			end
		end
	end
end

function Marks.Step(context: Context, dt: number)
	local state = context.Marks
	local drips = state.Drips
	local now = context.Now
	for index = #drips, 1, -1 do
		local item = drips[index]
		if now >= item.Until or item.Host.Parent == nil then
			Emitters.Free(context, item.Slot)
			drips[index] = drips[#drips]
			drips[#drips] = nil
		elseif now >= item.Next then
			item.Next = now + random:NextNumber(0.5, 1)
			context.Audio:Play(Cues.Drip, item.Host, 0.6)
		end
	end
	state.Clock += dt
	if state.Clock >= 0.25 then
		state.Clock = 0
		sweep(context)
	end
end

local function restoreTint(tint: Tint)
	for _, part in tint.Parts do
		if part.Parent == tint.Model then
			part.Color = tint.Base[part]
			if tint.Iced and tint.Material[part] then
				part.Material = tint.Material[part]
			end
		end
	end
end

function Marks.Restore(context: Context, model: Model)
	local state = context.Marks
	local live, drips = state.Live, state.Drips
	for index = #live, 1, -1 do
		if live[index].Host.Parent == model then
			evict(context, index, 0.05)
		end
	end
	for index = #drips, 1, -1 do
		if drips[index].Host.Parent == model then
			Emitters.Free(context, drips[index].Slot)
			drips[index] = drips[#drips]
			drips[#drips] = nil
		end
	end
	local tint = state.Tints[model]
	if tint then
		state.Tints[model] = nil
		restoreTint(tint)
	end
end

function Marks.Drop(context: Context, part: BasePart)
	local state = context.Marks
	local live, drips = state.Live, state.Drips
	for index = #live, 1, -1 do
		if live[index].Host == part then
			evict(context, index, 0.05)
		end
	end
	for index = #drips, 1, -1 do
		if drips[index].Host == part then
			Emitters.Free(context, drips[index].Slot)
			drips[index] = drips[#drips]
			drips[#drips] = nil
		end
	end
end

function Marks.Clear(context: Context)
	local state = context.Marks
	for _, item in state.Drips do
		Emitters.Free(context, item.Slot)
	end
	for _, tint in state.Tints do
		restoreTint(tint)
	end
	table.clear(state.Drips)
	table.clear(state.Live)
	table.clear(state.Tints)
end

return table.freeze(Marks)
