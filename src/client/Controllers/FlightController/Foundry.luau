--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Catalog = require(script.Parent.Kit.Catalog)
local Mesh = require(script.Parent.Kit.Mesh)
local Knock = require(script.Parent.Kit.Knock)

export type Piece = { Proto: MeshPart, Offset: Vector3, Extent: Vector3, Slot: string, Color: Color3? }
export type Kit = { Supported: boolean, Ready: number, Modules: { [string]: { Piece } } }
local Foundry = {}
local materials: { [string]: Enum.Material } = {
	Wall = Enum.Material.Brick,
	Trim = Enum.Material.Limestone,
	Glass = Enum.Material.SmoothPlastic,
	Metal = Enum.Material.Metal,
	Dark = Enum.Material.SmoothPlastic,
}

local function fill(mesh: EditableMesh, surface: Mesh.Surface): (Vector3, Vector3)
	local quads = surface.Quads
	local points: { Vector3 } = table.create(#quads / 3)
	for at = 1, #quads, 3 do
		table.insert(points, Vector3.new(quads[at], quads[at + 1], quads[at + 2]))
	end
	local low, high = points[1], points[1]
	for _, point in points do
		low, high = low:Min(point), high:Max(point)
	end
	local center = (low + high) / 2
	local normals: { Vector3 } = table.create(#surface.Shades)
	for index = 1, #points, 4 do
		normals[(index + 3) / 4] = (points[index + 1] - points[index]):Cross(
			points[index + 3] - points[index]
		).Unit
	end
	for index, point in points do
		points[index] = point - center
	end
	local tones: { Color3 } = {}
	local alphas: { number } = {}
	local slots: { [number]: number } = {}
	for _, shade in surface.Shades do
		if not slots[shade] then
			table.insert(tones, Color3.new(shade, shade, shade))
			table.insert(alphas, 1)
			slots[shade] = #tones
		end
	end
	local vertices = mesh:BatchAdd(Enum.MeshAttribute.Vertex, points)
	local facings = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
	local colors = (mesh :: any):BatchAdd(Enum.MeshAttribute.Color, tones, alphas)
	local corners, facing, shading = {}, {}, {}
	for index, shade in surface.Shades do
		local at = (index - 1) * 4
		local normal, color = facings[index], colors[slots[shade]]
		corners[index] = { vertices[at + 1], vertices[at + 2], vertices[at + 3], vertices[at + 4] }
		facing[index] = { normal, normal, normal, normal }
		shading[index] = { color, color, color, color }
	end
	local faces = mesh:BatchAdd(Enum.MeshAttribute.Face, corners)
	mesh:BatchSetFaceAttributes(faces, facing)
	mesh:BatchSetFaceAttributes(faces, shading)
	return center, high - low
end

local function cast(name: string, slot: string, surface: Mesh.Surface, finish: Mesh.Finish?): Piece
	local mesh = AssetService:CreateEditableMesh()
	local center, extent = fill(mesh, surface)
	local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	assert(status == Enum.CreateContentResult.Success, `Kit bake failed for {name}`)
	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry,
	})
	part.Name = `{name}{slot}`
	part.Anchored, part.CanTouch, part.CanQuery, part.CanCollide, part.CastShadow =
		true, false, false, false, false
	local named = if finish and finish.Material ~= "Glass" then finish.Material else nil
	part.Material = if named
		then (Enum.Material :: any)[named]
		else materials[if finish then "Glass" else slot]
	if slot == "Glass" or (finish and finish.Material == "Glass") then
		part.Reflectance = 0.15
	end
	local tone = if finish then finish.Color else nil
	return {
		Proto = part,
		Offset = center,
		Extent = extent,
		Slot = slot,
		Color = if tone then Color3.fromRGB(tone[1], tone[2], tone[3]) else nil,
	}
end

function Foundry.Create(cleanup: typeof(Trove.new())): Kit
	local kit: Kit = { Supported = false, Ready = 0, Modules = {} }
	local probed, probe = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not probed or not probe then
		return kit
	end
	probe:Destroy()
	kit.Supported = true
	cleanup:Add(task.defer(function()
		for _, module in Catalog do
			local result = Mesh.Build(module)
			if module.Socket == "Street" then
				Knock.Learn(module.Name, result)
			end
			local pieces: { Piece } = {}
			for _, slot in Mesh.Slots do
				local surface = result.Surfaces[slot]
				if surface then
					local piece =
						cast(module.Name, slot, surface, if module.Finish then module.Finish[slot] else nil)
					cleanup:Add(piece.Proto)
					table.insert(pieces, piece)
					task.wait()
				end
			end
			kit.Modules[module.Name] = pieces
			kit.Ready += 1
		end
	end))
	return kit
end

return Foundry
