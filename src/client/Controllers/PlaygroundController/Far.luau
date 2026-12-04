--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Planet = require(ReplicatedStorage.Config.Planet)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Pace = require(script.Parent.Parent.FlightController.Pace)
local Shadows = require(script.Parent.Shadows)

type Source = {
	Part: MeshPart,
	Frame: CFrame,
	Size: Vector3,
	Since: number,
	Batch: Batch?,
}
type Batch = {
	Mesh: MeshPart,
	Sources: { Source },
	Watch: { RBXScriptConnection },
	Veiled: boolean,
	Shown: boolean,
}
type Shape = {
	Points: { Vector3 },
	Normals: { Vector3 },
	Coords: { Vector2 },
	Tints: { Color3 },
	Corners: { number },
	Facing: { number },
	Mapping: { number },
	Shading: { number },
	Middle: Vector3,
	Extent: Vector3,
}
type Sheet = Shape & { Low: Vector3, High: Vector3, Faces: number, Sources: { Source } }
type Fetch = { Mesh: any?, Done: boolean }

local Far = {}
local config = Sandbox.Far
local white = Color3.new(1, 1, 1)
local simple = {
	CollisionFidelity = Enum.CollisionFidelity.Box,
	FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry,
}
local slice = 2048
local sources: { [MeshPart]: Source } = {}
local order: { Source } = {}
local batches: { Batch } = {}
local fetches: { [string]: Fetch } = {}
local failed: { [string]: boolean } = {}
local connections: { RBXScriptConnection } = {}
local folder: Folder? = nil
local root: Instance? = nil
local cursor, swap, due = 0, 0, 0
local alive, baking = false, false
local near, visible = true, false
local lastEye: Vector3? = nil
local drift = Vector3.zero
local stats = { Bakes = 0, Breaks = 0, Faces = 0 }

local function pause()
	if os.clock() >= due then
		task.wait()
		due = os.clock() + Pace.Slice(Planet.SkylineBudget)
	end
end

local function moved(source: Source, frame: CFrame): boolean
	local was = source.Frame
	return (frame.Position - was.Position).Magnitude > config.Slack
		or frame.LookVector:Dot(was.LookVector) < 0.9995
		or frame.UpVector:Dot(was.UpVector) < 0.9995
end

local function track(item: Instance)
	if not item:IsA("MeshPart") or sources[item] or item.MeshId == "" then
		return
	end
	local source: Source =
		{ Part = item, Frame = item.CFrame, Size = item.Size, Since = os.clock(), Batch = nil }
	sources[item] = source
	table.insert(order, source)
	Shadows.Track(item, source.Since)
end

local function shatter(batch: Batch)
	local index = table.find(batches, batch)
	if not index then
		return
	end
	table.remove(batches, index)
	stats.Breaks += 1
	for _, connection in batch.Watch do
		connection:Disconnect()
	end
	for _, source in batch.Sources do
		source.Batch = nil
		if batch.Veiled and source.Part.Parent then
			source.Part.LocalTransparencyModifier = 0
		end
	end
	batch.Mesh:Destroy()
end

local function forget(source: Source, index: number)
	sources[source.Part] = nil
	Shadows.Forget(source.Part)
	local last = table.remove(order) :: Source
	if last ~= source then
		order[index] = last
	end
	if source.Batch then
		shatter(source.Batch)
	end
end

local function bakeable(part: MeshPart): boolean
	local base: BasePart? = part.AssemblyRootPart
	return part.Transparency == 0
		and base ~= nil
		and base.Anchored
		and not failed[part.MeshId]
		and part:FindFirstChildWhichIsA("FaceInstance") == nil
		and part:FindFirstChildWhichIsA("SurfaceAppearance") == nil
end

local function poll(now: number)
	local count = #order
	for _ = 1, math.min(count, config.Polls) do
		cursor = cursor % #order + 1
		local source = order[cursor]
		local part = source.Part
		if not root or not part:IsDescendantOf(root) then
			forget(source, cursor)
			if #order == 0 then
				return
			end
			continue
		end
		local frame = part.CFrame
		local shifted = moved(source, frame)
		if shifted then
			Shadows.Disturbed(part, frame.Position, now)
		end
		if shifted or part.Size ~= source.Size or part.Transparency ~= 0 then
			source.Frame, source.Size, source.Since = frame, part.Size, now
			if source.Batch then
				shatter(source.Batch)
			end
		end
	end
end

local function fetch(part: MeshPart): Fetch
	local id = part.MeshId
	local entry = fetches[id]
	if entry then
		return entry
	end
	local made: Fetch = { Mesh = nil, Done = false }
	fetches[id] = made
	task.spawn(function()
		local ok, mesh = pcall(function()
			return AssetService:CreateEditableMeshAsync(part.MeshContent)
		end)
		made.Mesh = if ok then mesh else nil
		made.Done = true
	end)
	return made
end

local function release(id: string)
	local entry = fetches[id]
	if not entry then
		return
	end
	fetches[id] = nil
	if entry.Mesh then
		entry.Mesh:Destroy()
	elseif not entry.Done then
		task.spawn(function()
			while not entry.Done do
				task.wait()
			end
			if entry.Mesh then
				entry.Mesh:Destroy()
			end
		end)
	end
end

local function indexed(ids: { any }, added: { any }?): { [any]: number }
	local map: { [any]: number } = {}
	for index, id in ids do
		map[id] = if added then added[index] else index
	end
	return map
end

local function flatten(lists: { { any } }, map: { [any]: number }, into: { number }, fallback: number)
	for _, list in lists do
		for corner = 1, 3 do
			table.insert(into, map[list[corner]] or fallback)
		end
	end
end

local function corners(
	mesh: any,
	attribute: Enum.MeshAttribute,
	faces: { any },
	ids: { any },
	into: { number }
)
	if #ids == 0 then
		for _ = 1, #faces * 3 do
			table.insert(into, 1)
		end
		return
	end
	flatten(mesh:BatchGetFaceAttributes(attribute, faces), indexed(ids), into, 1)
end

local function read(mesh: any): Shape?
	local faces = mesh:GetFaces()
	if #faces == 0 or #faces > config.Faces then
		return nil
	end
	local vertexIds, normalIds, coordIds, tintIds =
		mesh:GetVertices(), mesh:GetNormals(), mesh:GetUVs(), mesh:GetColors()
	if #vertexIds > config.Points then
		return nil
	end
	local points: { Vector3 } = mesh:BatchGetValues(vertexIds)
	local low, high = points[1], points[1]
	for _, point in points do
		low, high = low:Min(point), high:Max(point)
	end
	local shape: Shape = {
		Points = points,
		Normals = if #normalIds > 0 then mesh:BatchGetValues(normalIds) else { Vector3.yAxis },
		Coords = if #coordIds > 0 then mesh:BatchGetValues(coordIds) else { Vector2.zero },
		Tints = if #tintIds > 0 then mesh:BatchGetValues(tintIds) else { white },
		Corners = table.create(#faces * 3),
		Facing = table.create(#faces * 3),
		Mapping = table.create(#faces * 3),
		Shading = table.create(#faces * 3),
		Middle = (low + high) / 2,
		Extent = (high - low):Max(Vector3.one * 1e-4),
	}
	corners(mesh, Enum.MeshAttribute.Vertex, faces, vertexIds, shape.Corners)
	corners(mesh, Enum.MeshAttribute.Normal, faces, normalIds, shape.Facing)
	corners(mesh, Enum.MeshAttribute.UV, faces, coordIds, shape.Mapping)
	corners(mesh, Enum.MeshAttribute.Color, faces, tintIds, shape.Shading)
	return shape
end

local function blank(): Sheet
	return {
		Points = {},
		Normals = {},
		Coords = {},
		Tints = {},
		Corners = {},
		Facing = {},
		Mapping = {},
		Shading = {},
		Middle = Vector3.zero,
		Extent = Vector3.one,
		Low = Vector3.one * math.huge,
		High = Vector3.one * -math.huge,
		Faces = 0,
		Sources = {},
	}
end

local function shift(from: { number }, into: { number }, by: number)
	local first = #into
	for index, value in from do
		into[first + index] = value + by
	end
end

local function append(sheet: Sheet, shape: Shape, source: Source, tint: Color3?)
	local frame, middle, scale = source.Frame, shape.Middle, source.Size / shape.Extent
	local turn, at = frame.Rotation, frame.Position - Site.Center
	local points, normals, tints = sheet.Points, sheet.Normals, sheet.Tints
	local firstPoint, firstNormal, firstCoord, firstTint = #points, #normals, #sheet.Coords, #tints
	local bottom, top = sheet.Low, sheet.High
	for index, point in shape.Points do
		local placed = turn * ((point - middle) * scale) + at
		points[firstPoint + index] = placed
		bottom, top = bottom:Min(placed), top:Max(placed)
	end
	sheet.Low, sheet.High = bottom, top
	for index, normal in shape.Normals do
		normals[firstNormal + index] = turn * normal
	end
	table.move(shape.Coords, 1, #shape.Coords, firstCoord + 1, sheet.Coords)
	for index, color in shape.Tints do
		tints[firstTint + index] = if tint
			then Color3.new(color.R * tint.R, color.G * tint.G, color.B * tint.B)
			else color
	end
	shift(shape.Corners, sheet.Corners, firstPoint)
	shift(shape.Facing, sheet.Facing, firstNormal)
	shift(shape.Mapping, sheet.Mapping, firstCoord)
	shift(shape.Shading, sheet.Shading, firstTint)
	sheet.Faces += #shape.Corners / 3
	table.insert(sheet.Sources, source)
end

local function add(mesh: any, attribute: Enum.MeshAttribute, values: { any }, extra: { any }?): { any }
	local ids = table.create(#values)
	for first = 1, #values, slice do
		local last = math.min(#values, first + slice - 1)
		local part = table.move(values, first, last, 1, table.create(last - first + 1))
		local made = if extra
			then mesh:BatchAdd(attribute, part, table.move(extra, first, last, 1, {}))
			else mesh:BatchAdd(attribute, part)
		table.move(made, 1, #made, first, ids)
		pause()
	end
	return ids
end

local function triples(indices: { number }, ids: { any }, first: number, last: number): { { any } }
	local list = table.create(last - first + 1)
	for face = first, last do
		local at = (face - 1) * 3
		list[face - first + 1] = { ids[indices[at + 1]], ids[indices[at + 2]], ids[indices[at + 3]] }
	end
	return list
end

local function fill(mesh: any, sheet: Sheet, center: Vector3)
	local points = sheet.Points
	for index, point in points do
		points[index] = point - center
	end
	local vertices = add(mesh, Enum.MeshAttribute.Vertex, points)
	local normals = add(mesh, Enum.MeshAttribute.Normal, sheet.Normals)
	local coords = add(mesh, Enum.MeshAttribute.UV, sheet.Coords)
	local tints = add(mesh, Enum.MeshAttribute.Color, sheet.Tints, table.create(#sheet.Tints, 1))
	for first = 1, sheet.Faces, slice / 2 do
		local last = math.min(sheet.Faces, first + slice / 2 - 1)
		local ids = mesh:BatchAdd(Enum.MeshAttribute.Face, triples(sheet.Corners, vertices, first, last))
		mesh:BatchSetFaceAttributes(ids, triples(sheet.Facing, normals, first, last))
		mesh:BatchSetFaceAttributes(ids, triples(sheet.Mapping, coords, first, last))
		mesh:BatchSetFaceAttributes(ids, triples(sheet.Shading, tints, first, last))
		pause()
	end
end

local function veil(batch: Batch, hidden: boolean)
	batch.Veiled = hidden
	local amount = if hidden then 1 else 0
	for _, source in batch.Sources do
		source.Part.LocalTransparencyModifier = amount
	end
end

local function show(batch: Batch, shown: boolean)
	batch.Shown = shown
	batch.Mesh.Transparency = if shown then 0 else 1
end

local function emit(sheet: Sheet, like: MeshPart)
	if sheet.Faces == 0 or not folder then
		return
	end
	local center = (sheet.Low + sheet.High) / 2
	local made: any = nil
	local ok, part = pcall(function()
		made = AssetService:CreateEditableMesh()
		fill(made, sheet, center)
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(made))
		assert(status == Enum.CreateContentResult.Success, "Playground far bake unavailable")
		return AssetService:CreateMeshPartAsync(content, simple)
	end)
	if made then
		made:Destroy()
	end
	if not ok or not alive then
		if ok then
			part:Destroy()
		end
		return
	end
	part.Name = "FarMesh"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = Shadows.Casts(like)
	part.Color = white
	part.Material, part.MaterialVariant, part.Reflectance =
		like.Material, like.MaterialVariant, like.Reflectance
	if like.TextureID ~= "" then
		part.TextureID = like.TextureID
	end
	part.Size = (sheet.High - sheet.Low):Max(Vector3.one * 0.05)
	part.CFrame = CFrame.new(Site.Center + center)
	part.Transparency = 1
	local batch: Batch = { Mesh = part, Sources = {}, Watch = {}, Veiled = false, Shown = false }
	for _, source in sheet.Sources do
		local live = source.Part
		if sources[live] == source and not moved(source, live.CFrame) and live.Transparency == 0 then
			source.Batch = batch
			table.insert(batch.Sources, source)
		else
			part:Destroy()
			for _, kept in batch.Sources do
				kept.Batch = nil
			end
			return
		end
	end
	local function disturbed()
		shatter(batch)
	end
	for _, source in batch.Sources do
		local live = source.Part
		table.insert(batch.Watch, live:GetPropertyChangedSignal("Transparency"):Connect(disturbed))
		table.insert(batch.Watch, live:GetPropertyChangedSignal("Anchored"):Connect(disturbed))
	end
	part.Parent = folder
	table.insert(batches, batch)
	stats.Bakes += 1
	stats.Faces += sheet.Faces
end

local function key(part: MeshPart): string
	return `{part.TextureID}|{part.Material.Name}|{part.MaterialVariant}|{Shadows.Casts(part)}|{part.Reflectance}`
end

local function gather(now: number): { { Source } }
	local groups: { [string]: { Source } } = {}
	local byTexture: { [string]: { Source } } = {}
	for _, source in order do
		local part = source.Part
		if source.Batch or now - source.Since < config.Rest or not bakeable(part) then
			continue
		end
		local name = key(part)
		local group = groups[name]
		if not group then
			group = {}
			groups[name] = group
		end
		table.insert(group, source)
	end
	local list: { { Source } } = {}
	for _, group in groups do
		local texture = group[1].Part.TextureID
		local lead = byTexture[texture]
		if not lead or #group > #lead then
			byTexture[texture] = group
		end
	end
	for _, group in groups do
		local lead = byTexture[group[1].Part.TextureID]
		if group ~= lead and #group < config.Fold then
			table.move(group, 1, #group, #lead + 1, lead)
		else
			table.insert(list, group)
		end
	end
	for _, group in list do
		table.sort(group, function(a: Source, b: Source)
			return a.Part.MeshId < b.Part.MeshId
		end)
	end
	return list
end

local function ahead(group: { Source }, from: number)
	local seen = 0
	local last = ""
	for index = from, #group do
		local part = group[index].Part
		if part.MeshId ~= last then
			last = part.MeshId
			seen += 1
			if seen > config.Ahead then
				return
			end
			if part.Parent then
				fetch(part)
			end
		end
	end
end

local function compose(group: { Source })
	local sheet = blank()
	local like = group[1].Part
	local textured = like.TextureID ~= ""
	local held: string, shape: Shape? = "", nil
	for index, source in group do
		local part = source.Part
		if not alive then
			break
		end
		if sources[part] ~= source or source.Batch or not part.Parent then
			continue
		end
		local id = part.MeshId
		if id ~= held then
			if held ~= "" then
				release(held)
			end
			held, shape = id, nil
			ahead(group, index)
			local entry = fetch(part)
			while not entry.Done do
				task.wait()
			end
			if entry.Mesh then
				local ok, got = pcall(read, entry.Mesh)
				shape = if ok then got else nil
			end
			if not shape then
				failed[id] = true
			end
			pause()
		end
		if not shape then
			continue
		end
		local faces = #shape.Corners / 3
		if sheet.Faces + faces > config.Faces or #sheet.Points + #shape.Points > config.Points then
			emit(sheet, like)
			sheet = blank()
		end
		source.Frame, source.Size = part.CFrame, part.Size
		append(sheet, shape, source, if textured then nil else part.Color)
		pause()
	end
	if held ~= "" then
		release(held)
	end
	if alive then
		emit(sheet, like)
	end
end

local function bake()
	if baking then
		return
	end
	baking = true
	task.spawn(function()
		for _, group in gather(os.clock()) do
			if not alive then
				break
			end
			compose(group)
		end
		for id in fetches do
			release(id)
		end
		baking = false
	end)
end

local function pending(now: number): boolean
	for _, source in order do
		if not source.Batch and now - source.Since >= config.Rest and bakeable(source.Part) then
			return true
		end
	end
	return false
end

local function reach(eye: Vector3): number
	local offset = eye - Site.Center
	local half = Site.Size / 2
	local x = math.max(math.abs(offset.X) - half.X, 0)
	local z = math.max(math.abs(offset.Z) - half.Y, 0)
	local y = math.max(offset.Y - config.Height, -offset.Y, 0)
	return math.sqrt(x * x + y * y + z * z)
end

local function settle()
	for _ = 1, config.Swaps do
		if #batches == 0 then
			return
		end
		swap = swap % #batches + 1
		local batch = batches[swap]
		local veiled = not near
		local shown = veiled and visible
		if batch.Veiled ~= veiled then
			if veiled then
				show(batch, shown)
				veil(batch, true)
			else
				veil(batch, false)
				show(batch, false)
			end
		elseif batch.Shown ~= shown then
			show(batch, shown)
		end
	end
end

local function step(dt: number)
	debug.profilebegin("Sandbox playground far")
	local now = os.clock()
	local camera = workspace.CurrentCamera
	if camera then
		local eye = camera.CFrame.Position
		if lastEye and dt > 0 then
			drift = drift:Lerp((eye - lastEye) / dt, math.min(1, dt * 6))
		end
		lastEye = eye
		local distance = reach(eye)
		local coming = reach(eye + drift * config.Dwell)
		if near then
			near = distance < config.Leave
		else
			near = distance < config.Enter and coming < config.Leave
		end
		if visible then
			visible = distance < config.Fade + config.Margin
		else
			visible = distance < config.Fade
		end
	end
	if #order > 0 then
		poll(now)
	end
	settle()
	debug.profileend()
end

function Far.Start(playground: Instance)
	alive, root = true, playground
	local made = Instance.new("Folder")
	made.Name = "PlaygroundFar"
	made.Parent = workspace
	folder = made
	table.insert(connections, playground.DescendantAdded:Connect(track))
	table.insert(
		connections,
		playground.DescendantRemoving:Connect(function(item)
			local source = sources[item :: MeshPart]
			if source and source.Batch then
				shatter(source.Batch)
			end
		end)
	)
	table.insert(connections, RunService.Heartbeat:Connect(step))
	task.spawn(function()
		for index, item in playground:GetDescendants() do
			track(item)
			if index % 400 == 0 then
				task.wait()
			end
		end
		local checked = 0
		while alive do
			task.wait(1)
			checked += 1
			if not baking and (not near or checked <= config.Warm) and pending(os.clock()) then
				bake()
			end
		end
	end)
end

function Far.Stats(): { [string]: number }
	local veiled, shown = 0, 0
	for _, batch in batches do
		veiled += if batch.Veiled then 1 else 0
		shown += if batch.Shown then 1 else 0
	end
	return {
		Sources = #order,
		Batches = #batches,
		Veiled = veiled,
		Shown = shown,
		Bakes = stats.Bakes,
		Breaks = stats.Breaks,
		Faces = stats.Faces,
		Near = if near then 1 else 0,
		Baking = if baking then 1 else 0,
	}
end

function Far.Destroy()
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, batch in batches do
		for _, connection in batch.Watch do
			connection:Disconnect()
		end
		if batch.Veiled then
			veil(batch, false)
		end
	end
	table.clear(batches)
	table.clear(sources)
	table.clear(order)
	if folder then
		folder:Destroy()
		folder = nil
	end
	root, lastEye = nil, nil
end

return Far
