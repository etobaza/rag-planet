--!strict

local Mesh = require("./Mesh")

local Parts = {}

function Parts.Opening(
	bay: Mesh.Face,
	width: number,
	height: number,
	sill: number
): (Mesh.Face, Mesh.Face, Mesh.Face)
	local rows = bay:Split("V", { sill, height, 0 })
	return rows[2]:Split("U", { 0, width, 0 })[2], rows[3], rows[1]
end

function Parts.Sill(apron: Mesh.Face, width: number, thickness: number, reach: number): Mesh.Face
	local rows = apron:Split("V", { 0, thickness })
	rows[2]:Split("U", { 0, width, 0 })[2]:Paint("Trim"):Extrude(reach)
	return rows[1]
end

function Parts.Lintel(head: Mesh.Face, width: number, thickness: number, reach: number): Mesh.Face
	local rows = head:Split("V", { thickness, 0 })
	rows[1]:Split("U", { 0, width, 0 })[2]:Paint("Trim"):Extrude(reach)
	return rows[2]
end

local function bars(count: number, bar: number): { number }
	local sizes = {}
	for index = 1, count do
		table.insert(sizes, 0)
		if index < count then
			table.insert(sizes, bar)
		end
	end
	return sizes
end

function Parts.Panes(field: Mesh.Face, columns: number, rows: number, bar: number)
	for row, strip in field:Split("V", bars(rows, bar)) do
		if row % 2 == 0 then
			continue
		end
		for column, pane in strip:Split("U", bars(columns, bar)) do
			if column % 2 == 1 then
				pane:Paint("Glass", 0.86 + 0.14 * ((row + column) / 2 % 2))
			end
		end
	end
end

function Parts.Glazing(
	opening: Mesh.Face,
	reveal: number,
	frame: number,
	columns: number,
	rows: number,
	slot: string?
)
	Parts.Panes(opening:Extrude(-reveal):Paint(slot or "Trim", 1):Inset(frame), columns, rows, frame * 0.7)
end

function Parts.Window(
	bay: Mesh.Face,
	width: number,
	height: number,
	sill: number,
	columns: number,
	rows: number
)
	local opening, head, apron = Parts.Opening(bay, width, height, sill)
	Parts.Sill(apron, width + 0.3, 0.14, 0.12)
	Parts.Lintel(head, width + 0.4, 0.3, 0.06)
	Parts.Glazing(opening, 0.28, 0.08, columns, rows)
end

function Parts.Courses(face: Mesh.Face, count: number, relief: number)
	for index, course in face:Split("V", table.create(count, 0)) do
		if index % 2 == 0 then
			course:Paint(course.Slot, course.Shade * 0.93)
		else
			course:Extrude(relief)
		end
	end
end

function Parts.Ledge(base: Mesh.Face, low: number, high: number, teeth: { number })
	local block = Mesh.Block(base, { 0, low, 0.06 }, { 6, high, 0.2 }, "Trim")
	for index, tooth in block.Front:Split("U", teeth) do
		tooth:Extrude(0.04 + ((index * 5) % 4) * 0.07)
	end
end

function Parts.Post(
	base: Mesh.Face,
	x: number,
	z: number,
	size: number,
	low: number,
	high: number,
	slot: string
)
	return Mesh.Block(base, { x - size / 2, low, z - size / 2 }, { x + size / 2, high, z + size / 2 }, slot)
end

function Parts.Crown(
	base: Mesh.Face,
	low: { number },
	high: { number },
	slot: string,
	bulge: number,
	tone: number?
)
	local block = Mesh.Block(base, low, high, slot)
	local inset = math.min(high[1] - low[1], high[3] - low[3], (high[2] - low[2]) * 1.2) * 0.22
	local shade = tone or 1
	block.Top:Paint(slot, shade):Extrude(bulge * 1.4, inset)
	block.Bottom:Paint(slot, 0.7 * shade):Extrude(bulge * 0.6, inset * 1.3)
	block.Front:Paint(slot, 0.92 * shade):Extrude(bulge, inset)
	block.Back:Paint(slot, 0.78 * shade):Extrude(bulge, inset)
	block.Left:Paint(slot, 0.85 * shade):Extrude(bulge, inset)
	block.Right:Paint(slot, shade):Extrude(bulge, inset)
end

function Parts.Cafe(base: Mesh.Face, seats: { { number } }, shade: boolean)
	Mesh.Block(base, { 0.75, 0.7, 0.75 }, { 1.65, 0.76, 1.65 }, "Trim")
	Parts.Post(base, 1.2, 1.2, 0.08, 0, if shade then 2.25 else 0.7, "Metal")
	for _, seat in seats do
		local x, z, back = seat[1], seat[2], seat[3]
		Mesh.Block(base, { x, 0.42, z }, { x + 0.44, 0.47, z + 0.44 }, "Trim")
		Parts.Post(base, x + 0.22, z + 0.22, 0.06, 0, 0.42, "Metal")
		local low = { if back == 1 then x + 0.4 else x, 0.47, if back == 3 then z + 0.4 else z }
		local high =
			{ if back == 0 then x + 0.04 else x + 0.44, 0.92, if back == 2 then z + 0.04 else z + 0.44 }
		Mesh.Block(base, low, high, "Trim")
	end
	if shade then
		local cover = Mesh.Block(base, { 0.1, 2.25, 0.1 }, { 2.3, 2.33, 2.3 }, "Wall")
		cover.Top:Extrude(0.75, 1.02)
		cover.Bottom:Paint("Wall", 0.7)
	end
end

function Parts.Car(base: Mesh.Face)
	Mesh.Block(base, { 0.06, 0.28, 0.1 }, { 1.94, 0.94, 4.5 }, "Wall")
	Mesh.Block(base, { 0.18, 0.94, 1.2 }, { 1.82, 1.42, 3.5 }, "Glass")
	Mesh.Block(base, { 0.22, 1.42, 1.34 }, { 1.78, 1.5, 3.36 }, "Wall")
	for _, z in { 0.62, 3.3 } do
		Mesh.Block(base, { 0, 0, z }, { 0.24, 0.64, z + 0.68 }, "Glass")
		Mesh.Block(base, { 1.76, 0, z }, { 2, 0.64, z + 0.68 }, "Glass")
	end
end

return Parts
