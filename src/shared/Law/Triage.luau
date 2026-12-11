--!strict

local CityLayout = require("../World/CityLayout")
local Config = require("../Config/Law")
local Pursuit = require("./Pursuit")
local Roads = require("../World/Roads")
local Seeded = require("../Sandbox/Seeded")

export type Street = {
	X: number,
	Z: number,
	AlongX: number,
	AlongZ: number,
	Half: number,
	Walk: number,
	Side: number,
	Share: number,
	Length: number,
	AX: number,
	AZ: number,
	BX: number,
	BZ: number,
	CrossA: boolean,
	CrossB: boolean,
}

export type Post = { X: number, Z: number, FaceX: number, FaceZ: number, Role: string }

local Triage = {}
local kinds = Config.Trouble.Kinds
local steps = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

function Triage.Known(kind: string): boolean
	return kinds[kind] ~= nil
end

function Triage.Merge(current: string, incoming: string): string
	local a, b = kinds[current], kinds[incoming]
	if not a then
		return incoming
	elseif not b then
		return current
	end
	return if b.Rank > a.Rank then incoming else current
end

function Triage.Join(severity: number, add: number): number
	return math.clamp(severity + math.max(add, 0), 1, Config.Trouble.Cap)
end

function Triage.Fleet(kind: string, severity: number): { string }
	local row = kinds[kind]
	local due: { string } = {}
	if row then
		for index, name in row.Fleet do
			if severity >= row.At[index] then
				table.insert(due, name)
			end
		end
	end
	return due
end

function Triage.Air(kind: string, severity: number): boolean
	local row = kinds[kind]
	return row ~= nil and row.Air > 0 and severity >= row.Air
end

function Triage.Surrender(kind: string, armed: boolean, refused: number, roll: number): boolean
	local row = kinds[kind]
	if not row or row.Surrender <= 0 then
		return false
	elseif row.Surrender >= 1 then
		return true
	end
	local base = if armed then row.Surrender * 0.8 else row.Surrender
	return roll < 1 - (1 - base) * 0.5 ^ math.max(refused, 0)
end

local function class(map: Roads.Map, i: number, k: number, di: number, dk: number): number
	if di ~= 0 then
		return Roads.Class(map, 0, if di > 0 then i + 1 else i, k)
	end
	return Roads.Class(map, 1, i, if dk > 0 then k + 1 else k)
end

function Triage.Street(map: Roads.Map, x: number, z: number, scale: number): Street?
	local mx, mz = x / scale, z / scale
	local i, k = Pursuit.Node(map, mx, mz)
	if not i or not k then
		return nil
	end
	local cell = map.Cell
	local ax, az = (i + 0.5) * cell, (k + 0.5) * cell
	local best: Street? = nil
	local gap = math.huge
	for _, step in steps do
		local kind = class(map, i, k, step[1], step[2])
		if kind <= 0 then
			continue
		end
		local bx, bz = ax + step[1] * cell, az + step[2] * cell
		local dx, dz = bx - ax, bz - az
		local t = math.clamp(((mx - ax) * dx + (mz - az) * dz) / (cell * cell), 0, 1)
		local px, pz = ax + dx * t, az + dz * t
		local distance = (mx - px) ^ 2 + (mz - pz) ^ 2
		if distance < gap then
			gap = distance
			local cross = step[1] * (mz - pz) - step[2] * (mx - px)
			local side = if cross >= 0 then 1 else -1
			local si, sk = -step[2] * side, step[1] * side
			best = {
				X = px * scale,
				Z = pz * scale,
				AlongX = step[1],
				AlongZ = step[2],
				Half = CityLayout.Half[kind + 1] * scale,
				Walk = CityLayout.Walk[kind + 1] * scale,
				Side = side,
				Share = t,
				Length = cell * scale,
				AX = ax * scale,
				AZ = az * scale,
				BX = bx * scale,
				BZ = bz * scale,
				CrossA = class(map, i, k, si, sk) > 0,
				CrossB = class(map, i + step[1], k + step[2], si, sk) > 0,
			}
		end
	end
	return best
end

function Triage.Posts(street: Street, count: number): { Post }
	local posts = Config.Trouble.Posts
	local nx, nz = -street.AlongZ, street.AlongX
	local kerb = math.max(street.Half - 3, 4)
	local sides = { street.Side, 0, 0, -street.Side }
	local aheads = { 0, 1, -1, 0 }
	local out: { Post } = {}
	for index = 1, math.min(count, #sides) do
		local side, ahead = sides[index], aheads[index]
		local x = street.X + nx * side * kerb + street.AlongX * ahead * posts.Traffic
		local z = street.Z + nz * side * kerb + street.AlongZ * ahead * posts.Traffic
		local fx = if side ~= 0 then nx * side else street.AlongX * ahead
		local fz = if side ~= 0 then nz * side else street.AlongZ * ahead
		table.insert(
			out,
			{ X = x, Z = z, FaceX = fx, FaceZ = fz, Role = if side ~= 0 then "Crowd" else "Traffic" }
		)
	end
	return out
end

function Triage.Beat(street: Street, toward: number): { number }?
	if street.Walk <= 0 then
		return nil
	end
	local beat = Config.Patrol.Beat
	local nx, nz = -street.AlongZ * street.Side, street.AlongX * street.Side
	local offset = street.Half + street.Walk * 0.5
	local inset = offset
	local fromX, fromZ, toX, toZ = street.AX, street.AZ, street.BX, street.BZ
	local ux, uz = street.AlongX, street.AlongZ
	local first, last = street.CrossA, street.CrossB
	if toward < 0 then
		fromX, fromZ, toX, toZ = toX, toZ, fromX, fromZ
		ux, uz = -ux, -uz
		first, last = last, first
	end
	local startX, startZ = fromX + nx * offset + ux * inset, fromZ + nz * offset + uz * inset
	local endX, endZ = toX + nx * offset - ux * inset, toZ + nz * offset - uz * inset
	local points: { number } = {}
	if first then
		table.insert(points, startX + nx * beat.Turn)
		table.insert(points, startZ + nz * beat.Turn)
	end
	table.insert(points, startX)
	table.insert(points, startZ)
	local length = math.sqrt((endX - startX) ^ 2 + (endZ - startZ) ^ 2)
	local legs = math.max(1, math.ceil(length / beat.Leg))
	for leg = 1, legs do
		local share = leg / legs
		table.insert(points, startX + (endX - startX) * share)
		table.insert(points, startZ + (endZ - startZ) * share)
	end
	if last then
		table.insert(points, endX + nx * beat.Turn)
		table.insert(points, endZ + nz * beat.Turn)
	end
	return points
end

function Triage.Patrol(seed: number, turn: number): (string, number)
	local patrol = Config.Patrol
	local roll = Seeded.Unit(seed, turn, 1)
	local pick = patrol.Kinds[#patrol.Kinds]
	local sum = 0
	for index, weight in patrol.Weights do
		sum += weight
		if roll < sum then
			pick = patrol.Kinds[index]
			break
		end
	end
	return pick, Seeded.Range(seed, turn, 2, patrol.Gap[1], patrol.Gap[2])
end

return table.freeze(Triage)
