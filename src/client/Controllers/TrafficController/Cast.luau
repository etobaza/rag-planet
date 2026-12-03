--!strict

local AssetService = game:GetService("AssetService")

export type Box = { number }

local Cast = {}

local glass, tyre = { 34, 42, 52 }, { 26, 27, 30 }
local lamp, tail = { 250, 240, 208 }, { 196, 44, 40 }
local figure = { 163, 162, 165 }
local faces = {
	{ 1, 0, 0, 2, 3 },
	{ -1, 0, 0, 3, 2 },
	{ 0, 1, 0, 3, 1 },
	{ 0, -1, 0, 1, 3 },
	{ 0, 0, 1, 1, 2 },
	{ 0, 0, -1, 2, 1 },
}

local function box(list: { Box }, low: { number }, high: { number }, color: { number })
	table.insert(list, { low[1], low[2], low[3], high[1], high[2], high[3], color[1], color[2], color[3] })
end

function Cast.Sedan(paint: { number }): { Box }
	local list: { Box } = {}
	box(list, { -4.4, 1.05, -9.5 }, { 4.4, 3.3, 9.5 }, paint)
	box(list, { -3.95, 3.3, -3.3 }, { 3.95, 5.1, 5.7 }, glass)
	box(list, { -3.8, 5.1, -2.7 }, { 3.8, 5.45, 5.1 }, paint)
	for _, z in { -5.8, 5.8 } do
		box(list, { -4.5, 0, z - 1.55 }, { -3.45, 3.1, z + 1.55 }, tyre)
		box(list, { 3.45, 0, z - 1.55 }, { 4.5, 3.1, z + 1.55 }, tyre)
	end
	for _, x in { -4.2, 2.3 } do
		box(list, { x, 2.2, -9.62 }, { x + 1.9, 2.95, -9.5 }, lamp)
		box(list, { x, 2.3, 9.5 }, { x + 1.9, 2.95, 9.62 }, tail)
	end
	return list
end

local function rider(list: { Box }, seat: number)
	box(list, { -0.75, seat, -0.3 }, { 0.75, seat + 2.1, 0.75 }, figure)
	box(list, { -0.55, seat + 2.2, -0.45 }, { 0.55, seat + 3.3, 0.55 }, figure)
	box(list, { -0.8, seat - 1.9, -0.6 }, { -0.25, seat + 0.2, 0.3 }, figure)
	box(list, { 0.25, seat - 1.9, -0.6 }, { 0.8, seat + 0.2, 0.3 }, figure)
	box(list, { -1, seat + 1.3, -1.7 }, { -0.6, seat + 1.75, -0.2 }, figure)
	box(list, { 0.6, seat + 1.3, -1.7 }, { 1, seat + 1.75, -0.2 }, figure)
end

function Cast.Bicycle(paint: { number }): { Box }
	local list: { Box } = {}
	box(list, { -0.12, 0, -3.75 }, { 0.12, 2.6, -1.15 }, tyre)
	box(list, { -0.12, 0, 0.75 }, { 0.12, 2.6, 3.35 }, tyre)
	box(list, { -0.16, 1.3, -2.3 }, { 0.16, 2.7, 2.1 }, paint)
	box(list, { -1, 3.9, -2.1 }, { 1, 4.15, -1.8 }, tyre)
	rider(list, 3.2)
	return list
end

function Cast.Scooter(paint: { number }): { Box }
	local list: { Box } = {}
	box(list, { -0.28, 0, -3.7 }, { 0.28, 2.15, -1.55 }, tyre)
	box(list, { -0.28, 0, 1.1 }, { 0.28, 2.15, 3.25 }, tyre)
	box(list, { -0.7, 0.9, -1.5 }, { 0.7, 2.9, 3 }, paint)
	box(list, { -0.75, 0.9, -2.7 }, { 0.75, 4, -1.9 }, paint)
	box(list, { -1.15, 4, -2.5 }, { 1.15, 4.25, -2.2 }, tyre)
	rider(list, 3)
	return list
end

local function bounds(list: { Box }): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, item in list do
		low = low:Min(Vector3.new(item[1], item[2], item[3]))
		high = high:Max(Vector3.new(item[4], item[5], item[6]))
	end
	return low, high
end

local function fill(mesh: EditableMesh, list: { Box }, center: Vector3)
	local points: { Vector3 }, normals: { Vector3 } = {}, {}
	local tones: { Color3 }, alphas: { number } = {}, {}
	for _, item in list do
		local mid = Vector3.new(item[1] + item[4], item[2] + item[5], item[3] + item[6]) / 2 - center
		local half = Vector3.new(item[4] - item[1], item[5] - item[2], item[6] - item[3]) / 2
		table.insert(tones, Color3.fromRGB(item[7], item[8], item[9]))
		table.insert(alphas, 1)
		for _, face in faces do
			local normal = Vector3.new(face[1], face[2], face[3])
			local u = Vector3.new(
				if face[4] == 1 then 1 else 0,
				if face[4] == 2 then 1 else 0,
				if face[4] == 3 then 1 else 0
			)
			local v = Vector3.new(
				if face[5] == 1 then 1 else 0,
				if face[5] == 2 then 1 else 0,
				if face[5] == 3 then 1 else 0
			)
			local middle = mid + normal * half
			local a, b = u * half, v * half
			table.insert(points, middle - a - b)
			table.insert(points, middle + a - b)
			table.insert(points, middle + a + b)
			table.insert(points, middle - a + b)
			table.insert(normals, normal)
		end
	end
	local vertices = mesh:BatchAdd(Enum.MeshAttribute.Vertex, points)
	local facings = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
	local colors = (mesh :: any):BatchAdd(Enum.MeshAttribute.Color, tones, alphas)
	local corners, facing, shading = {}, {}, {}
	for index = 1, #normals do
		local at = (index - 1) * 4
		local normal, color = facings[index], colors[(index - 1) // 6 + 1]
		corners[index] = { vertices[at + 1], vertices[at + 2], vertices[at + 3], vertices[at + 4] }
		facing[index] = { normal, normal, normal, normal }
		shading[index] = { color, color, color, color }
	end
	local made = mesh:BatchAdd(Enum.MeshAttribute.Face, corners)
	mesh:BatchSetFaceAttributes(made, facing)
	mesh:BatchSetFaceAttributes(made, shading)
end

local function plain(list: { Box }, low: Vector3, high: Vector3): BasePart
	local part = Instance.new("Part")
	part.Size = high - low
	part.Color = Color3.fromRGB(list[1][7], list[1][8], list[1][9])
	part.Material = Enum.Material.SmoothPlastic
	return part
end

function Cast.Bake(name: string, list: { Box }): (BasePart, CFrame)
	local low, high = bounds(list)
	local center = (low + high) / 2
	local part: BasePart? = nil
	local ok = pcall(function()
		local mesh = AssetService:CreateEditableMesh()
		fill(mesh, list, center)
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		mesh:Destroy()
		assert(status == Enum.CreateContentResult.Success, "bake failed")
		local made = AssetService:CreateMeshPartAsync(content, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry,
		})
		made.Material = Enum.Material.SmoothPlastic
		part = made
	end)
	local made = if ok and part then part else plain(list, low, high)
	made.Name = name
	made.Anchored, made.CanCollide, made.CanTouch, made.CanQuery, made.CastShadow =
		true, false, false, false, false
	return made, CFrame.new(center)
end

return Cast
