--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local Types = require(script.Parent.Types)

type Flats = Types.Flats
type Kind = Types.FlatKind

local Flats = {}
local idleLimit = 400

local function make(flats: Flats, kind: Kind, welded: boolean): BasePart
	local part = Instance.new("Part")
	part.Name = kind
	part.Anchored = not welded
	part.Massless = welded
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if kind == "Disc" then
		part.Shape = Enum.PartType.Cylinder
	elseif kind == "Blob" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	elseif kind == "Sheet" then
		local skin = Instance.new("Texture")
		skin.Face = Enum.NormalId.Right
		skin.Texture = (Images.Goo :: any).Marks
		skin.Parent = part
		flats.Skins[part] = skin
	end
	if welded then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Parent = part
		flats.Welds[part] = weld
	end
	flats.Kinds[part] = kind
	return part
end

function Flats.New(folder: Folder): Flats
	return { Folder = folder, Idle = {}, Welded = {}, Fading = {}, Kinds = {}, Welds = {}, Skins = {} }
end

local function list(map: { [Kind]: { BasePart } }, kind: Kind): { BasePart }
	local found = map[kind]
	if not found then
		found = {}
		map[kind] = found
	end
	return found
end

function Flats.Take(
	flats: Flats,
	kind: Kind,
	color: Color3,
	reflect: number,
	transparency: number,
	material: Enum.Material?
): BasePart
	local part = table.remove(list(flats.Idle, kind)) or make(flats, kind, false)
	part.Color = color
	part.Reflectance = reflect
	part.Transparency = transparency
	part.Material = material or Enum.Material.SmoothPlastic
	return part
end

function Flats.Weld(
	flats: Flats,
	kind: Kind,
	host: BasePart,
	frame: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): BasePart
	local part = table.remove(list(flats.Welded, kind)) or make(flats, kind, true)
	part.Color = color
	part.Transparency = 0
	part.Material = material or Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = host.CFrame * frame
	part.Parent = flats.Folder
	local weld = flats.Welds[part] :: WeldConstraint
	weld.Part1 = host
	return part
end

function Flats.Sheet(
	flats: Flats,
	host: BasePart,
	frame: CFrame,
	size: number,
	color: Color3,
	column: number,
	row: number
): BasePart
	local part = table.remove(list(flats.Welded, "Sheet")) or make(flats, "Sheet", true)
	local skin = flats.Skins[part]
	part.Transparency = 1
	part.Size = Vector3.new(0.02, size, size)
	part.CFrame = host.CFrame * frame
	skin.Color3 = color
	skin.Transparency = 0
	skin.StudsPerTileU, skin.StudsPerTileV = size * 2, size * 2
	skin.OffsetStudsU, skin.OffsetStudsV = column * size, row * size
	part.Parent = flats.Folder
	local weld = flats.Welds[part] :: WeldConstraint
	weld.Part1 = host
	return part
end

function Flats.Tint(flats: Flats, part: BasePart, color: Color3)
	local skin = flats.Skins[part]
	if skin then
		skin.Color3 = color
	else
		part.Color = color
	end
end

function Flats.Give(flats: Flats, part: BasePart)
	local kind: Kind? = flats.Kinds[part]
	if kind == nil then
		return
	end
	local weld = flats.Welds[part]
	if weld then
		weld.Part1 = nil :: any
	end
	part.Parent = nil
	local idle = list(if weld then flats.Welded else flats.Idle, kind :: Kind)
	if #idle < idleLimit then
		table.insert(idle, part)
	else
		flats.Kinds[part] = nil
		flats.Welds[part] = nil
		flats.Skins[part] = nil
		part:Destroy()
	end
end

function Flats.Fade(flats: Flats, parts: { BasePart }, duration: number, now: number)
	local from = table.create(#parts, 0)
	for index, part in parts do
		local skin = flats.Skins[part]
		from[index] = if skin then skin.Transparency else part.Transparency
	end
	table.insert(flats.Fading, { Parts = parts, Start = now, Duration = duration, From = from })
end

function Flats.Step(flats: Flats, now: number)
	local fading = flats.Fading
	for index = #fading, 1, -1 do
		local fade = fading[index]
		local alpha = math.clamp((now - fade.Start) / fade.Duration, 0, 1)
		if alpha >= 1 then
			for _, part in fade.Parts do
				Flats.Give(flats, part)
			end
			fading[index] = fading[#fading]
			fading[#fading] = nil
			continue
		end
		for slot, part in fade.Parts do
			local from = fade.From[slot]
			local skin = flats.Skins[part]
			if skin then
				skin.Transparency = from + (1 - from) * alpha
			else
				part.Transparency = from + (1 - from) * alpha
			end
		end
	end
end

function Flats.Clear(flats: Flats)
	for part in flats.Kinds do
		part:Destroy()
	end
	table.clear(flats.Kinds)
	table.clear(flats.Welds)
	table.clear(flats.Skins)
	table.clear(flats.Idle)
	table.clear(flats.Welded)
	table.clear(flats.Fading)
end

function Flats.Reset(flats: Flats)
	table.clear(flats.Fading)
	for part in flats.Kinds do
		if part.Parent then
			Flats.Give(flats, part)
		end
	end
end

return table.freeze(Flats)
