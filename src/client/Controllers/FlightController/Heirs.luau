--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.CityFolk)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Pedestrian = require(script.Parent.Pedestrian)

type Walker = Pedestrian.Walker
type Traffic = Pedestrian.Traffic

local Heirs = {}
local level = Vector3.new(1, 0, 1)
local asking = -1
local strikes = RateLimit.new(Config.StrikeRate, 1)

local function yaw(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

local function await(traffic: Traffic, walker: Walker)
	if not table.find(traffic.Waiting, walker) then
		table.insert(traffic.Waiting, walker)
	end
end

local function request(traffic: Traffic, walker: Walker, now: number, send: (number, number) -> number)
	if walker.Heir == 0 then
		walker.Heir, walker.HeirAt = asking, now
	end
	walker.Asked = now
	walker.Asks += 1
	await(traffic, walker)
	local spot = walker.Spot
	local heading, look = yaw(walker.Heading), yaw(traffic.Look)
	task.spawn(function()
		local ok, id = pcall(send, heading, look)
		walker.Asks -= 1
		if walker.Spot ~= spot or walker.Heir ~= asking then
			return
		elseif ok and type(id) == "number" and id > 0 then
			walker.Heir = id
		elseif walker.Asks <= 0 then
			walker.Heir = 0
			traffic.AskAt = math.max(traffic.AskAt, workspace:GetServerTimeNow() + Config.PromoteRest)
		end
	end)
end

local function score(traffic: Traffic, walker: Walker, home: Vector3, lead: Vector3, reach: number): number?
	local offset = (walker.Position - home) * level
	local far = offset.Magnitude
	if far > reach then
		return nil
	end
	local along = math.clamp(offset:Dot(lead) / math.max(lead:Dot(lead), 1e-3), 0, 1)
	local gap = (offset - lead * along).Magnitude
	local driving = traffic.Drift.Magnitude > Config.DriveSpeed
	if gap > (if driving then Config.DriveLane else Config.PromoteNear) then
		return nil
	end
	local sight = walker.Position + Vector3.yAxis * 3 - traffic.Eye
	local facing = sight:Dot(traffic.Look) / math.max(sight.Magnitude, 1)
	local value = gap + far * 0.25
	if facing < Config.FacedCosine then
		return value + Config.Promote
	end
	return if facing > Config.AimCosine then value - Config.AimBonus else value
end

local function crowded(traffic: Traffic, home: Vector3): boolean
	local count = 0
	for _, spot in traffic.Posts do
		if (spot - home).Magnitude < Config.CrowdReach then
			count += 1
		end
	end
	return count >= Config.Crowd[traffic.Tier]
end

local function promote(traffic: Traffic, now: number)
	local home = traffic.Home
	if not home or now < traffic.AskAt then
		return
	end
	traffic.AskAt = now + Config.PromoteTick
	local pending = 0
	for _, walker in traffic.Waiting do
		pending += if walker.Heir == asking then 1 else 0
	end
	if pending >= Config.PromoteAsks then
		return
	end
	local lead = traffic.Drift * Config.PromoteLead
	if lead.Magnitude > Config.Promote * 0.8 then
		lead = lead.Unit * Config.Promote * 0.8
	end
	local reach = if crowded(traffic, home) then Config.CrowdTouch else Config.Promote
	local best: Walker?, least = nil, math.huge
	for _, walker in traffic.Walkers do
		if
			walker.Paths
			and not walker.Fall
			and walker.Heir == 0
			and walker.Shown <= 0
			and now - walker.Asked > Config.PromoteRetry
		then
			local value = score(traffic, walker, home, lead, reach)
			if value and value < least then
				best, least = walker, value
			end
		end
	end
	local chosen = best
	if not chosen then
		return
	end
	local spot = chosen.Position + chosen.Heading * chosen.Gait * Config.PromoteAhead
	chosen.Spot = spot
	request(traffic, chosen, now, function(heading: number, look: number)
		return Packets.FolkPromote:Fire(spot, heading, look)
	end)
end

local function arrived(traffic: Traffic, walker: Walker): boolean
	local npcs = traffic.Npcs
	local model = if npcs and walker.Heir > 0 then npcs:FindFirstChild(`Npc{walker.Heir}`) else nil
	local root = if model and model:IsA("Model") then model.PrimaryPart else nil
	if not root then
		return false
	end
	local reach = if walker.Struck > 0 then Config.HeirFlung else Config.HeirReach
	return ((root.Position - walker.Spot) * level).Magnitude < reach
end

function Heirs.Strike(
	traffic: Traffic,
	walker: Walker,
	now: number,
	cause: number,
	limb: number,
	count: number,
	point: Vector3,
	direction: Vector3
)
	if now - walker.Struck < Config.StrikeGap then
		return
	end
	walker.Struck, walker.Push = now, direction
	if not strikes:Allow(traffic) then
		await(traffic, walker)
		return
	end
	if walker.Heir == 0 then
		walker.Spot = walker.Position
	end
	local spot = walker.Spot
	request(traffic, walker, now, function(heading: number, look: number)
		return Packets.FolkStrike:Fire(spot, heading, look, cause, limb, count, point, direction)
	end)
end

function Heirs.Step(
	traffic: Traffic,
	now: number,
	leave: (traffic: Traffic, walker: Walker) -> (),
	refused: (traffic: Traffic, walker: Walker) -> ()
)
	local waiting = traffic.Waiting
	for index = #waiting, 1, -1 do
		local walker = waiting[index]
		local done = walker.Heir == 0 or not walker.Paths
		if walker.Paths and arrived(traffic, walker) then
			leave(traffic, walker)
			done = true
		elseif not done and now - walker.HeirAt > Config.HeirSeconds then
			walker.Heir, walker.HeirAt = 0, 0
			done = true
		end
		if done then
			table.remove(waiting, index)
			if walker.Paths and walker.Struck > 0 then
				refused(traffic, walker)
			end
		end
	end
	promote(traffic, now)
end

return Heirs
