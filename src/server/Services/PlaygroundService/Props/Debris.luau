--!strict

local Jobs = require(script.Parent.Parent.Jobs)
local Materials = require(script.Parent.Materials)
local Pieces = require(script.Parent.Pieces)
local PropTypes = require(script.Parent.Types)

type State = PropTypes.State
type Piece = PropTypes.Piece
type Record = PropTypes.Record

local Debris = {}

local flyingCap = 180
local totalCap = 300
local speedCap = 120
local debrisLife = 28
local shardLife = 9
local fadeSteps = 3

local function finish(state: State, index: number)
	local list = state.Debris
	local record = list[index]
	if not record.Settled then
		state.Flying -= 1
	end
	list[index] = list[#list]
	list[#list] = nil
end

local function fade(record: Record)
	record.Fade += 1
	local piece = record.Piece
	local main = piece.Main
	main.Anchored = true
	main.CFrame -= Vector3.new(0, 0.5, 0)
	for _, saved in piece.Parts do
		if saved.Transparency < 1 then
			saved.Part.Transparency = saved.Transparency + (1 - saved.Transparency) * record.Fade / fadeSteps
		end
	end
	if record.Fade >= fadeSteps then
		Pieces.Hide(piece.Parts)
	end
end

local function step(state: State, dt: number): boolean
	local now = os.clock()
	local list = state.Debris
	local index = 1
	while index <= #list do
		local record = list[index]
		local main = record.Piece.Main
		if not record.Settled then
			if main.AssemblyLinearVelocity.Magnitude < 0.6 then
				record.Still += dt
				if record.Still >= 0.6 then
					record.Settled = true
					state.Flying -= 1
					main.Anchored = true
				end
			else
				record.Still = 0
			end
		end
		if now - record.Born >= record.Life then
			if not record.Settled then
				record.Settled = true
				state.Flying -= 1
			end
			fade(record)
			if record.Fade >= fadeSteps then
				finish(state, index)
				continue
			end
		end
		index += 1
	end
	if #list == 0 then
		state.DebrisJob = nil
		return false
	end
	return true
end

function Debris.Room(state: State): boolean
	return state.Flying < flyingCap and #state.Debris < totalCap
end

function Debris.Launch(state: State, piece: Piece, velocity: Vector3, spin: Vector3): boolean
	if not Debris.Room(state) or Materials.Take(state.Bucket, os.clock(), 1) < 1 then
		return false
	end
	Pieces.Release(piece.Parts, state.Folder)
	local main = piece.Main
	local speed = velocity.Magnitude
	main.AssemblyLinearVelocity = if speed > speedCap then velocity.Unit * speedCap else velocity
	main.AssemblyAngularVelocity = spin
	local size = main.Size
	table.insert(state.Debris, {
		Piece = piece,
		Born = os.clock(),
		Still = 0,
		Settled = false,
		Life = if size.X * size.Y * size.Z < 8 then shardLife else debrisLife,
		Fade = 0,
	})
	state.Flying += 1
	if not state.DebrisJob then
		state.DebrisJob = Jobs.Every(state.Context, "Props Debris", 0.2, function(dt: number)
			return step(state, dt)
		end)
	end
	return true
end

function Debris.Forget(state: State, piece: Piece)
	local list = state.Debris
	for index = #list, 1, -1 do
		if list[index].Piece == piece then
			finish(state, index)
		end
	end
end

function Debris.Clear(state: State)
	table.clear(state.Debris)
	state.Flying = 0
	Jobs.Stop(state.DebrisJob)
	state.DebrisJob = nil
end

return Debris
