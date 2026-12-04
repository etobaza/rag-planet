--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)

type Cell = { Casters: { Caster }, Eye: Vector3, Slack: number }
type Caster = { Part: BasePart, Reach: number, At: Vector3, Since: number, Off: boolean, Cell: Cell }

local Shadows = {}
local config = Sandbox.Shadows
local casters: { [BasePart]: Caster } = {}
local cells: { Cell } = {}
local grid: { [number]: Cell } = {}
local connection: RBXScriptConnection? = nil
local cursor, left = 0, 0
local swept = Vector3.zero
local wake = math.huge
local stats = { Casters = 0, Off = 0, Writes = 0 }

local function cellAt(position: Vector3): Cell
	local key = math.floor(position.X / config.Grid) * 8192 + math.floor(position.Z / config.Grid)
	local cell = grid[key]
	if cell then
		return cell
	end
	local made: Cell = { Casters = {}, Eye = Vector3.zero, Slack = 0 }
	grid[key] = made
	table.insert(cells, made)
	return made
end

local function leave(caster: Caster)
	local list = caster.Cell.Casters
	local index = table.find(list, caster)
	if index then
		list[index] = list[#list]
		table.remove(list)
	end
end

local function cast(caster: Caster, on: boolean)
	caster.Off = not on
	caster.Part.CastShadow = on
	stats.Off += if on then -1 else 1
	stats.Writes += 1
end

local function visit(cell: Cell, eye: Vector3, now: number): number
	local slack = math.huge
	for _, caster in cell.Casters do
		local reach = caster.Reach
		local edge = reach * config.Leave
		local distance = (caster.At - eye).Magnitude
		if caster.Off then
			if distance < reach then
				cast(caster, true)
				slack = math.min(slack, edge - distance)
			else
				slack = math.min(slack, distance - reach)
			end
		elseif distance <= edge then
			slack = math.min(slack, edge - distance)
		elseif now - caster.Since < config.Rest then
			slack = 0
			wake = math.min(wake, caster.Since + config.Rest)
		else
			cast(caster, false)
			slack = math.min(slack, distance - reach)
		end
	end
	cell.Eye, cell.Slack = eye, slack
	return #cell.Casters
end

local function step()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	if left == 0 then
		if now < wake and (eye - swept).Magnitude < config.Step then
			return
		end
		left, swept, wake = #cells, eye, math.huge
	end
	debug.profilebegin("Sandbox playground shadows")
	local budget = config.Checks
	while left > 0 and budget > 0 do
		left -= 1
		cursor = cursor % #cells + 1
		local cell = cells[cursor]
		if (eye - cell.Eye).Magnitude >= cell.Slack then
			budget -= visit(cell, eye, now)
		end
	end
	debug.profileend()
end

function Shadows.Track(part: BasePart, now: number)
	if casters[part] or not part.CastShadow then
		return
	end
	local size = part.Size
	local span = math.sqrt(size.X * size.Y * size.Z / math.min(size.X, size.Y, size.Z))
	local at = part.Position
	local cell = cellAt(at)
	local caster: Caster = {
		Part = part,
		Reach = math.min(config.Cap, config.Base + span * config.Scale),
		At = at,
		Since = now,
		Off = false,
		Cell = cell,
	}
	casters[part] = caster
	table.insert(cell.Casters, caster)
	cell.Slack = 0
	wake = math.min(wake, now + config.Rest)
	stats.Casters += 1
end

function Shadows.Disturbed(part: BasePart, at: Vector3, now: number)
	local caster = casters[part]
	if not caster then
		return
	end
	caster.At, caster.Since = at, now
	if caster.Off then
		cast(caster, true)
	end
	local cell = cellAt(at)
	if cell ~= caster.Cell then
		leave(caster)
		caster.Cell = cell
		table.insert(cell.Casters, caster)
	end
	cell.Slack = 0
	wake = math.min(wake, now + config.Rest)
end

function Shadows.Forget(part: BasePart)
	local caster = casters[part]
	if not caster then
		return
	end
	casters[part] = nil
	leave(caster)
	stats.Casters -= 1
	if caster.Off then
		stats.Off -= 1
		part.CastShadow = true
	end
end

function Shadows.Casts(part: BasePart): boolean
	return casters[part] ~= nil or part.CastShadow
end

function Shadows.Start()
	connection = RunService.Heartbeat:Connect(step)
end

function Shadows.Stats(): { [string]: number }
	return { Casters = stats.Casters, Off = stats.Off, Writes = stats.Writes, Cells = #cells }
end

function Shadows.Destroy()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	for part, caster in casters do
		if caster.Off then
			part.CastShadow = true
		end
	end
	table.clear(casters)
	table.clear(cells)
	table.clear(grid)
	cursor, left, wake = 0, 0, math.huge
	stats.Casters, stats.Off = 0, 0
end

return Shadows
