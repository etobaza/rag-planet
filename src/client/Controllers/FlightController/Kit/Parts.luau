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

return Parts
