--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)

local Benches = require(script.Parent.Benches)
local Brain = require(script.Parent.Brain)
local Move = require(script.Parent.Move)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

export type Leg = { Points: { Vector3 }, Seat: CFrame?, Rest: number }
export type Home = {
	Leg: (at: Vector3, blocked: boolean) -> Leg?,
	Away: (at: Vector3, threat: Vector3?) -> Vector3?,
	Owner: (at: Vector3, current: Player?) -> Player?,
}
type Walk = {
	Home: Home,
	Points: { Vector3 },
	Index: number,
	Seat: CFrame?,
	Rest: number,
	Active: boolean,
	Best: number,
	Since: number,
	Blocked: boolean,
	Owner: Player?,
	Pinned: boolean,
	Rose: number,
	Hold: number,
	Kick: number,
}

local City = {}
local arrive = 3.5
local patience = 4
local settle = 4.5
local handover = 0.35

local function pin(walk: Walk, npc: Npc, owner: Player?)
	for _, part in npc.Rig.Model:GetChildren() do
		if part:IsA("BasePart") and not part.Anchored then
			pcall(part.SetNetworkOwner, part, owner)
		end
	end
	walk.Owner, walk.Pinned = owner, true
end

local function own(walk: Walk, npc: Npc, at: Vector3, now: number)
	local root = npc.Rig.Root
	local rose = npc.Rig.Model:GetAttribute("GetUp")
	if type(rose) == "number" and rose ~= walk.Rose then
		walk.Rose, walk.Hold, walk.Pinned = rose, now + settle, false
	end
	if npc.Owner ~= nil or npc.HeldBy ~= nil or root.Anchored or now < walk.Hold then
		walk.Pinned = false
		return
	end
	local auto = root:GetNetworkOwnershipAuto()
	if not auto and (not walk.Pinned or root:GetNetworkOwner() ~= walk.Owner) then
		return
	end
	local want = walk.Home.Owner(at, walk.Owner)
	if auto or want ~= walk.Owner then
		pin(walk, npc, want)
		walk.Kick = now + handover
	end
end

local function sit(world: Types.World, walk: Walk, npc: Npc, frame: CFrame, now: number)
	local duration = walk.Rest
	walk.Seat, walk.Rest = nil, 0
	local rig = npc.Rig
	if
		world.Seats[frame.Position]
		or rig.Root.Anchored
		or rig.Ragdolled
		or math.abs(rig.Root.Position.Y - frame.Position.Y) > rig.Humanoid.HipHeight + rig.Root.Size.Y
	then
		return
	end
	local seat: Types.BenchSeat = { Index = frame.Position, Frame = frame, Leaving = false }
	npc.Seat, world.Seats[seat.Index] = seat, npc
	Benches.Sit(npc, seat)
	Brain.Look(world, npc, 0)
	Brain.Enter(world, npc, "Bench", "Idle", now, duration, "Sit")
end

local function begin(walk: Walk, leg: Leg, now: number)
	walk.Points, walk.Index, walk.Seat, walk.Rest = leg.Points, 1, leg.Seat, leg.Rest
	walk.Best, walk.Since = math.huge, now
end

local function steer(world: Types.World, walk: Walk, npc: Npc, now: number, route: boolean)
	local rig = npc.Rig
	local at = rig.Root.Position
	own(walk, npc, at, now)
	if not route then
		walk.Active = false
		return
	elseif npc.Seat then
		if not npc.Seat.Leaving then
			Brain.Enter(world, npc, "Idle", "Idle", now, 0, nil)
		end
		return
	end
	if not walk.Active then
		walk.Active, walk.Best, walk.Since = true, math.huge, now
	end
	local point: Vector3? = walk.Points[walk.Index]
	if point then
		local gap = Vector2.new(point.X - at.X, point.Z - at.Z).Magnitude
		local threshold = if walk.Seat and walk.Index == #walk.Points then 1.2 else arrive
		if gap < threshold then
			walk.Index += 1
			point = walk.Points[walk.Index]
			walk.Best, walk.Since = math.huge, now
		elseif gap < walk.Best - 0.5 then
			walk.Best, walk.Since = gap, now
		elseif now - walk.Since > patience then
			walk.Points, walk.Seat, walk.Rest, walk.Blocked = {}, nil, 0, true
			point = nil
		end
	end
	if not point then
		local seat = walk.Seat
		if seat and walk.Index > #walk.Points then
			sit(world, walk, npc, seat, now)
			return
		elseif walk.Rest > 0 and walk.Index > #walk.Points and not Move.Crowded(npc) then
			Brain.Idle(world, npc, now, walk.Rest)
			walk.Rest = 0
			return
		end
		local leg = walk.Home.Leg(at, walk.Blocked)
		walk.Blocked = false
		if not leg or #leg.Points == 0 then
			Brain.Idle(world, npc, now, 2)
			return
		end
		begin(walk, leg, now)
		point = leg.Points[1]
	end
	if point then
		if npc.State ~= "Wander" then
			Brain.Enter(world, npc, "Wander", "Wander", now, nil, nil)
		end
		npc.Home, npc.Path = nil, nil
		local humanoid = rig.Humanoid
		local speed = Move.Speed(npc, NpcConfig.WalkSpeed)
		local aim, pace = Move.Yield(npc, point, speed)
		if math.abs(humanoid.WalkSpeed - speed * pace) > 0.05 then
			humanoid.WalkSpeed = speed * pace
		end
		local kicked = walk.Kick > 0 and now >= walk.Kick
		if kicked or humanoid.WalkToPoint ~= aim or now - npc.Moved > 4 then
			npc.Moved = now
			humanoid:MoveTo(if kicked then aim + Vector3.yAxis * 0.1 else aim)
		end
		if kicked then
			walk.Kick = 0
		end
		npc.Goal, npc.Stuck = point, 0
	end
end

function City.Extend(
	service: any,
	byModel: { [Model]: Npc },
	world: Types.World
): (npc: Npc, now: number, route: boolean) -> ()
	local walks: { [Npc]: Walk } = setmetatable({}, { __mode = "k" }) :: any
	function service.Home(_self: any, model: Model, home: Home?)
		local npc = byModel[model]
		if not npc then
			return
		end
		if walks[npc] and npc.Seat then
			Brain.Enter(world, npc, "Idle", "Idle", os.clock(), 0, nil)
		end
		npc.CityAway = nil
		if not home then
			walks[npc] = nil
			return
		end
		local walk: Walk = {
			Home = home,
			Points = {},
			Index = 1,
			Seat = nil,
			Rest = 0,
			Active = false,
			Best = math.huge,
			Since = 0,
			Blocked = false,
			Owner = nil,
			Pinned = false,
			Rose = 0,
			Hold = 0,
			Kick = 0,
		}
		walks[npc] = walk
		if npc.State == "Idle" then
			npc.Until, npc.Think = 0, 0
		end
		npc.CityAway = function(at: Vector3, threat: Vector3?): Vector3?
			walk.Points, walk.Index, walk.Seat, walk.Rest = {}, 1, nil, 0
			return home.Away(at, threat)
		end
	end
	return function(npc: Npc, now: number, route: boolean)
		local walk = walks[npc]
		if walk then
			steer(world, walk, npc, now, route)
		end
	end
end

return City
