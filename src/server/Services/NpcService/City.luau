--!strict

local Types = require(script.Parent.Types)

type Npc = Types.Npc

export type Leg = { Points: { Vector3 }, Seat: CFrame?, Rest: number }
export type Home = {
	Leg: (at: Vector3) -> Leg?,
	Away: (at: Vector3, threat: Vector3?) -> Vector3?,
	Owner: (at: Vector3) -> Player?,
}
type Walk = {
	Home: Home,
	Points: { Vector3 },
	Index: number,
	Seat: CFrame?,
	Rest: number,
	Until: number,
	Sitting: boolean,
	Best: number,
	Since: number,
	Owner: Player?,
	Pinned: boolean,
	Rose: number,
	Hold: number,
}

local City = {}
local arrive = 3.5
local patience = 4
local settle = 4.5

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
	local want = walk.Home.Owner(at)
	if auto or want ~= walk.Owner then
		pin(walk, npc, want)
	end
end

local function stand(walk: Walk, humanoid: Humanoid)
	humanoid.Sit = false
	walk.Sitting, walk.Until = false, 0
end

local function sit(walk: Walk, npc: Npc, seat: CFrame, now: number)
	npc.Rig.Model:PivotTo(seat * CFrame.new(0, 2.4, 0))
	npc.Rig.Humanoid.Sit = true
	npc.Mode, npc.Goal, npc.Stuck = "Idle", nil, 0
	walk.Sitting, walk.Until = true, now + walk.Rest
	walk.Seat, walk.Rest = nil, 0
end

local function begin(walk: Walk, leg: Leg, now: number)
	walk.Points, walk.Index, walk.Seat, walk.Rest = leg.Points, 1, leg.Seat, leg.Rest
	walk.Best, walk.Since = math.huge, now
end

local function flee(walk: Walk, npc: Npc, at: Vector3)
	local humanoid = npc.Rig.Humanoid
	if walk.Sitting then
		stand(walk, humanoid)
	end
	walk.Points, walk.Index, walk.Seat, walk.Rest, walk.Until = {}, 1, nil, 0, 0
	local threat = npc.Threat
	local character = threat and threat.Character
	local root = character and character.PrimaryPart
	local goal = walk.Home.Away(at, if root then root.Position else nil)
	if goal then
		npc.Goal = goal
		humanoid:MoveTo(goal)
	end
end

local function rest(walk: Walk, npc: Npc, at: Vector3, now: number): boolean
	if walk.Sitting then
		if now < walk.Until then
			npc.Mode, npc.Goal, npc.Stuck = "Idle", nil, 0
			return true
		end
		stand(walk, npc.Rig.Humanoid)
	elseif now < walk.Until then
		npc.Mode, npc.Goal, npc.Stuck = "Idle", nil, 0
		npc.Rig.Humanoid:MoveTo(at)
		return true
	end
	return false
end

local function steer(walk: Walk, npc: Npc, now: number)
	local rig = npc.Rig
	local at = rig.Root.Position
	own(walk, npc, at, now)
	if npc.Mode == "Flee" then
		flee(walk, npc, at)
		return
	elseif (npc.Mode ~= "Wander" and npc.Mode ~= "Idle") or rest(walk, npc, at, now) then
		return
	end
	local point: Vector3? = walk.Points[walk.Index]
	if point then
		local gap = Vector2.new(point.X - at.X, point.Z - at.Z).Magnitude
		if gap < arrive then
			walk.Index += 1
			point = walk.Points[walk.Index]
			walk.Best, walk.Since = math.huge, now
		elseif gap < walk.Best - 0.5 then
			walk.Best, walk.Since = gap, now
		elseif now - walk.Since > patience then
			walk.Points, walk.Seat, walk.Rest = {}, nil, 0
			point = nil
		end
	end
	if not point then
		local seat = walk.Seat
		if seat and walk.Index > #walk.Points then
			sit(walk, npc, seat, now)
			return
		elseif walk.Rest > 0 and walk.Index > #walk.Points then
			walk.Until, walk.Rest = now + walk.Rest, 0
			rest(walk, npc, at, now)
			return
		end
		local leg = walk.Home.Leg(at)
		if not leg or #leg.Points == 0 then
			walk.Until = now + 2
			rest(walk, npc, at, now)
			return
		end
		begin(walk, leg, now)
		point = leg.Points[1]
	end
	if point then
		npc.Mode, npc.Goal, npc.Stuck = "Wander", point, 0
		rig.Humanoid:MoveTo(point)
	end
end

function City.Extend(service: any, byModel: { [Model]: Npc }): (npc: Npc, now: number) -> ()
	local walks: { [Npc]: Walk } = setmetatable({}, { __mode = "k" }) :: any
	function service.Home(_self: any, model: Model, home: Home?)
		local npc = byModel[model]
		if not npc then
			return
		elseif not home then
			walks[npc] = nil
			return
		end
		walks[npc] = {
			Home = home,
			Points = {},
			Index = 1,
			Seat = nil,
			Rest = 0,
			Until = 0,
			Sitting = false,
			Best = math.huge,
			Since = 0,
			Owner = nil,
			Pinned = false,
			Rose = 0,
			Hold = 0,
		}
	end
	return function(npc: Npc, now: number)
		local walk = walks[npc]
		if walk then
			steer(walk, npc, now)
		end
	end
end

return City
