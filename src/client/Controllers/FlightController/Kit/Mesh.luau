--!strict

local Mesh = { Slots = table.freeze({ "Wall", "Trim", "Glass", "Metal", "Dark" }) }

export type Socket = "Wall" | "Ground" | "Wound" | "Overlay" | "Corner" | "Roof" | "Street"
export type Finish = { Color: { number }, Material: string }
export type Surface = { Quads: { number }, Shades: { number } }
export type Result = {
	Surfaces: { [string]: Surface },
	Low: { number },
	High: { number },
	Quads: number,
	Solids: { number },
}
local solids: { [{ any }]: { number } } = setmetatable({}, { __mode = "k" }) :: any

local Face = {}
Face.__index = Face
type Fields = { Corners: { number }, Slot: string, Shade: number, Used: boolean, Faces: { any } }
export type Face = typeof(setmetatable({} :: Fields, Face))
export type Module = {
	Name: string,
	Socket: Socket,
	Size: { number },
	Build: (base: Face) -> (),
	Finish: { [string]: Finish }?,
	Proxy: { { number } }?,
	Shell: { { number } }?,
	Free: boolean?,
	Organic: boolean?,
}
export type Sides = { Front: Face, Back: Face, Left: Face, Right: Face, Top: Face, Bottom: Face }

local function defect(condition: any, message: string)
	if not condition then
		error(`[defect] {message}`, 0)
	end
end

local function make(faces: { any }, corners: { number }, slot: string, shade: number): Face
	local face =
		setmetatable({ Corners = corners, Slot = slot, Shade = shade, Used = false, Faces = faces }, Face)
	table.insert(faces, face)
	return face
end

local function edge(c: { number }, from: number, to: number): (number, number, number, number)
	local x, y, z =
		c[to * 3 + 1] - c[from * 3 + 1], c[to * 3 + 2] - c[from * 3 + 2], c[to * 3 + 3] - c[from * 3 + 3]
	local length = math.sqrt(x * x + y * y + z * z)
	if length < 1e-9 then
		return 0, 0, 0, 0
	end
	return x / length, y / length, z / length, length
end

local function blend(c: { number }, from: number, to: number, t: number, out: { number })
	for axis = 1, 3 do
		table.insert(out, c[from * 3 + axis] + (c[to * 3 + axis] - c[from * 3 + axis]) * t)
	end
end

local function normal(c: { number }): (number, number, number)
	local ux, uy, uz = c[4] - c[1], c[5] - c[2], c[6] - c[3]
	local vx, vy, vz = c[10] - c[1], c[11] - c[2], c[12] - c[3]
	local x, y, z = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
	local length = math.sqrt(x * x + y * y + z * z)
	return x / length, y / length, z / length
end

local function area(c: { number }): number
	local ax, ay, az = c[7] - c[1], c[8] - c[2], c[9] - c[3]
	local bx, by, bz = c[10] - c[4], c[11] - c[5], c[12] - c[6]
	local x, y, z = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
	return math.sqrt(x * x + y * y + z * z) / 2
end

function Face.Paint(self: Face, slot: string, shade: number?): Face
	defect(table.find(Mesh.Slots, slot), `unknown slot {slot}`)
	self.Slot = slot
	self.Shade = shade or self.Shade
	return self
end

function Face.Split(self: Face, axis: "U" | "V", sizes: { number }): { Face }
	defect(not self.Used, "a face was split after it was already replaced")
	self.Used = true
	local c = self.Corners
	local _, _, _, length = edge(c, 0, if axis == "U" then 1 else 3)
	local fixed, flexible = 0, 0
	for _, size in sizes do
		defect(size >= 0, "split sizes cannot be negative")
		fixed += size
		flexible += if size == 0 then 1 else 0
	end
	local rest = length - fixed
	defect(rest > -1e-6, `split sizes total {fixed} but the face is only {length} long`)
	defect(flexible > 0 or rest < 1e-6, `split sizes total {fixed} and leave {rest} uncovered`)
	local parts: { Face } = {}
	local from = 0
	for index, size in sizes do
		local span = if size > 0 then size else rest / flexible
		local to = if index == #sizes then 1 else from + span / length
		defect(to - from > 1e-6, "a split left an empty piece")
		local corners: { number } = {}
		if axis == "U" then
			blend(c, 0, 1, from, corners)
			blend(c, 0, 1, to, corners)
			blend(c, 3, 2, to, corners)
			blend(c, 3, 2, from, corners)
		else
			blend(c, 0, 3, from, corners)
			blend(c, 1, 2, from, corners)
			blend(c, 1, 2, to, corners)
			blend(c, 0, 3, to, corners)
		end
		table.insert(parts, make(self.Faces, corners, self.Slot, self.Shade))
		from = to
	end
	return parts
end

function Face.Grid(self: Face, columns: number, rows: number): { Face }
	local cells: { Face } = {}
	for _, row in self:Split("V", table.create(rows, 0)) do
		for _, cell in row:Split("U", table.create(columns, 0)) do
			table.insert(cells, cell)
		end
	end
	return cells
end

function Face.Extrude(self: Face, depth: number, insetU: number?, insetV: number?): (Face, { Face })
	defect(not self.Used, "a face was extruded after it was already replaced")
	self.Used = true
	local c = self.Corners
	local iu, iv = insetU or 0, insetV or insetU or 0
	defect(depth ~= 0 or iu ~= 0 or iv ~= 0, "an extrusion needs a depth or an inset")
	local nx, ny, nz = normal(c)
	local ax, ay, az, bottom = edge(c, 0, 1)
	local bx, by, bz, right = edge(c, 1, 2)
	local cx, cy, cz, top = edge(c, 3, 2)
	local dx, dy, dz, left = edge(c, 0, 3)
	defect(
		math.min(bottom, top) > iu * 2 and math.min(left, right) > iv * 2,
		"an inset is wider than its face"
	)
	local q = {
		c[1] + ax * iu + dx * iv + nx * depth,
		c[2] + ay * iu + dy * iv + ny * depth,
		c[3] + az * iu + dz * iv + nz * depth,
		c[4] - ax * iu + bx * iv + nx * depth,
		c[5] - ay * iu + by * iv + ny * depth,
		c[6] - az * iu + bz * iv + nz * depth,
		c[7] - cx * iu - bx * iv + nx * depth,
		c[8] - cy * iu - by * iv + ny * depth,
		c[9] - cz * iu - bz * iv + nz * depth,
		c[10] + cx * iu - dx * iv + nx * depth,
		c[11] + cy * iu - dy * iv + ny * depth,
		c[12] + cz * iu - dz * iv + nz * depth,
	}
	local recess = if depth < 0 then 0.8 else 1
	local sides: { Face } = {}
	for index = 0, 3 do
		local next = (index + 1) % 4
		local corners = {
			c[index * 3 + 1],
			c[index * 3 + 2],
			c[index * 3 + 3],
			c[next * 3 + 1],
			c[next * 3 + 2],
			c[next * 3 + 3],
			q[next * 3 + 1],
			q[next * 3 + 2],
			q[next * 3 + 3],
			q[index * 3 + 1],
			q[index * 3 + 2],
			q[index * 3 + 3],
		}
		local side = make(self.Faces, corners, self.Slot, self.Shade * recess)
		side.Used = area(corners) < 1e-9
		table.insert(sides, side)
	end
	return make(self.Faces, q, self.Slot, self.Shade * (if depth < 0 then 0.9 else 1)), sides
end

function Face.Inset(self: Face, insetU: number, insetV: number?): Face
	return (self:Extrude(0, insetU, insetV))
end

function Face.Box(self: Face, height: number, insetU: number?, insetV: number?): (Face, { Face })
	local inner = if (insetU or 0) ~= 0 or (insetV or insetU or 0) ~= 0
		then self:Inset(insetU or 0, insetV)
		else self
	return inner:Extrude(height)
end

local function quad(anchor: Face, slot: string, corners: { number }): Face
	return make(anchor.Faces, corners, slot, 1)
end

function Mesh.Block(anchor: Face, low: { number }, high: { number }, slot: string): Sides
	local x0, y0, z0, x1, y1, z1 = low[1], low[2], low[3], high[1], high[2], high[3]
	defect(x1 > x0 and y1 > y0 and z1 > z0, "a block needs its high corner above its low corner")
	defect(table.find(Mesh.Slots, slot), `unknown slot {slot}`)
	local list = solids[anchor.Faces]
	if list then
		table.move({ x0, y0, z0, x1, y1, z1 }, 1, 6, #list + 1, list)
	end
	return {
		Front = quad(anchor, slot, { x0, y0, z1, x1, y0, z1, x1, y1, z1, x0, y1, z1 }),
		Back = quad(anchor, slot, { x1, y0, z0, x0, y0, z0, x0, y1, z0, x1, y1, z0 }),
		Right = quad(anchor, slot, { x1, y0, z1, x1, y0, z0, x1, y1, z0, x1, y1, z1 }),
		Left = quad(anchor, slot, { x0, y0, z0, x0, y0, z1, x0, y1, z1, x0, y1, z0 }),
		Top = quad(anchor, slot, { x0, y1, z1, x1, y1, z1, x1, y1, z0, x0, y1, z0 }),
		Bottom = quad(anchor, slot, { x0, y0, z0, x1, y0, z0, x1, y0, z1, x0, y0, z1 }),
	}
end

function Mesh.Beam(
	anchor: Face,
	from: { number },
	to: { number },
	width: number,
	height: number,
	slot: string
)
	local ax, ay, az = to[1] - from[1], to[2] - from[2], to[3] - from[3]
	local length = math.sqrt(ax * ax + ay * ay + az * az)
	defect(length > 1e-6 and width > 0 and height > 0, "a beam needs a length and a section")
	local reach = math.max(width, height) / 2
	local list = solids[anchor.Faces] or {}
	table.move({
		math.min(from[1], to[1]) - reach,
		math.min(from[2], to[2]) - reach,
		math.min(from[3], to[3]) - reach,
		math.max(from[1], to[1]) + reach,
		math.max(from[2], to[2]) + reach,
		math.max(from[3], to[3]) + reach,
	}, 1, 6, #list + 1, list)
	ax, ay, az = ax / length, ay / length, az / length
	local sx, sy, sz = az, 0, -ax
	if math.abs(ay) > 0.999 then
		sx, sy, sz = 1, 0, 0
	end
	local side = math.sqrt(sx * sx + sy * sy + sz * sz)
	sx, sy, sz = sx / side * width / 2, sy / side * width / 2, sz / side * width / 2
	local ux, uy, uz = (ay * sz - az * sy), (az * sx - ax * sz), (ax * sy - ay * sx)
	local up = math.sqrt(ux * ux + uy * uy + uz * uz)
	ux, uy, uz = ux / up * height / 2, uy / up * height / 2, uz / up * height / 2
	local function corner(out: { number }, tip: { number }, a: number, b: number)
		table.insert(out, tip[1] + sx * a + ux * b)
		table.insert(out, tip[2] + sy * a + uy * b)
		table.insert(out, tip[3] + sz * a + uz * b)
	end
	local rim = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	local near: { number }, far: { number } = {}, {}
	for index = 1, 4 do
		local here, after = rim[index], rim[index % 4 + 1]
		local wall: { number } = {}
		corner(wall, from, here[1], here[2])
		corner(wall, from, after[1], after[2])
		corner(wall, to, after[1], after[2])
		corner(wall, to, here[1], here[2])
		quad(anchor, slot, wall)
		corner(far, to, here[1], here[2])
		corner(near, from, rim[5 - index][1], rim[5 - index][2])
	end
	quad(anchor, slot, far)
	quad(anchor, slot, near)
end

local function start(socket: Socket, size: { number }): { number }
	local w, h, d = size[1], size[2], size[3]
	if socket == "Corner" or socket == "Roof" or socket == "Street" then
		return { 0, 0, d, w, 0, d, w, 0, 0, 0, 0, 0 }
	end
	return { 0, 0, 0, w, 0, 0, w, h, 0, 0, h, 0 }
end

local function onSocket(module: Module, c: { number }): boolean
	local flat = module.Socket == "Corner" or module.Socket == "Roof" or module.Socket == "Street"
	local plane, across = if flat then 2 else 3, if flat then 3 else 2
	for index = 0, 3 do
		local along, other = c[index * 3 + 1], c[index * 3 + across]
		if
			math.abs(c[index * 3 + plane]) > 1e-6
			or along < -1e-6
			or along > module.Size[1] + 1e-6
			or other < -1e-6
			or other > module.Size[across] + 1e-6
		then
			return false
		end
	end
	return true
end

function Mesh.Build(module: Module): Result
	local faces: { Face } = {}
	solids[faces] = {}
	module.Build(make(faces, start(module.Socket, module.Size), "Wall", 1))
	local result: Result = {
		Surfaces = {},
		Low = { math.huge, math.huge, math.huge },
		High = { -math.huge, -math.huge, -math.huge },
		Quads = 0,
		Solids = solids[faces],
	}
	for _, face in faces do
		if face.Used or onSocket(module, face.Corners) then
			continue
		end
		defect(area(face.Corners) > 1e-6, `{module.Name} has a face with no area`)
		local surface = result.Surfaces[face.Slot]
		if not surface then
			surface = { Quads = {}, Shades = {} }
			result.Surfaces[face.Slot] = surface
		end
		for index, value in face.Corners do
			local axis = (index - 1) % 3 + 1
			result.Low[axis] = math.min(result.Low[axis], value)
			result.High[axis] = math.max(result.High[axis], value)
			table.insert(surface.Quads, value)
		end
		table.insert(surface.Shades, face.Shade)
		result.Quads += 1
	end
	return result
end

local reach: { [Socket]: { number } } = {
	Wall = { 0, 1, 0.85 },
	Ground = { 0, 0, 1.55 },
	Wound = { 0, 0, 0.2 },
	Overlay = { 0, 0, 1.3 },
	Corner = { 0.85, 1, 0.85 },
	Roof = { 0, 7, 0 },
	Street = { 0, 14, 0 },
}

function Mesh.Envelope(module: Module): { number }
	local extra, size = reach[module.Socket], module.Size
	return { size[1] + extra[1], size[2] + extra[2], size[3] + extra[3] }
end

Mesh.Normal = normal
Mesh.Area = area

return Mesh
