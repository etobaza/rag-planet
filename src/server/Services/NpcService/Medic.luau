--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Rescue)
local Brain = require(script.Parent.Brain)
local Move = require(script.Parent.Move)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

export type Order = {
	Goal: Vector3?,
	Reach: number,
	Speed: number,
	Face: Vector3?,
	Pose: string?,
	Line: string?,
}
export type Duty = { Order: Order, CoverAt: number, Hide: Vector3? }

local Medic = {}
local tune = Config.Crew
local danger: { [string]: boolean } = { Shot = true, Blast = true, Kill = true, Whiz = true }

local function threat(world: World, at: Vector3, now: number): Vector3?
	for _, stimulus in world.Stimuli do
		if
			danger[stimulus.Kind]
			and now - stimulus.At <= tune.Danger
			and Move.Distance(at, stimulus.Position) <= tune.Cover
		then
			return stimulus.Position
		end
	end
	return nil
end

local function enter(world: World, npc: Npc, mode: string, pose: string?, now: number)
	if npc.State ~= "Medic" or npc.Mode ~= mode then
		Brain.Enter(world, npc, "Medic", mode, now, nil, pose)
	else
		Brain.Pose(world, npc, pose)
	end
end

local function cover(world: World, npc: Npc, duty: Duty, at: Vector3, now: number)
	local hide = duty.Hide
	if hide and Move.Distance(at, hide) > tune.Reach and Move.To(npc, hide, tune.Run, now) then
		enter(world, npc, "Help", nil, now)
		return
	end
	Move.Stop(npc)
	enter(world, npc, "Idle", "Cower", now)
end

local function think(world: World, npc: Npc, now: number)
	local duty = npc.Medic :: Duty
	local order = duty.Order
	local at = npc.Rig.Root.Position
	local hot = threat(world, at, now)
	if hot then
		if now - duty.CoverAt > tune.Clear then
			duty.Hide = Move.Away(npc, at, hot, tune.Cover * 0.6)
			Speech.Say(world, npc, "TakeCover", now, true)
		end
		duty.CoverAt = now
	end
	if now - duty.CoverAt < tune.Danger then
		cover(world, npc, duty, at, now)
		return
	end
	local goal = order.Goal
	if goal and Move.Distance(at, goal) > order.Reach and Move.To(npc, goal, order.Speed, now) then
		enter(world, npc, "Help", nil, now)
		return
	end
	Move.Stop(npc)
	local face = order.Face
	if face then
		Move.Face(npc, face)
	end
	enter(world, npc, "Idle", order.Pose, now)
	local line = order.Line
	if line then
		order.Line = nil
		Speech.Say(world, npc, line, now, true)
	end
end

function Medic.Extend(
	service: any,
	byModel: { [Model]: Npc },
	world: World,
	spawn: (spot: Vector3, prepare: (npc: Npc) -> ()) -> Model?
): (npc: Npc, now: number) -> ()
	function service.Hire(_self: any, spot: Vector3, title: string, dress: ((model: Model) -> ())?): Model?
		local model = spawn(spot, function(npc: Npc)
			local duty: Duty = {
				Order = {
					Goal = nil,
					Reach = tune.Reach,
					Speed = tune.Walk,
					Face = nil,
					Pose = nil,
					Line = nil,
				},
				CoverAt = -math.huge,
				Hide = nil,
			}
			npc.Medic = duty
			npc.Task = "Medic"
			npc.Role, npc.Kit, npc.Grave, npc.Bystander, npc.Ambient = "", false, false, false, false
			npc.Undying, npc.Body.Immortal = false, false
			local body = npc.Rig.Model
			body:SetAttribute("City", true)
			body:SetAttribute("Medic", true)
			if dress then
				dress(body)
			end
		end)
		local npc = model and byModel[model]
		if model and npc then
			model:SetAttribute("Nickname", `{title} {npc.Name}`)
		end
		return model
	end

	function service.Direct(
		_self: any,
		model: Model,
		goal: Vector3?,
		speed: number?,
		face: Vector3?,
		pose: string?,
		line: string?
	)
		local npc = byModel[model]
		local duty: Duty? = npc and npc.Medic
		if not duty then
			return
		end
		local order = duty.Order
		order.Goal, order.Speed, order.Face, order.Pose = goal, speed or tune.Walk, face, pose
		if line then
			order.Line = line
		end
	end

	return function(npc: Npc, now: number)
		think(world, npc, now)
	end
end

return Medic
