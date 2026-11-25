--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Progress = require(ReplicatedStorage.Config.Progress)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Flights = require(script.Parent.Flights)
local Stunts = require(script.Parent.Stunts)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Combo = Types.Combo

local Deeds = {}

local function began(before: number?, after: number): boolean
	return (before or 0) <= 0 and after > 0
end

local function close(context: Context, player: Player, combo: Combo)
	context.Combos[player] = nil
	if combo.Count >= 2 then
		Stunts.Report(context, player, "Combo", combo.Count, nil)
	end
end

local function settle(context: Context, player: Player, combo: Combo)
	if context.Combos[player] ~= combo then
		return
	end
	local left = combo.At + combo.Gap - os.clock()
	if left > 0 then
		task.delay(left, settle, context, player, combo)
	else
		close(context, player, combo)
	end
end

local function combo(context: Context, player: Player, tool: Tools.Tool)
	local now = os.clock()
	local gap = tool.Cooldown + Progress.ComboGap
	local current = context.Combos[player]
	if current and now - current.At <= current.Gap then
		current.Count += 1
		current.At, current.Gap = now, gap
		return
	elseif current then
		close(context, player, current)
	end
	local started: Combo = { Count = 1, At = now, Gap = gap }
	context.Combos[player] = started
	task.delay(gap, settle, context, player, started)
end

local function chain(context: Context, player: Player, burst: { [Model]: boolean })
	if context.Chains[player] == burst then
		context.Chains[player] = nil
	end
	local count = 0
	for _ in burst do
		count += 1
	end
	if count >= 2 then
		Stunts.Report(context, player, "Chain", count, nil)
	end
end

function Deeds.Struck(
	context: Context,
	model: Model,
	player: Player,
	outcome: Body.Outcome,
	before: { [string]: number }
)
	if not context.Sessions[player] then
		return
	end
	if outcome.Severed then
		Stunts.Report(context, player, "Sever", math.max(#outcome.Severs, 1), nil)
	end
	if outcome.Gibbed then
		Stunts.Report(context, player, "Gib", 1, nil)
	end
	if outcome.Shattered then
		Stunts.Report(context, player, "Shatter", 1, nil)
	end
	local body = context.Services.NpcService:Body(model)
	if body then
		if began(before.Burning, body.Burning) then
			Stunts.Report(context, player, "Burn", 1, nil)
		end
		if began(before.Poison, body.Poison) then
			Stunts.Report(context, player, "Poison", 1, nil)
		end
		if began(before.Shocked, body.Shocked) then
			Stunts.Report(context, player, "Shock", 1, nil)
		end
		if (before.Frost or 0) < 100 and body.Frost >= 100 and body.Frozen <= 0 then
			Stunts.Report(context, player, "Freeze", 1, nil)
		end
	end
	Flights.Hit(context, model, player)
end

function Deeds.Melee(context: Context, player: Player, tool: Tools.Tool, severed: boolean)
	if not context.Sessions[player] then
		return
	end
	if not tool.Auto then
		combo(context, player, tool)
	end
	if severed and tool.Key == "FireAxe" then
		Stunts.Report(context, player, "AxeLimb", 1, nil)
	end
end

function Deeds.Treated(context: Context, player: Player, key: string)
	local kind = Progress.TreatStunts[key]
	if kind then
		Stunts.Report(context, player, kind, 1, nil)
	end
end

function Deeds.Felled(context: Context, model: Model, player: Player)
	local burst = context.Chains[player]
	if not burst then
		local fresh: { [Model]: boolean } = {}
		context.Chains[player] = fresh
		task.defer(chain, context, player, fresh)
		burst = fresh
	end
	burst[model] = true
end

function Deeds.Forget(context: Context, player: Player)
	context.Combos[player] = nil
	context.Chains[player] = nil
end

return Deeds
