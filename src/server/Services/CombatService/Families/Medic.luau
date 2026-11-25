--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Hits = require(script.Parent.Parent.Hits)
local Types = require(script.Parent.Parent.Types)

type Session = { Model: Model, Thread: thread? }

local Medic = {}
local sessions: { [Player]: Session } = {}
local slack = 3
local selfUse: { [string]: number } = { BloodBag = 25, Medkit = 40, Bandage = 10 }

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function ready(fighter: Types.Fighter, tool: Tools.Tool): boolean
	local now = os.clock()
	if now - (fighter.Used[tool.Id] or 0) < tool.Cooldown * 0.8 then
		return false
	end
	fighter.Used[tool.Id] = now
	return true
end

local function pose(player: Player, value: string?)
	local character = player.Character
	if character then
		character:SetAttribute("Pose", value)
	end
end

local function stop(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	pose(player, nil)
	local thread = session.Thread
	if thread and coroutine.status(thread) == "suspended" and coroutine.running() ~= thread then
		task.cancel(thread)
	end
end

local function near(player: Player, model: Model, reach: number): boolean
	local root = rootOf(player)
	local torso = model.PrimaryPart or model:FindFirstChild("UpperTorso")
	return root ~= nil
		and torso ~= nil
		and torso:IsA("BasePart")
		and (root.Position - torso.Position).Magnitude <= reach + slack
end

local function rescue(context: Types.Context, player: Player, model: Model, before: number)
	local progress = context.Services.ProgressService
	if progress and progress.Rescue then
		progress:Rescue(player, model, before)
	end
end

local function trouble(context: Types.Context, model: Model): number
	local progress = context.Services.ProgressService
	return if progress and progress.Trouble then progress:Trouble(model) else 0
end

local function pump(context: Types.Context, player: Player, model: Model, tool: Tools.Tool)
	local npcs = context.Services.NpcService
	local before = trouble(context, model)
	local loops = NpcConfig.CprCheck + NpcConfig.CprLoop * NpcConfig.CprLoops
	while sessions[player] and model.Parent and near(player, model, tool.Range) do
		local block = npcs:Cpr(model, false)
		if block then
			npcs:Say(model, "Misuse")
			break
		end
		task.wait(NpcConfig.CprCheck)
		if not sessions[player] or not near(player, model, tool.Range) then
			break
		end
		if npcs:CprCheck(model, player) then
			context.Services.FxService:Emit(Wire.Revive, model:GetPivot().Position, Vector3.yAxis, 1)
			context.Services.ProgressService:Stunt(player, "Cpr", 1)
			rescue(context, player, model, before)
			break
		end
		npcs:Cpr(model, true)
		task.wait(loops - NpcConfig.CprCheck)
	end
	npcs:Cpr(model, false)
	if sessions[player] and sessions[player].Model == model then
		sessions[player] = nil
		pose(player, nil)
	end
end

local function cpr(context: Types.Context, fighter: Types.Fighter, tool: Tools.Tool, model: Model)
	local player = fighter.Player
	local current = sessions[player]
	if current then
		local same = current.Model == model
		context.Services.NpcService:Cpr(current.Model, false)
		stop(player)
		if same then
			return
		end
	end
	local block = context.Services.NpcService:Cpr(model, false)
	if block and block ~= "Beating" then
		context.Services.NpcService:Say(model, "Misuse")
		return
	end
	if block == "Beating" then
		local body = context.Services.NpcService:Body(model)
		if body and body.Alive and not body.Conscious then
			body.Daze = math.max(0, body.Daze - 3)
		end
		return
	end
	local session: Session = { Model = model, Thread = nil }
	sessions[player] = session
	pose(player, "CPR")
	session.Thread = task.spawn(pump, context, player, model, tool)
end

local function defib(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	model: Model,
	part: BasePart
)
	local npcs = context.Services.NpcService
	local torso = model:FindFirstChild("UpperTorso") or part
	local at = if torso:IsA("BasePart") then torso.Position else part.Position
	context.Services.FxService:Emit(Wire.Zap, at, Vector3.yAxis, 6)
	npcs:Push(
		model,
		if torso:IsA("BasePart") then torso else part,
		Vector3.new(0, 15, 0) * Ragdoll.Mass(model)
	)
	local body = npcs:Body(model)
	local stopped = body ~= nil and (body.HeartStopped or not body.Alive)
	local done = npcs:Treat(model, tool.Key, part, fighter.Player)
	if done and stopped and body and body.Alive and not body.HeartStopped then
		context.Services.ProgressService:Stunt(fighter.Player, "Heart", 1)
	end
	return done
end

local function healSelf(context: Types.Context, fighter: Types.Fighter, tool: Tools.Tool): boolean
	local amount = selfUse[tool.Key]
	local character = fighter.Player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not amount or not humanoid or humanoid.Health <= 0 or humanoid.Health >= humanoid.MaxHealth then
		return false
	end
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + amount)
	local root = rootOf(fighter.Player)
	if root then
		context.Services.FxService:Emit(Wire.Heal, root.Position, Vector3.yAxis, 1)
	end
	return true
end

function Medic.Hit(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	part: BasePart,
	_point: Vector3,
	_direction: Vector3
)
	local player = fighter.Player
	local npcs = context.Services.NpcService
	local model = npcs:Find(part)
	if not model then
		local victim = Hits.Victim(part)
		if victim and (victim == player or victim.Character == part.Parent) and ready(fighter, tool) then
			healSelf(context, fighter, tool)
		end
		return
	end
	if not near(player, model, tool.Range) then
		return
	end
	if tool.Key == "CPR" then
		if ready(fighter, tool) then
			cpr(context, fighter, tool, model)
		end
		return
	end
	if not ready(fighter, tool) then
		return
	end
	local before = trouble(context, model)
	local done = if tool.Key == "Defibrillator"
		then defib(context, fighter, tool, model, part)
		else npcs:Treat(model, tool.Key, part, player)
	if done then
		rescue(context, player, model, before)
	end
end

function Medic.Fire(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	_origin: Vector3,
	_direction: Vector3,
	_charge: number
)
	if tool.Key == "CPR" then
		local session = sessions[fighter.Player]
		if session then
			context.Services.NpcService:Cpr(session.Model, false)
			stop(fighter.Player)
		end
		return
	end
	if ready(fighter, tool) then
		healSelf(context, fighter, tool)
	end
end

function Medic.Stop(player: Player)
	stop(player)
end

return Medic
