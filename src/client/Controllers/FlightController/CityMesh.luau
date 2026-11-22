--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local CityBlocks = require(script.Parent.CityBlocks)

export type Batch = { Mesh: EditableMesh, Colors: { [Color3]: { number } }, Normals: { { number } } }
local CityMesh = {}
local directions = { -Vector3.xAxis, Vector3.zAxis, Vector3.xAxis, -Vector3.zAxis, Vector3.yAxis }

local function quad(batch: Batch, a: number, b: number, c: number, d: number, color: Color3, side: number)
	local m = batch.Mesh
	local shade = batch.Colors[color]
	if not shade then
		local id = m:AddColor(color, 1)
		shade = { id, id, id }
		batch.Colors[color] = shade
	end
	local normals = batch.Normals[side]
	local left, right = m:AddTriangle(a, b, c), m:AddTriangle(a, c, d)
	m:SetFaceColors(left, shade)
	m:SetFaceColors(right, shade)
	m:SetFaceNormals(left, normals)
	m:SetFaceNormals(right, normals)
end

local function ring(mesh: EditableMesh, pos: Vector3, w: number, d: number): { number }
	local x, z = w / 2, d / 2
	return {
		mesh:AddVertex(pos + Vector3.new(-x, 0, -z)),
		mesh:AddVertex(pos + Vector3.new(-x, 0, z)),
		mesh:AddVertex(pos + Vector3.new(x, 0, z)),
		mesh:AddVertex(pos + Vector3.new(x, 0, -z)),
	}
end

local function tier(batch: Batch, lower: { number }, upper: { number }, color: Color3, flat: boolean)
	for i = 1, 4 do
		local j = i % 4 + 1
		quad(batch, lower[i], lower[j], upper[j], upper[i], color, if flat then 5 else i)
	end
end

function CityMesh.Tower(
	batch: Batch,
	pos: Vector3,
	w: number,
	h: number,
	d: number,
	noise: number,
	city: number
)
	local body, pane = CityBlocks.Facade(city, math.round(noise * 24) / 24)
	local shoulder = h * (if noise > 0.46 then 0.78 else 0.94)
	local bottom = ring(batch.Mesh, pos, w, d)
	if h > 55 then
		local band = ring(batch.Mesh, pos + Vector3.yAxis * shoulder * 0.64, w, d)
		local trim = ring(batch.Mesh, pos + Vector3.yAxis * (shoulder * 0.64 + 1.6), w, d)
		tier(batch, bottom, band, body, false)
		tier(batch, band, trim, pane, false)
		bottom = trim
	end
	local ledge = ring(batch.Mesh, pos + Vector3.yAxis * shoulder, w, d)
	local setback = ring(batch.Mesh, pos + Vector3.yAxis * shoulder, w * 0.84, d * 0.84)
	local roof = ring(batch.Mesh, pos + Vector3.yAxis * h, w * 0.84, d * 0.84)
	tier(batch, bottom, ledge, body, false)
	tier(batch, ledge, setback, pane, true)
	tier(batch, setback, roof, body:Lerp(pane, 0.26), false)
	quad(batch, roof[1], roof[2], roof[3], roof[4], body:Lerp(pane, 0.45), 5)
end

function CityMesh.New(): Batch?
	local ok, mesh = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not ok or not mesh then
		return nil
	end
	local normals = {}
	for _, direction in directions do
		local id = mesh:AddNormal(direction)
		table.insert(normals, { id, id, id })
	end
	return { Mesh = mesh, Colors = {}, Normals = normals }
end

function CityMesh.Bake(
	batch: Batch,
	parent: Instance,
	origin: Vector3,
	district: { Active: boolean },
	renderScale: number,
	level: number
): MeshPart?
	local source = batch.Mesh
	local center, extent = source:GetCenter(), source:GetSize()
	local importScale = math.min(1, 1800 / math.max(extent.X, extent.Y, extent.Z))
	local deadline = os.clock() + Planet.SkylineBudget
	for index, id in source:GetVertices() do
		if index % 128 == 0 and os.clock() >= deadline then
			task.wait()
			deadline = os.clock() + Planet.SkylineBudget
		end
		source:SetPosition(id, (source:GetPosition(id) - center) * importScale)
	end
	local cooked, part = pcall(function()
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(source))
		assert(status == Enum.CreateContentResult.Success, "Skyline bake unavailable")
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not cooked then
		return nil
	end
	if not district.Active then
		part:Destroy()
		return nil
	end
	part.Name = "CityMesh"
	part.Anchored, part.CanTouch, part.CanQuery, part.CanCollide, part.CastShadow =
		true, false, false, false, false
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.Size = extent * renderScale
	part.CFrame = CFrame.new((origin + center) * renderScale + Vector3.yAxis * level)
	part.Parent = parent
	return part
end

return CityMesh
