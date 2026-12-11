--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Crumple)
local Crumple = require(ReplicatedStorage.Sandbox.Crumple)

export type Linked = {
	Editable: EditableMesh,
	Ids: { number },
	Points: { Vector3 },
	Scale: Vector3,
	Normals: { number },
	Colors: { { number } },
	Tints: { [number]: Color3 },
	Shed: boolean,
	Watch: RBXScriptConnection?,
	Applied: { Crumple.Dent },
	Shown: { Vector3 },
	Target: { Vector3 },
	From: { [number]: Vector3 },
	Moving: { number },
	MovingIds: { number },
	Start: number,
	Span: number,
}

local CrumpleMesh = {}

type Template = { Mesh: EditableMesh?, Used: number, Users: number }

local pristine: { [string]: MeshPart } = {}
local templates: { [string]: Template } = {}
local scraped = Color3.fromRGB(46, 44, 42)

function CrumpleMesh.Keep(part: MeshPart, key: string)
	if pristine[key] then
		return
	end
	local copy = part:Clone()
	copy:ClearAllChildren()
	pristine[key] = copy
end

local function source(part: MeshPart, key: string): (EditableMesh?, boolean)
	local entry = templates[key]
	while entry and not entry.Mesh do
		task.wait()
		entry = templates[key]
	end
	if entry then
		entry.Used = os.clock()
		return entry.Mesh, false
	end
	local fresh: Template = { Used = os.clock(), Users = 0 }
	templates[key] = fresh
	local ok, made = pcall(function()
		return AssetService:CreateEditableMeshAsync(part.MeshContent, { FixedSize = true })
	end)
	if not ok or not made or templates[key] ~= fresh then
		if templates[key] == fresh then
			templates[key] = nil
		end
		if ok and made then
			made:Destroy()
		end
		return nil, ok and made == nil
	end
	fresh.Mesh = made
	return made, false
end

local function create(part: MeshPart, key: string): (EditableMesh?, boolean)
	local template, budget = source(part, key)
	if not template then
		return nil, budget
	end
	local ok, made = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromObject(template), { FixedSize = true })
	end)
	if not ok then
		return nil, false
	end
	return made, made == nil
end

local function show(part: MeshPart, editable: EditableMesh): boolean
	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(editable), {
			CollisionFidelity = if part.CanQuery then part.CollisionFidelity else Enum.CollisionFidelity.Box,
			RenderFidelity = part.RenderFidelity,
		})
	end)
	if not ok or not made or not part.Parent then
		return false
	end
	made.TextureContent = part.TextureContent
	part:ApplyMesh(made)
	made:Destroy()
	return true
end

local function read(editable: EditableMesh, part: MeshPart): Linked
	local ids = editable:GetVertices()
	local points = editable:BatchGetValues(ids)
	local colors = editable:BatchGetVertexAttributes(Enum.MeshAttribute.Color, ids)
	local flat, seen = {}, {}
	for _, list in colors do
		for _, id in list do
			if not seen[id] then
				seen[id] = true
				table.insert(flat, id)
			end
		end
	end
	local tints: { [number]: Color3 } = {}
	local values = editable:BatchGetValues(flat)
	for index, id in flat do
		tints[id] = values[index]
	end
	local size = part.MeshSize
	local scale = if size.X > 0 and size.Y > 0 and size.Z > 0 then part.Size / size else Vector3.one
	for index, point in points do
		points[index] = point * scale
	end
	return {
		Editable = editable,
		Ids = ids,
		Points = points,
		Scale = scale,
		Normals = editable:GetNormals(),
		Colors = colors,
		Tints = tints,
		Shed = false,
		Applied = {},
		Shown = table.clone(points),
		Target = table.clone(points),
		From = {},
		Moving = {},
		MovingIds = {},
		Start = 0,
		Span = Config.Ease,
	}
end

function CrumpleMesh.Link(part: MeshPart, key: string): (Linked?, boolean)
	CrumpleMesh.Keep(part, key)
	local editable, budget = create(part, key)
	if not editable then
		return nil, budget
	end
	if not show(part, editable) then
		editable:Destroy()
		return nil, false
	end
	local ok, linked = pcall(read, editable, part)
	if not ok then
		CrumpleMesh.Restore(part, key, nil)
		editable:Destroy()
		return nil, false
	end
	linked.Watch = part:GetPropertyChangedSignal("Transparency"):Connect(function()
		if part.Transparency >= 1 then
			linked.Shed = true
		end
	end)
	local entry = templates[key]
	if entry then
		entry.Users += 1
	end
	return linked, false
end

function CrumpleMesh.Sweep(now: number)
	for key, entry in templates do
		local mesh = entry.Mesh
		if mesh and entry.Users <= 0 and now - entry.Used > Config.Hold then
			templates[key] = nil
			mesh:Destroy()
		end
	end
end

local function reaches(changed: { Crumple.Dent }, at: Vector3): boolean
	for _, dent in changed do
		if (at - dent.Point).Magnitude <= Crumple.Reach(dent) then
			return true
		end
	end
	return false
end

function CrumpleMesh.Aim(
	linked: Linked,
	rest: CFrame,
	dents: { Crumple.Dent },
	changed: { Crumple.Dent },
	cell: Crumple.Cell?,
	span: number,
	pause: () -> boolean
): boolean
	local found: { [number]: Vector3 } = {}
	local colorIds, colors = {}, {}
	local target = linked.Target
	for index, point in linked.Points do
		if index % Config.Chunk == 0 and not pause() then
			return false
		end
		local at = rest * point
		if not reaches(changed, at) then
			continue
		end
		local offset = Crumple.Offset(dents, at, cell)
		local moved = point + rest:VectorToObjectSpace(offset)
		if (moved - target[index]).Magnitude > 1e-4 then
			found[index] = moved
		end
		local scrape = math.min(offset.Magnitude / 1.6, 1) * Config.Scrape
		for _, id in linked.Colors[index] do
			local tint = linked.Tints[id]
			if tint then
				table.insert(colorIds, id)
				table.insert(colors, if scrape > 0.01 then tint:Lerp(scraped, scrape) else tint)
			end
		end
	end
	linked.Applied = dents
	linked.Editable:BatchSetValues(colorIds, colors)
	if next(found) == nil then
		return true
	end
	local moving, ids = linked.Moving, linked.MovingIds
	for index in linked.From do
		found[index] = found[index] or target[index]
	end
	table.clear(moving)
	table.clear(ids)
	for index, moved in found do
		target[index] = moved
		linked.From[index] = linked.Shown[index]
		table.insert(moving, index)
		table.insert(ids, linked.Ids[index])
	end
	linked.Start = os.clock()
	linked.Span = span
	return true
end

local function curve(t: number): number
	local back = Config.Overshoot
	local u = t - 1
	return 1 + (back + 1) * u * u * u + back * u * u
end

function CrumpleMesh.Step(linked: Linked, now: number): boolean
	local moving = linked.Moving
	if #moving == 0 or linked.Shed then
		return false
	end
	local t = math.min((now - linked.Start) / linked.Span, 1)
	local k = if t >= 1 then 1 else curve(t)
	local from, target, shown, scale = linked.From, linked.Target, linked.Shown, linked.Scale
	local positions = table.create(#moving)
	for slot, index in moving do
		local start = from[index]
		local point = start + (target[index] - start) * k
		shown[index] = point
		positions[slot] = point / scale
	end
	local editable = linked.Editable
	editable:BatchSetValues(linked.MovingIds, positions)
	editable:BatchSetValues(linked.Normals, nil :: any)
	if t < 1 then
		return true
	end
	table.clear(from)
	table.clear(moving)
	table.clear(linked.MovingIds)
	return false
end

function CrumpleMesh.Restore(part: MeshPart, key: string, linked: Linked?)
	local original = pristine[key]
	if original and part.Parent then
		part:ApplyMesh(original)
	end
	if not linked then
		return
	end
	if linked.Watch then
		linked.Watch:Disconnect()
	end
	if not linked.Shed then
		linked.Editable:Destroy()
	end
	local entry = templates[key]
	if entry then
		entry.Users -= 1
		entry.Used = os.clock()
	end
end

return CrumpleMesh
