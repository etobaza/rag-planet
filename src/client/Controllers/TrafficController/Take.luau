--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Traffic)
local Planet = require(ReplicatedStorage.Config.Planet)
local Packets = require(ReplicatedStorage.Packets)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Fleet = require(ReplicatedStorage.Traffic.Fleet)
local Slots = require(ReplicatedStorage.Traffic.Slots)
local Blasts = require(script.Parent.Parent.FlightController.Blasts)
local Downed = require(script.Parent.Parent.FlightController.Downed)
local Solids = require(script.Parent.Parent.FlightController.Solids)
local Host = require(script.Parent.Host)
local Show = require(script.Parent.Show)

type Lot = { Names: { string }, Spots: { number }, Origin: CFrame }
export type State = {
	Holder: Part,
	Prompt: ProximityPrompt,
	Agent: Fleet.Agent?,
	Cell: Vector3?,
	Lots: { [number]: Lot },
	Stored: number,
	Busy: boolean,
	Host: Host.State?,
	Show: Show.State?,
}

local Take = {}
local s = Planet.SurfaceScale
local cell, limit = Planet.Cell, Planet.CityRadius
local kinds = Config.Kinds
local parked = CFrame.new(0, -3000, 0)

local function fire(state: State)
	if state.Busy then
		return
	end
	state.Busy = true
	local agent, slot = state.Agent, state.Cell
	local host, show = state.Host, state.Show
	task.spawn(function()
		if agent and host and show and agent.Mood ~= Fleet.Gone then
			local view = show.Views[agent]
			local frame = if view then view.Frame else Show.Pose(agent)
			local _, yaw = frame:ToOrientation()
			if
				Packets.TrafficTake:Fire(agent.Id, frame.Position, yaw) == true
				and agent.Mood ~= Fleet.Gone
			then
				local seen = show.Views[agent]
				if seen then
					Show.Release(show, seen)
				end
				Host.Drop(host, agent, Config.Scan.Respawn, workspace:GetServerTimeNow())
			end
		elseif slot then
			Packets.TrafficPark:Fire(slot.X, slot.Y, slot.Z)
		end
		task.wait(Config.Take.Cooldown)
		state.Busy = false
	end)
end

function Take.New(parent: Instance): State
	local holder = Instance.new("Part")
	holder.Name = "Take"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = parked
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Take"
	prompt.ObjectText = "Car"
	prompt.HoldDuration = Config.Take.Hold
	prompt.MaxActivationDistance = Config.Take.Reach
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = holder
	holder.Parent = parent
	local state: State = {
		Holder = holder,
		Prompt = prompt,
		Agent = nil,
		Cell = nil,
		Lots = {},
		Stored = 0,
		Busy = false,
		Host = nil,
		Show = nil,
	}
	prompt.Triggered:Connect(function()
		fire(state)
	end)
	return state
end

local function lot(state: State, x: number, z: number): Lot?
	if math.abs(x) > limit or math.abs(z) > limit then
		return nil
	end
	local id = (x + limit + 1) * 1024 + z + limit + 1
	local known = state.Lots[id]
	if known then
		return known
	end
	if state.Stored >= 12 then
		table.clear(state.Lots)
		state.Stored = 0
	end
	local made: Lot = { Names = {}, Spots = {}, Origin = Solids.Origin(x, z) }
	Solids.Spots(Layout.Describe(x, z, Planet.Cities[1].Seed, limit, cell), made.Names, made.Spots)
	state.Lots[id] = made
	state.Stored += 1
	return made
end

local function nearest(state: State, at: Vector3): (CFrame?, Vector3?, number)
	local east, south = at.X / s, at.Z / s
	local x, z = math.round(east / cell), math.round(south / cell)
	local best: CFrame? = nil
	local slot: Vector3? = nil
	local gap = Config.Parked.Reach
	local sx = if east > x * cell then 1 else -1
	local sz = if south > z * cell then 1 else -1
	for _, step in { { 0, 0 }, { sx, 0 }, { 0, sz } } do
		local cx, cz = x + step[1], z + step[2]
		local found = lot(state, cx, cz)
		if not found then
			continue
		end
		for index, name in found.Names do
			if not Slots.Car(name) or Downed.Has(cx, cz, index) then
				continue
			end
			local spot = index * 5 - 4
			if Blasts.Hit(cx * cell + found.Spots[spot], cz * cell + found.Spots[spot + 2]) then
				continue
			end
			local frame = Slots.Frame(Solids.Anchor(found.Origin, name, found.Spots, spot))
			local far = (frame.Position - at).Magnitude
			if far < gap then
				best, slot, gap = frame, Vector3.new(cx, cz, index), far
			end
		end
	end
	return best, slot, gap
end

function Take.Hide(state: State)
	if state.Prompt.Enabled then
		state.Prompt.Enabled = false
		state.Holder.CFrame = parked
	end
	state.Agent, state.Cell = nil, nil
end

function Take.Aim(
	state: State,
	host: Host.State,
	show: Show.State,
	hero: BasePart?,
	afoot: boolean,
	controllers: { [string]: any }
)
	state.Host, state.Show = host, show
	local vehicle = controllers.VehicleController
	local busy = vehicle and (vehicle:IsDriving() or vehicle:IsRiding())
	local prompt = state.Prompt
	if not hero or not afoot or busy or state.Busy then
		Take.Hide(state)
		return
	end
	local at = hero.Position
	local target: Show.View? = nil
	local reach = Config.Take.Reach / s
	Fleet.Near(host.Fleet, at.X / s, at.Z / s, reach, function(agent, gap)
		local view = show.Views[agent]
		if view and agent.Mood < Fleet.Wreck and agent.V < 3 and gap < reach and not Show.Struck(view) then
			target, reach = view, gap
		end
	end)
	local frame, slot, gap = nearest(state, at)
	local chosen = target
	if chosen and (not frame or reach * s <= gap) then
		state.Agent, state.Cell = chosen.Agent, nil
		prompt.ActionText, prompt.ObjectText = "Take", kinds[chosen.Agent.Kind].Name
		state.Holder.CFrame = chosen.Frame * CFrame.new(0, 4, 0)
	elseif frame and slot then
		state.Agent, state.Cell = nil, slot
		prompt.ActionText, prompt.ObjectText = "Drive", "Parked car"
		state.Holder.CFrame = frame * CFrame.new(0, 4, 0)
	else
		state.Agent, state.Cell = nil, nil
		state.Holder.CFrame = parked
	end
	prompt.Enabled = state.Agent ~= nil or state.Cell ~= nil
end

return Take
