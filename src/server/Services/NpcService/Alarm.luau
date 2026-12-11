--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Brain = require(script.Parent.Brain)
local Move = require(script.Parent.Move)
local Senses = require(script.Parent.Senses)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World
type Stimulus = Types.Stimulus
type Urgent = { Npc: Npc, At: number, Snap: Senses.Snap?, Event: Stimulus }

local tune = NpcConfig.Minds
local Alarm = {}
local queue: { Urgent } = {}
local queued: { [Npc]: boolean } = {}
local nearby: { Npc } = {}
local physical = { Down = true, Dead = true, Held = true, Frozen = true, Crawl = true }
local settled: { [string]: boolean } = {
	Idle = true,
	Wander = true,
	Look = true,
	Wave = true,
	Visit = true,
	View = true,
	Observe = true,
	Gather = true,
	Bench = true,
	Sit = true,
	Chat = true,
}

local function due(item: Urgent): number
	return item.At
end

local function able(npc: Npc): boolean
	return npc.Bystander
		and npc.Law == nil
		and not npc.Zombie
		and npc.Body.Conscious
		and not physical[npc.Mode]
		and npc.HeldBy == nil
		and npc.Rig.Model.Parent ~= nil
end

local function pointed(event: Stimulus, offset: Vector3, distance: number): boolean
	local source = event.Source
	if event.Kind ~= "Weapon" or not source or not source:IsA("BasePart") then
		return false
	end
	return Senses.Sees(distance, -offset:Dot(source.CFrame.LookVector), tune)
end

function Alarm.Raise(world: World, event: Stimulus, now: number)
	local reach = math.max(event.Radius, event.Loud * tune.HearRange)
	for _, npc in world.Near(event.Position, reach, nearby) do
		if not queued[npc] and npc ~= event.Victim and able(npc) then
			local offset = npc.Rig.Root.Position - event.Position
			local distance = offset.Magnitude
			if distance <= event.Radius or Senses.Heard(distance, event.Loud, tune) then
				local courage = npc.Traits.Courage
				local busy = not settled[npc.State]
				local snap = Senses.Snap(
					event.Kind,
					distance,
					event.Loud,
					courage,
					pointed(event, offset, distance),
					tune
				)
				local item: Urgent = {
					Npc = npc,
					At = now + Senses.Delay(distance, courage, busy, npc.Id, tune),
					Snap = snap,
					Event = event,
				}
				if Senses.Push(queue, item, tune.Urgent, due) then
					queued[npc] = true
				end
			end
		end
	end
	table.clear(queued)
	for _, item in queue do
		queued[item.Npc] = true
	end
end

local function dive(world: World, npc: Npc, event: Stimulus, now: number)
	local model = npc.Rig.Model
	if model:GetAttribute("Dodge") ~= nil then
		return
	end
	local at = npc.Rig.Root.Position
	local source = event.Source
	local heading = if source
			and source:IsA("Model")
			and source.PrimaryPart
		then source.PrimaryPart.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		else Vector3.zero
	local side = if heading.Magnitude > 1
		then heading.Unit:Cross(Vector3.yAxis)
		else ((at - event.Position) * Vector3.new(1, 0, 1)).Unit
	if side ~= side then
		return
	end
	local left = side:Dot(at - event.Position) < 0
	local away = if left then -side else side
	npc.Home = Move.Away(npc, at, at - away * 4, 9)
	Brain.Enter(world, npc, "BackOff", "Flee", now, 1.4, nil)
	world.Act(npc, if left then "DodgeLeft" else "DodgeRight")
	Speech.Say(world, npc, "Startle", now, true)
end

local function react(world: World, npc: Npc, item: Urgent, now: number)
	local event = item.Event
	local snap = item.Snap
	local calm = settled[npc.State] == true
	if snap == "Dive" then
		dive(world, npc, event, now)
		return
	elseif snap == "HandsUp" then
		if now >= npc.HandsUpAt and calm then
			npc.HandsUpAt = now + NpcConfig.HandsUpSeconds + NpcConfig.HandsUpCooldown
			Move.Stop(npc)
			Brain.Enter(world, npc, "HandsUp", "Alert", now, NpcConfig.HandsUpSeconds * 0.6, "HandsUp")
			Speech.Say(world, npc, "Weapon", now, true, nil, Lines.Icon.Gun)
		end
		return
	elseif snap == "Freeze" and calm then
		Move.Stop(npc)
		Brain.Enter(world, npc, "Startled", "Alert", now, tune.FreezeSeconds, "Cower")
	elseif snap == "Duck" then
		world.Act(npc, "Duck")
	elseif snap == "Startle" then
		world.Act(npc, "Startle")
	end
	if calm and npc.Goal == nil then
		Move.Face(npc, event.Position)
	end
end

function Alarm.Step(world: World, now: number, think: (npc: Npc, now: number) -> ())
	local done = 0
	while done < tune.UrgentPerFrame do
		local item = queue[1]
		if not item or item.At > now then
			return
		end
		table.remove(queue, 1)
		local npc = item.Npc
		queued[npc] = nil
		if able(npc) then
			done += 1
			npc.Heard = math.max(npc.Heard, item.Event.At)
			react(world, npc, item, now)
			think(npc, now)
		end
	end
end

function Alarm.Forget(npc: Npc)
	if not queued[npc] then
		return
	end
	queued[npc] = nil
	for index = #queue, 1, -1 do
		if queue[index].Npc == npc then
			table.remove(queue, index)
		end
	end
end

return Alarm
