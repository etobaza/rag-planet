--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Rubble = require(script.Parent.Parent.Parent.Parent.Utils.Rubble)
local Materials = require(script.Parent.Materials)
local Pieces = require(script.Parent.Pieces)
local PropTypes = require(script.Parent.Types)

type State = PropTypes.State
type Piece = PropTypes.Piece
type Breakable = PropTypes.Breakable

local Trees = {}

local fallSeconds = 2.4
local fallAngle = math.rad(86)

function Trees.Group(pieces: { Piece }): { Piece }?
	local group: { Piece } = {}
	local trunk: Piece? = nil
	for _, piece in pieces do
		if piece.Name == "Trunk" then
			trunk = piece
		elseif piece.Name ~= "Stump" then
			table.insert(group, piece)
		end
	end
	if not trunk then
		return nil
	end
	table.insert(group, 1, trunk)
	return group
end

local function pivotOf(trunk: BasePart): Vector3
	if trunk:GetAttribute("Motion") then
		return trunk:GetPivot().Position
	end
	return trunk.CFrame:PointToWorldSpace(Vector3.new(0, -trunk.Size.Y / 2, 0))
end

local function away(state: State, base: Vector3, from: Vector3?): Vector3
	if from then
		local flat = (base - from) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.5 then
			return flat.Unit
		end
	end
	local best, gap = nil, 120
	for _, player in Players:GetPlayers() do
		local root = Crowd.Root(player)
		if root then
			local distance = (root.Position - base).Magnitude
			if distance < gap then
				best, gap = root.Position, distance
			end
		end
	end
	if best then
		local flat = (base - best) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.5 then
			return flat.Unit
		end
	end
	local angle = state.Context.Random:NextNumber(0, math.pi * 2)
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function tipOf(group: { Piece }, base: Vector3): Vector3
	local trunk = group[1].Parts[1]
	local tip = trunk.CFrame:PointToWorldSpace(Vector3.new(0, trunk.Part.Size.Y / 2, 0))
	for _, piece in group do
		for _, saved in piece.Parts do
			local at = saved.CFrame.Position
			if
				saved.Transparency < 1
				and saved.Part.Size.Magnitude > 6
				and (at - base).Magnitude > (tip - base).Magnitude
			then
				tip = at
			end
		end
	end
	return tip
end

local function land(
	state: State,
	breakable: Breakable,
	group: { Piece },
	base: Vector3,
	turn: CFrame,
	by: Player?
)
	local context = state.Context
	local tip = turn * tipOf(group, base)
	local along = tip - base
	local length = math.max(along.Magnitude, 4)
	local middle = base + along / 2
	for step = 0, 2 do
		Crowd.Fx(context, Wire.Dust, base + along * (0.3 + step * 0.3), Vector3.yAxis, 10)
	end
	Crowd.Fx(context, Wire.Break, tip, Vector3.yAxis, Materials.Break("Leaves", 8))
	Crowd.Shake(context, middle, 0.35)
	Sfx.Play(context, group[1].Main, "Hit", "ThudBig")
	local frame = CFrame.lookAt(middle, middle + along.Unit)
	local models, players = Crowd.Query(context, frame, Vector3.new(8, 10, length), true)
	for index, model in models do
		if index > 8 then
			break
		end
		Crowd.Hurt(context, model, nil, Materials.Kinds.Crush, 28, Vector3.zero, by)
		Crowd.Launch(context, model, along.Unit * 10 + Vector3.new(0, 6, 0), by, "Tree")
		Crowd.Caption(model, "Timber!")
		Crowd.Say(context, model, "Hurt")
	end
	for _, player in players do
		Crowd.Knock(context, player, along.Unit * 14 + Vector3.new(0, 4, 0), "Tree")
	end
	if breakable.Model.Parent then
		Crowd.Caption(breakable.Model, "Timber!")
	end
end

function Trees.Topple(state: State, breakable: Breakable, from: Vector3?, by: Player?): { Piece }
	local group = breakable.Tree
	if not group or breakable.Toppled then
		return {}
	end
	breakable.Toppled = true
	local context = state.Context
	local trunk = group[1].Main
	local base = pivotOf(trunk)
	local fall = away(state, base, from)
	local axis = Vector3.new(fall.Z, 0, -fall.X)
	local indices: { number } = {}
	local members: { Piece } = {}
	for index, piece in group do
		if index == 1 or not (piece.Broken or piece.Loose) then
			piece.Loose = index > 1
			table.insert(members, piece)
			Pieces.Hide(piece.Parts)
			table.move(piece.Indices, 1, #piece.Indices, #indices + 1, indices)
		end
	end
	Rubble.Topple(breakable.Model, indices, base, axis * fallAngle, fallSeconds)
	Sfx.Play(context, trunk, "World", "Creak")
	Crowd.Seen(context, base, "Tree", 60, nil)
	local turn = CFrame.new(base) * CFrame.fromAxisAngle(axis, fallAngle) * CFrame.new(-base)
	local token = breakable.Token
	task.delay(fallSeconds, function()
		if token == breakable.Token then
			land(state, breakable, members, base, turn, by)
		end
	end)
	return members
end

return Trees
