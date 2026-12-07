--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Nav = require(ReplicatedStorage.Sandbox.Nav)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Grid = require(script.Parent.Grid)
local Move = require(script.Parent.Move)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type View = { Spot: Vector3, Look: Vector3 }

local Haunts = {}
local random = Random.new()
local nearby: { Npc } = {}
local posts: { Vector3 } = {}
local views: { View } = {}

for _, point in Nav.Posts(Sandbox.NpcCount) do
	table.insert(posts, Site.World(point.X, point.Z))
end
for _, view in Nav.Views() do
	table.insert(views, { Spot = Site.World(view.X, view.Z), Look = Site.World(view.Look.X, view.Look.Z) })
end

local function claimed(npcs: { Npc }, post: Vector3): boolean
	for _, npc in npcs do
		if npc.Post == post then
			return true
		end
	end
	return false
end

function Haunts.Post(npcs: { Npc }): Vector3
	for _, post in posts do
		if not claimed(npcs, post) then
			return post
		end
	end
	return posts[random:NextInteger(1, #posts)]
end

function Haunts.Arrive(npcs: { Npc }, post: Vector3?): Vector3
	local spot = post or Haunts.Post(npcs)
	return if Haunts.Vacant(npcs, spot, NpcConfig.ElbowRoom) then spot else Haunts.Spot(npcs, spot, 20)
end

function Haunts.Vacant(npcs: { Npc }, spot: Vector3, room: number, npc: Npc?): boolean
	for _, other in npcs do
		if other == npc or not other.Body.Alive then
			continue
		end
		local goal = other.Home
		if
			Move.Distance(other.Rig.Root.Position, spot) < room
			or (goal and Move.Distance(goal, spot) < room)
		then
			return false
		end
	end
	return true
end

function Haunts.Spot(npcs: { Npc }, from: Vector3, radius: number, npc: Npc?): Vector3
	local spot = Move.Near(from, radius)
	for _ = 1, 5 do
		if Haunts.Vacant(npcs, spot, NpcConfig.ElbowRoom, npc) then
			break
		end
		spot = Move.Near(from, radius)
	end
	return spot
end

function Haunts.From(npc: Npc): Vector3
	local at = npc.Rig.Root.Position
	local post = npc.Post
	if post and npc.Tour ~= 2 and Move.Distance(at, post) > NpcConfig.PostRange then
		return post
	end
	return at
end

function Haunts.View(npcs: { Npc }, npc: Npc): View?
	local at = Haunts.From(npc)
	local found, count = nil, 0
	for _, view in views do
		if
			Move.Distance(view.Spot, at) < NpcConfig.ViewRange
			and Haunts.Vacant(npcs, view.Spot, NpcConfig.ElbowRoom, npc)
		then
			count += 1
			if random:NextInteger(1, count) == 1 then
				found = view
			end
		end
	end
	return found
end

function Haunts.Beside(npcs: { Npc }, npc: Npc, point: Vector3): Vector3?
	for _ = 1, 8 do
		local angle = random:NextNumber(0, math.pi * 2)
		local gap = random:NextNumber(NpcConfig.BesideGap[1], NpcConfig.BesideGap[2])
		local spot = Move.Clamp(point + Vector3.new(math.cos(angle), 0, math.sin(angle)) * gap)
		if Move.Free(spot) and Haunts.Vacant(npcs, spot, NpcConfig.TalkRoom, npc) then
			return spot
		end
	end
	return nil
end

function Haunts.Company(npc: Npc, calm: (other: Npc) -> boolean): Npc?
	local at = npc.Rig.Root.Position
	local found, count = nil, 0
	for _, other in Grid.Near(at, NpcConfig.ViewRange, {}) do
		if other == npc or not other.Body.Alive or other.CityAway or not calm(other) then
			continue
		end
		local crowd = #Grid.Near(other.Rig.Root.Position, NpcConfig.CrowdRange, nearby)
		if crowd <= NpcConfig.CrowdSize then
			count += 1
			if random:NextInteger(1, count) == 1 then
				found = other
			end
		end
	end
	return found
end

return Haunts
