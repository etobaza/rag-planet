--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ambience = require(ReplicatedStorage.Config.Ambience)
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Soundscape = require(ReplicatedStorage.World.Soundscape)
local Blasts = require(script.Parent.Parent.FlightController.Blasts)
local Downed = require(script.Parent.Parent.FlightController.Downed)
local Catalog = require(script.Parent.Parent.FlightController.Kit.Catalog)
local Ground = require(script.Parent.Parent.FlightController.Kit.Ground)
local Street = require(script.Parent.Parent.FlightController.Kit.Street)
local Beds = require(script.Parent.Beds)

export type Slot = {
	Id: number,
	Path: string,
	X: number,
	Y: number,
	Z: number,
	Level: number,
	Applied: number,
	Target: number,
	Sound: Sound?,
}
export type State = {
	Cells: { [number]: { number } },
	Stored: number,
	Queue: { number },
	CellX: number,
	CellZ: number,
	Low: boolean,
	Cap: number,
	Dirty: boolean,
	Downed: number,
	Blasts: number,
	Sites: { number },
	Slots: { Slot },
	Picks: { number },
	Count: number,
	Reach: { [string]: number },
	Mute: { [string]: number },
	Random: Random,
}

local Emitters = {}

local scale, size, radius = Planet.SurfaceScale, Planet.Cell, Planet.CityRadius
local seed = Planet.Cities[1].Seed
local base = Planet.RenderHeight
local stride, width, span = 5, 6, 1024
local keys: { string } = {}
local codes: { [string]: number } = {}
local paths: { string } = {}
local limits: { number } = {}
local lifts: { number } = {}
local halves: { [string]: Vector3 } = {}
for key in Ambience.Emitters do
	table.insert(keys, key)
end
table.sort(keys)
for code, key in keys do
	codes[key] = code
	paths[code] = `{Ambience.Category}/{key}`
	limits[code] = Ambience.Emitters[key].Limit
	lifts[code] = Ambience.Emitters[key].Height
end
for _, module in Catalog do
	if Ambience.Props[module.Name] then
		halves[module.Name] = Vector3.new(module.Size[1] / 2, 0, module.Size[3] / 2)
	end
end

local function address(x: number, z: number): number
	return (x + span / 2) * span + z + span / 2
end

local function add(list: { number }, code: number, east: number, south: number, index: number)
	local at = #list
	list[at + 1], list[at + 2], list[at + 3] = code, east * scale, base + lifts[code] * scale
	list[at + 4], list[at + 5] = south * scale, index
end

local function survey(x: number, z: number): { number }
	local list: { number } = {}
	local lot = Layout.Describe(x, z, seed, radius, size)
	if lot.Kind == "Wild" then
		return list
	end
	local east, south = x * size, z * size
	local order = 0
	Street.Visit(lot, function(name, px, _py, pz, facing, _sway)
		order += 1
		local key = Ambience.Props[name]
		if key then
			local half = halves[name]
			local ox, oz = Ground.Turn(facing, half.X, half.Z)
			add(list, codes[key], east + px + ox, south + pz + oz, order)
		end
	end)
	if lot.Kind == "Park" and not lot.Clear then
		local left, front, _, _, wide, deep = Ground.Grid(lot)
		local column, row = Ground.Middle(lot)
		if Ground.Tiles(lot)(column, row) == Ambience.PondTone then
			local px, pz = left + (column + 0.5) * wide, front + (row + 0.5) * deep
			add(list, codes[Ambience.Pond], east + px, south + pz, 0)
		end
	end
	return list
end

function Emitters.Create(): State
	local sites: { number } = {}
	for id = 1, Layout.Landmarks do
		local site = Ambience.Landmarks[id]
		if site then
			local east, south = Soundscape.Site(id)
			add(sites, codes[site.Key], east, south, 0)
		end
	end
	local slots: { Slot } = {}
	for index = 1, Ambience.EmitterVoices[1] + Ambience.EmitterSpare do
		slots[index] =
			{ Id = 0, Path = "", X = 0, Y = 0, Z = 0, Level = 0, Applied = 0, Target = 0, Sound = nil }
	end
	return {
		Cells = {},
		Stored = 0,
		Queue = {},
		CellX = math.huge,
		CellZ = math.huge,
		Low = false,
		Cap = 0,
		Dirty = true,
		Downed = -1,
		Blasts = -1,
		Sites = sites,
		Slots = slots,
		Picks = table.create(Ambience.EmitterVoices[1] * width, 0),
		Count = 0,
		Reach = {},
		Mute = {},
		Random = Random.new(),
	}
end

local function slotOf(state: State, id: number): Slot?
	for _, slot in state.Slots do
		if slot.Id == id then
			return slot
		end
	end
	return nil
end

local function reachOf(state: State, audio: any, path: string): number
	local reach = state.Reach[path]
	if not reach then
		reach = audio:Reach(path) or 0
		state.Reach[path] = reach
	end
	return reach
end

local function pick(state: State, id: number, code: number, x: number, y: number, z: number, score: number)
	local picks = state.Picks
	local same, weakest, last = 0, 0, 0
	for at = 1, state.Count * width, width do
		if picks[at + 1] == code then
			same += 1
			if weakest == 0 or picks[at + 5] > picks[weakest + 5] then
				weakest = at
			end
		end
		if last == 0 or picks[at + 5] > picks[last + 5] then
			last = at
		end
	end
	local at = if same >= limits[code] then weakest elseif state.Count >= state.Cap then last else 0
	if at == 0 then
		at = state.Count * width + 1
		state.Count += 1
	elseif picks[at + 5] <= score then
		return
	end
	picks[at], picks[at + 1], picks[at + 2], picks[at + 3] = id, code, x, y
	picks[at + 4], picks[at + 5] = z, score
end

local function offer(
	state: State,
	audio: any,
	eye: Vector3,
	now: number,
	list: { number },
	x: number,
	z: number,
	first: number
)
	for at = 1, #list, stride do
		local code, px, py, pz, index = list[at], list[at + 1], list[at + 2], list[at + 3], list[at + 4]
		local path = paths[code]
		local reach = reachOf(state, audio, path)
		if reach <= 0 or now < (state.Mute[path] or 0) then
			continue
		end
		local id = first + at
		local held = slotOf(state, id) ~= nil
		local score = (Vector3.new(px, py, pz) - eye).Magnitude / reach
		if score >= (if held then 1 else Ambience.EmitterStart) then
			continue
		end
		if index > 0 and (Downed.Has(x, z, index) or Blasts.Hit(px / scale, pz / scale)) then
			continue
		end
		pick(state, id, code, px, py, pz, if held then score * Ambience.EmitterHold else score)
	end
end

local function assign(state: State)
	local picks = state.Picks
	for _, slot in state.Slots do
		slot.Target = 0
	end
	for at = 1, state.Count * width, width do
		local slot = slotOf(state, picks[at])
		if slot then
			slot.Target = 1
			continue
		end
		local free = slotOf(state, 0)
		if free then
			free.Id, free.Path, free.Level, free.Applied, free.Target =
				picks[at], paths[picks[at + 1]], 0, 0, 1
			free.X, free.Y, free.Z = picks[at + 2], picks[at + 3], picks[at + 4]
		else
			state.Dirty = true
		end
	end
end

local function choose(state: State, audio: any, eye: Vector3, now: number)
	state.Dirty = false
	state.Count = 0
	offer(state, audio, eye, now, state.Sites, 0, 0, -span)
	if state.Low then
		for x = state.CellX - 1, state.CellX + 1 do
			for z = state.CellZ - 1, state.CellZ + 1 do
				local list = state.Cells[address(x, z)]
				if list then
					offer(state, audio, eye, now, list, x, z, address(x, z) * span)
				end
			end
		end
	end
	assign(state)
end

local function sound(state: State, audio: any, slot: Slot, dt: number, now: number)
	slot.Level = Beds.Ease(slot.Level, slot.Target, dt, Ambience.EmitterFade)
	local playing = slot.Sound
	if slot.Target == 0 and slot.Level <= 0 then
		if playing then
			audio:Stop(playing)
		end
		slot.Id, slot.Sound = 0, nil
	elseif playing and math.abs(slot.Level - slot.Applied) > 0.004 then
		audio:SetLevel(playing, slot.Level)
		slot.Applied = slot.Level
	elseif not playing then
		local made: Sound? = audio:Drone(slot.Path, Vector3.new(slot.X, slot.Y, slot.Z), slot.Level, 1)
		if made then
			made.TimePosition = state.Random:NextNumber() * made.TimeLength
			slot.Sound, slot.Applied = made, slot.Level
		else
			state.Mute[slot.Path] = now + Ambience.Retry
			slot.Id, state.Dirty = 0, true
		end
	end
end

function Emitters.Aim(state: State, eye: Vector3)
	local x, z = Soundscape.Cell(eye.X / scale, eye.Z / scale)
	local low = eye.Y - base < Ambience.PropCeiling
	state.Dirty = true
	if x == state.CellX and z == state.CellZ and low == state.Low then
		return
	end
	state.CellX, state.CellZ, state.Low = x, z, low
	table.clear(state.Queue)
	if not low then
		return
	end
	if state.Stored + 9 > Ambience.CellStore then
		table.clear(state.Cells)
		state.Stored = 0
	end
	for ring = 0, 1 do
		for dx = -1, 1 do
			for dz = -1, 1 do
				local key = address(x + dx, z + dz)
				if math.max(math.abs(dx), math.abs(dz)) == ring and not state.Cells[key] then
					table.insert(state.Queue, key)
				end
			end
		end
	end
end

function Emitters.Step(state: State, audio: any, eye: Vector3, dt: number, now: number, cap: number)
	local key = table.remove(state.Queue, 1)
	if key then
		state.Cells[key] = survey(key // span - span / 2, key % span - span / 2)
		state.Stored += 1
		state.Dirty = true
	end
	if Downed.Revision ~= state.Downed or Blasts.Revision ~= state.Blasts or cap ~= state.Cap then
		state.Downed, state.Blasts, state.Cap, state.Dirty = Downed.Revision, Blasts.Revision, cap, true
	end
	if state.Dirty then
		choose(state, audio, eye, now)
	end
	for _, slot in state.Slots do
		if slot.Id ~= 0 then
			sound(state, audio, slot, dt, now)
		end
	end
end

function Emitters.Clear(state: State, audio: any)
	for _, slot in state.Slots do
		if slot.Sound and audio then
			audio:Stop(slot.Sound)
		end
		slot.Id, slot.Sound, slot.Level, slot.Applied, slot.Target = 0, nil, 0, 0, 0
	end
	table.clear(state.Cells)
	table.clear(state.Queue)
	state.Stored, state.Count, state.Dirty = 0, 0, true
	state.CellX, state.CellZ = math.huge, math.huge
end

return Emitters
