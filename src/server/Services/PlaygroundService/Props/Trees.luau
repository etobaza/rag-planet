--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Materials = require(script.Parent.Materials)
local PropTypes = require(script.Parent.Types)

type State = PropTypes.State
type Breakable = PropTypes.Breakable

local Trees = {}

local hingeAngle = 48
local hingeSeconds = 1.8

function Trees.Group(model: Model, names: { string }): Motion.Group?
	if #names == 0 or not model:FindFirstChild("Trunk") then
		return nil
	end
	return Motion.Group(model, names)
end

local function away(state: State, group: Motion.Group, from: Vector3?): Vector3
	local base = group.Pivot.Position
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

local function land(state: State, breakable: Breakable, group: Motion.Group, by: Player?)
	local context = state.Context
	group.Primary.Anchored = true
	if group.Hinge then
		group.Hinge.Enabled = false
	end
	local primary = group.Primary
	local base = group.Pivot.Position
	local tip = primary.CFrame:PointToWorldSpace(Vector3.new(0, primary.Size.Y / 2, 0))
	for _, part in group.Parts do
		if part.Transparency < 1 and part.Size.Magnitude > 6 then
			tip = if (part.Position - base).Magnitude > (tip - base).Magnitude then part.Position else tip
		end
	end
	local along = tip - base
	local length = math.max(along.Magnitude, 4)
	local middle = base + along / 2
	for step = 0, 2 do
		Crowd.Fx(context, Wire.Dust, base + along * (0.3 + step * 0.3), Vector3.yAxis, 10)
	end
	Crowd.Fx(context, Wire.Break, tip, Vector3.yAxis, Materials.Break("Leaves", 8))
	Crowd.Shake(context, middle, 0.35)
	Sfx.Play(context, primary, "Hit", "ThudBig")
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

function Trees.Topple(state: State, breakable: Breakable, from: Vector3?, by: Player?)
	local group = breakable.Tree
	if not group or breakable.Toppled then
		return
	end
	breakable.Toppled = true
	local context = state.Context
	local desired = away(state, group, from)
	local sweep = group.Axis:Cross(Vector3.yAxis)
	local sign = if sweep:Dot(desired) >= 0 then 1 else -1
	local token = breakable.Token
	Sfx.Play(context, group.Primary, "World", "Creak")
	Crowd.Seen(context, group.Pivot.Position, "Tree", 60, nil)
	Motion.Swing(group, sign * hingeAngle, math.rad(hingeAngle) / hingeSeconds)
	task.delay(hingeSeconds, function()
		if token ~= breakable.Token then
			return
		end
		Motion.Loose(group)
		local started = os.clock()
		Jobs.Every(context, "Props Tree", 0.1, function()
			if token ~= breakable.Token then
				return false
			end
			local angle = math.abs(Motion.Angle(group))
			if angle >= 84 or os.clock() - started > 4 then
				land(state, breakable, group, by)
				return false
			end
			return true
		end)
	end)
end

return Trees
