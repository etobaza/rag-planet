--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Law)
local Heat = require(ReplicatedStorage.Law.Heat)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local Sightline = require(script.Parent.Parent.Utils.Sightline)
local Air = require(script.Air)
local Blocks = require(script.Blocks)
local Gear = require(script.Gear)
local Marine = require(script.Marine)
local Motor = require(script.Motor)
local Patrol = require(script.Patrol)
local Scenes = require(script.Scenes)
local Squad = require(script.Squad)
local Trouble = require(script.Trouble)
local Types = require(script.Types)

type Wanted = Types.Wanted

local LawService = { Name = "LawService", Changed = Signal.new() }
local coverLimit = RateLimit.new(60, 1)
local services: { [string]: any } = {}
local connections: { any } = {}
local context: Types.Context
local worker: thread? = nil
local alive = false
local flat = Vector3.new(1, 0, 1)
local notices = Config.Notices
local calm: { [string]: boolean } = { Hand = true, Medic = true, Gadget = true }
local loud: { [string]: boolean } = { Gun = true, Launcher = true, Explosive = true }
local logged: { [string]: boolean } = {}
local thanked: { [Player]: number } = {}

local function enabled(player: Player): boolean
	local progress = services.ProgressService
	return not progress or progress:Setting(player, "Wanted") ~= false
end

local function body(player: Player): (BasePart?, Humanoid?, Model?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if root and root:IsA("BasePart") then root else nil, humanoid, character
end

local function where(player: Player): (Vector3?, Vector3, number)
	local root = body(player)
	if root and player:GetAttribute("Walking") == true then
		local mode = 0
		if services.VehicleService:Occupied(player) then
			mode = 1
		elseif player:GetAttribute("Flying") == true and root.Position.Y - Motor.Road > 30 then
			mode = 2
		end
		return root.Position, root.AssemblyLinearVelocity, mode
	end
	local position, velocity = services.FlightService:Where(player)
	return position, velocity, 2
end

local function notice(player: Player, kind: number, value: number?, extra: number?)
	if player.Parent == Players then
		Packets.LawNotice:FireClient(player, kind, value or 0, extra or 0)
	end
end

local function record(player: Player): Wanted
	local wanted = context.Wanted[player]
	if not wanted then
		wanted = {
			Player = player,
			Heat = Heat.New(),
			At = nil,
			Velocity = Vector3.zero,
			Mode = 0,
			Last = nil,
			Seen = false,
			WaveAt = 0,
			AirAt = 0,
			Still = nil,
			Cuff = nil,
			Yield = false,
			Reports = {},
			Gaps = {},
			Kills = 0,
			BountyAt = 0,
			Rubble = 0,
			RubbleAt = nil,
			RubbleDue = 0,
			Razed = 0,
			Flat = false,
			FlatAt = 0,
			Sea = false,
			TideAt = 0,
			TideAhead = false,
		}
		context.Wanted[player] = wanted
	end
	return wanted
end

local function publish(wanted: Wanted)
	local player, heat = wanted.Player, wanted.Heat
	local left = Heat.Left(heat, os.clock())
	player:SetAttribute("Stars", if heat.Stars > 0 then heat.Stars else nil)
	player:SetAttribute("Search", if left > 0 then workspace:GetServerTimeNow() + left else nil)
	LawService.Changed:Fire(player, heat.Stars)
end

local function cuff(wanted: Wanted, since: number?)
	if wanted.Cuff == since then
		return
	end
	wanted.Cuff = since
	wanted.Player:SetAttribute(
		"Cuff",
		if since then workspace:GetServerTimeNow() + Config.Arrest.Seconds - (os.clock() - since) else nil
	)
end

local function standDown(wanted: Wanted, now: number)
	local player = wanted.Player
	Heat.Clear(wanted.Heat)
	wanted.Still, wanted.Yield, wanted.Seen = nil, false, false
	wanted.Rubble, wanted.Razed = 0, 0
	table.clear(wanted.Reports)
	cuff(wanted, nil)
	publish(wanted)
	Squad.Release(context, player, now)
	for _, car in context.Cars do
		if car.Owner == player then
			Motor.Leave(context, car, now)
		end
	end
	for _, chopper in context.Choppers do
		if chopper.Owner == player then
			Air.Leave(chopper)
		end
	end
end

local function harm(player: Player, amount: number, origin: Vector3, kind: number): boolean
	local root, humanoid = body(player)
	if not root or not humanoid or humanoid.Health <= 0 or not enabled(player) then
		return false
	end
	local scale = if player:GetAttribute("Walking") == true then 1 else Config.Flying.Damage
	humanoid:TakeDamage(amount * scale)
	local away = origin - root.Position
	services.FxService:Emit(
		if kind == Body.Bullet then Wire.Goo else Wire.Thud,
		root.Position,
		if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis,
		2
	)
	return true
end

local function shove(player: Player, from: Vector3, power: number, topple: number)
	local root = body(player)
	if not root or player:GetAttribute("Walking") ~= true or not enabled(player) then
		return
	end
	local direction = (root.Position - from) * flat
	direction = if direction.Magnitude > 0.1 then direction.Unit else Vector3.xAxis
	Packets.SandboxPush:FireClient(
		player,
		root,
		(direction + Vector3.new(0, 0.45, 0)) * power * root.AssemblyMass
	)
	if topple > 0 then
		services.CombatService:Topple(player, topple)
	end
end

local function struck(_model: Model, player: Player, unit: Config.Unit, origin: Vector3, hit: boolean)
	if not hit then
		return
	end
	if unit.Stuns then
		if enabled(player) and player:GetAttribute("Walking") == true then
			services.CombatService:Topple(player, Config.Stun.Seconds)
		end
		return
	end
	local amount = if unit.Melee then unit.Damage else unit.Damage * Config.Shots
	if harm(player, amount, origin, if unit.Melee then Body.Blunt else Body.Bullet) and unit.Melee then
		shove(player, origin, Config.Melee.Shove, 0)
	end
end

local function rocket(_model: Model, origin: Vector3, at: Vector3)
	local spec = Config.Rocket
	local seconds = math.clamp((at - origin).Magnitude / spec.Speed, 0.25, 3)
	for _, player in Players:GetPlayers() do
		local root = body(player)
		if root and (root.Position - origin).Magnitude < 700 then
			Packets.LawRocket:FireClient(player, origin, at, seconds)
		end
	end
	task.delay(seconds, function()
		if not alive then
			return
		end
		local combat = services.CombatService
		combat.Hits.Explode(combat:Context(), at, spec.Radius, Body.Blast, spec.Damage * 2, spec.Push, nil)
		for _, player in Players:GetPlayers() do
			local root = body(player)
			local gap = if root then (root.Position - at).Magnitude else math.huge
			if gap < spec.Radius then
				harm(player, spec.Damage * (1 - gap / spec.Radius), at, Body.Blast)
			end
		end
	end)
end

local eye = Vector3.yAxis * Config.Tactics.Eye

local function watched(wanted: Wanted, at: Vector3, now: number): boolean
	if wanted.Heat.Stars > 0 and now - wanted.Heat.SeenAt < 2 then
		return true
	end
	for _, unit in context.Units do
		local position = if Config.Lawful[unit.Row.Faction] and Squad.Up(unit)
			then Squad.Position(unit)
			else nil
		if
			position
			and (position - at).Magnitude < Config.Witness
			and Sightline.Clear(position + eye, at, now)
		then
			return true
		end
	end
	return false
end

local function bystander(at: Vector3, now: number): Model?
	local best: Model?, gap = nil, Config.Witness
	for _, model in services.NpcService:Each() do
		if
			context.Units[model]
			or model:GetAttribute("Alive") == false
			or model:GetAttribute("Awake") == false
		then
			continue
		end
		local mode = model:GetAttribute("Mode")
		if mode == "Down" or mode == "Dead" or mode == "Held" or model:GetAttribute("Zombie") == true then
			continue
		end
		local spot = model:GetPivot().Position
		local distance = (spot - at).Magnitude
		if distance < gap and Sightline.Clear(spot + eye, at, now) then
			best, gap = model, distance
		end
	end
	return best
end

local function apply(wanted: Wanted, amount: number, cap: number, seen: boolean, now: number)
	local heat = wanted.Heat
	local before = heat.Stars
	Heat.Add(heat, amount, seen, now, cap)
	if seen and wanted.At then
		wanted.Last = wanted.At
	end
	if heat.Stars ~= before then
		if before == 0 then
			wanted.WaveAt, wanted.AirAt = now + 1.5, now + 6
			wanted.Last = wanted.Last or wanted.At
		end
		publish(wanted)
	end
end

local function offence(
	player: Player,
	kind: string,
	amount: number,
	cap: number,
	position: Vector3?,
	direct: boolean?
)
	if player.Parent ~= Players or not enabled(player) then
		return
	end
	local now = os.clock()
	local wanted = record(player)
	local gap = Config.Gaps[kind]
	if gap then
		if now - (wanted.Gaps[kind] or -math.huge) < gap then
			return
		end
		wanted.Gaps[kind] = now
	end
	wanted.At, wanted.Velocity, wanted.Mode = where(player)
	local at = position or wanted.At
	if not at or (not direct and Site.Inside(at, 0)) then
		return
	end
	if direct or watched(wanted, at, now) then
		apply(wanted, amount, cap, true, now)
		return
	end
	local witness = bystander(at, now)
	if not witness then
		if kind ~= "Gunfire" then
			apply(wanted, amount, cap, false, now)
		end
		return
	end
	for _, report in wanted.Reports do
		if report.Witness == witness then
			report.Amount += amount
			report.Cap = math.max(report.Cap, cap)
			return
		end
	end
	if #wanted.Reports >= 6 then
		return
	end
	local delay = context.Random:NextNumber(Config.WitnessSeconds[1], Config.WitnessSeconds[2])
	table.insert(wanted.Reports, { Amount = amount, Cap = cap, Witness = witness, Due = now + delay })
	local npcs = services.NpcService
	npcs:Emote(witness, "Film", delay)
	npcs:Say(witness, "Phone", true)
end

local function crime(player: Player, kind: string, position: Vector3?, direct: boolean?)
	local amount = Config.Crimes[kind]
	if amount then
		offence(player, kind, amount, Config.Caps[kind], position, direct)
	end
end

local function rubble(wanted: Wanted, now: number)
	local share = wanted.Rubble
	if share <= 0 or now < wanted.RubbleDue then
		return
	end
	local rule = Config.Rubble
	wanted.Rubble, wanted.RubbleDue = 0, now + rule.Gap
	wanted.Razed += share
	local cap = rule.Floor
	for _, tier in rule.Tiers do
		cap += if wanted.Razed >= tier then 1 else 0
	end
	local amount = math.min(rule.Most, rule.Base + Config.Crimes.Demolish * share)
	offence(wanted.Player, "Demolish", amount, cap, wanted.RubbleAt, share >= rule.Loud)
end

local function reports(wanted: Wanted, now: number)
	local list = wanted.Reports
	for index = #list, 1, -1 do
		local report = list[index]
		if now < report.Due then
			continue
		end
		table.remove(list, index)
		local witness = report.Witness
		local state = services.NpcService:Body(witness)
		local mode = witness:GetAttribute("Mode")
		local able = witness.Parent ~= nil
			and state ~= nil
			and state.Alive
			and state.Conscious
			and mode ~= "Down"
			and mode ~= "Held"
		if able then
			notice(wanted.Player, notices.Report, 0, 0)
			apply(wanted, report.Amount, report.Cap, true, now)
		else
			notice(wanted.Player, notices.Silenced, 0, 0)
		end
	end
end

local function armed(character: Model?): boolean
	local id = character and character:GetAttribute("Tool")
	local tool = if type(id) == "number" then Tools.Get(id) else nil
	return tool ~= nil and not calm[tool.Family]
end

local function busted(wanted: Wanted, now: number)
	local player = wanted.Player
	notice(player, notices.Busted, 0, 0)
	standDown(wanted, now)
	services.CombatService:Topple(player, 3)
	task.delay(1.8, function()
		if alive and player.Parent == Players then
			services.FlightService:Respawn(player)
		end
	end)
end

local function officer(wanted: Wanted, at: Vector3, reach: number): Types.Unit?
	for _, unit in context.Units do
		if unit.Owner == wanted.Player and unit.Row.Arrests and Squad.Up(unit) then
			local position = Squad.Position(unit)
			if position and ((position - at) * flat).Magnitude <= reach then
				return unit
			end
		end
	end
	return nil
end

local function crippled(wanted: Wanted, now: number): boolean
	if now < wanted.FlatAt then
		return wanted.Flat
	end
	wanted.FlatAt = now + 1
	wanted.Flat = false
	local model = services.VehicleService:Occupied(wanted.Player)
	for _, item in if model then model:GetDescendants() else {} do
		if item:IsA("CylindricalConstraint") and item:GetAttribute("Flat") then
			wanted.Flat = true
			break
		end
	end
	return wanted.Flat
end

local function seize(wanted: Wanted, at: Vector3, now: number)
	local rule = Config.Hunt
	wanted.Yield = false
	local crawl = if crippled(wanted, now) then rule.Flat.Crawl else rule.Crawl
	local pinned = if wanted.Sea
		then Marine.Pinned(context, wanted)
		else (wanted.Velocity * flat).Magnitude < crawl and (Motor.Near(
			context,
			wanted.Player,
			at,
			rule.Box
		) or officer(wanted, at, Config.Arrest.Reach + rule.Door) ~= nil)
	if not pinned then
		wanted.Still = nil
		cuff(wanted, nil)
		return
	end
	local since = wanted.Still or now
	wanted.Still = since
	local held = wanted.Cuff
	if now - since < (if wanted.Sea then Config.Marine.Hold else rule.Hold) then
		cuff(wanted, nil)
	elseif not held then
		cuff(wanted, now)
	elseif now - held >= Config.Arrest.Seconds then
		services.VehicleService:Eject(wanted.Player)
		busted(wanted, now)
	end
end

local function arrest(wanted: Wanted, now: number)
	local spec = Config.Arrest
	local root, _, character = body(wanted.Player)
	local at = wanted.At
	if root and at and wanted.Mode == 1 then
		seize(wanted, at, now)
		return
	end
	if not root or not at or wanted.Mode ~= 0 or wanted.Heat.Stars > spec.Stars then
		wanted.Still, wanted.Yield = nil, false
		cuff(wanted, nil)
		return
	end
	local down = character ~= nil and character:GetAttribute("Ragdoll") == true
	local quiet = wanted.Velocity.Magnitude < 2 and not armed(character)
	if down or quiet then
		wanted.Still = wanted.Still or now
	else
		wanted.Still = nil
	end
	local since = wanted.Still
	wanted.Yield = down or (since ~= nil and now - since >= spec.Still)
	if not wanted.Yield then
		cuff(wanted, nil)
		return
	end
	local near = officer(wanted, at, spec.Reach)
	if not near then
		cuff(wanted, nil)
		return
	end
	if not wanted.Cuff then
		cuff(wanted, now)
		services.NpcService:Say(near.Model, "CopCuff", true)
	elseif now - wanted.Cuff >= spec.Seconds then
		busted(wanted, now)
	end
end

local function dispatch(wanted: Wanted, now: number)
	local heat = wanted.Heat
	local wave = Config.Waves[heat.Stars]
	local target = Motor.Known(wanted)
	if not wave or not target or heat.Search == Heat.Search then
		return
	end
	local player = wanted.Player
	local high = wanted.Mode == 2 and target.Y - Motor.Road > 60
	local goal: Vector3? = target
	if wanted.Sea then
		Marine.Dispatch(context, wanted, target, now)
		goal = if now >= wanted.WaveAt then Marine.Quay(context, target) else nil
	end
	if goal and now >= wanted.WaveAt and not high and Motor.Holdable(goal) then
		local cars, seats, posted = Motor.Count(context, player)
		local _, allSeats = Motor.Count(context, nil)
		local mine, all = Squad.Count(context, player), Squad.Count(context, nil)
		local short = mine - posted + seats < wave.Units and cars < wave.Cars
		local full = all + allSeats >= Config.UnitLimit or #context.Cars >= Config.CarLimit
		if
			short
			and full
			and (Trouble.Draft(context, player, goal, now) or Patrol.Draft(context, player, goal, now))
		then
			wanted.WaveAt = now + wave.Gap
		elseif short and not full then
			local name = wave.Fleet[context.Random:NextInteger(1, #wave.Fleet)]
			local drift = wanted.Velocity * flat
			local driving = wanted.Mode == 1 and not wanted.Sea
			local toward: Vector3? = nil
			if driving and drift.Magnitude > 20 then
				local front = context.Random:NextNumber() < Config.Hunt.Front
				toward = if front then drift.Unit else -drift.Unit
			end
			local sent = Motor.Send(context, name, goal, player, nil, nil, toward)
			wanted.WaveAt = now + (if sent then wave.Gap elseif driving then 0.5 else 2)
		elseif Motor.Relieve(context, player, wave.Fleet, now) then
			wanted.WaveAt = now + 3
		end
	end
	Blocks.Try(context, wanted, now)
	local air = wave.Air or (wanted.Mode == 2 and heat.Stars >= 2)
	if air and now >= wanted.AirAt and not Air.Has(context, player) then
		local flown = Air.Draft(context, player, target) or Air.Send(context, player) ~= nil
		wanted.AirAt = now + (if flown then Config.Air.Respawn else 5)
	end
end

local function update(wanted: Wanted, now: number, dt: number, plan: boolean)
	local player = wanted.Player
	local heat = wanted.Heat
	reports(wanted, now)
	rubble(wanted, now)
	if heat.Stars == 0 then
		Heat.Step(heat, false, now, dt)
		return
	end
	if not enabled(player) then
		standDown(wanted, now)
		return
	end
	local _, humanoid = body(player)
	if humanoid and humanoid.Health <= 0 then
		notice(player, notices.Wasted, 0, 0)
		standDown(wanted, now)
		return
	end
	wanted.At, wanted.Velocity, wanted.Mode = where(player)
	wanted.Sea = wanted.Mode == 1 and Marine.Afloat(services.VehicleService:Occupied(player))
	local at = wanted.At
	local seen = at ~= nil and (Air.Sees(context, player) or Motor.Sees(context, player, at, now))
	if wanted.At and not seen then
		for _, unit in context.Units do
			if unit.Owner == player and unit.Dead == nil and now - unit.Order.Seen < 1.2 then
				seen = true
				break
			end
		end
	end
	wanted.Seen = seen
	if seen then
		wanted.Last = wanted.At
	end
	local event = Heat.Step(heat, seen, now, dt)
	if event == "Evaded" then
		notice(player, notices.Evaded, 0, 0)
		standDown(wanted, now)
		return
	elseif event then
		publish(wanted)
	end
	arrest(wanted, now)
	if plan and heat.Stars > 0 then
		dispatch(wanted, now)
	end
end

local function busy(): boolean
	if #context.Cars > 0 or #context.Choppers > 0 or next(context.Units) ~= nil or Trouble.Count() > 0 then
		return true
	end
	for _, wanted in context.Wanted do
		if wanted.Heat.Heat > 0 or #wanted.Reports > 0 then
			return true
		end
	end
	return false
end

local function guarded(name: string, step: any, ...: any)
	local ok, problem = xpcall(step, debug.traceback, ...)
	if ok then
		return
	end
	local text = tostring(problem)
	local key = name .. (string.match(text, "^[^\n]*") or "")
	if not logged[key] then
		logged[key] = true
		warn(`[LawService] {name} step failed: {text}`)
	end
end

local function loop()
	local last = os.clock()
	local planAt = 0
	while alive do
		local active = busy()
		task.wait(if active then Config.Tick else 1)
		if not alive then
			break
		end
		local now = os.clock()
		local dt = math.min(now - last, 1)
		last = now
		local plan = now >= planAt
		if plan then
			planAt = now + Config.Plan
		end
		debug.profilebegin("Law Step")
		for _, wanted in context.Wanted do
			guarded("Wanted", update, wanted, now, dt, plan)
		end
		if active then
			guarded("Squad", Squad.Step, context, now)
			guarded("Motor", Motor.Step, context, now)
			guarded("Marine", Marine.Step, context, now)
			guarded("Blocks", Blocks.Step, context, now)
			guarded("Air", Air.Step, context, now, dt)
		end
		guarded("Trouble", Trouble.Step, context, now)
		if plan then
			guarded("Feud", Squad.Feud, context)
			guarded("Scenes", Scenes.Step, context, now)
			guarded("Patrol", Patrol.Step, context, now)
		end
		debug.profileend()
	end
end

local function thank(player: Player, at: Vector3)
	local now = os.clock()
	if now - (thanked[player] or -math.huge) < Config.Trouble.Thanks.Gap then
		return
	end
	thanked[player] = now
	notice(player, notices.Citizen, 0, 0)
	local wanted = context.Wanted[player]
	if wanted and Heat.Relief(wanted.Heat, Config.Trouble.Thanks.Heat) > 0 then
		publish(wanted)
	end
	local progress = services.ProgressService
	if progress then
		progress:Stunt(player, "Citizen", 1)
	end
	for _, unit in context.Units do
		local position = Config.Lawful[unit.Row.Faction] and Squad.Up(unit) and Squad.Position(unit)
		if position and (position - at).Magnitude < Config.Witness then
			services.NpcService:Say(unit.Model, "CopThanks", true)
			return
		end
	end
end

local function hurt(model: Model, by: Player?, kind: string, lawKind: string)
	if not by then
		return
	end
	local unit = context.Units[model]
	local at = model:GetPivot().Position
	if not unit and Trouble.Culprit(model) then
		if kind == "Knockout" and Trouble.Subdue(model, false) then
			thank(by, at)
		end
	elseif not unit then
		local medic = model:GetAttribute("Medic") == true
		crime(by, if medic then "MedicAssault" else kind, at, medic)
	elseif Config.Lawful[unit.Row.Faction] then
		crime(by, lawKind, at, true)
		if unit.Dead == nil and unit.Leave == nil then
			unit.Owner = by
		end
	else
		unit.Grudge, unit.GrudgeUntil = by, os.clock() + Config.Grudge
	end
end

local function killed(model: Model, by: Player?)
	local unit = context.Units[model]
	local at = model:GetPivot().Position
	if unit then
		unit.Dead = unit.Dead or os.clock()
		local scene = unit.Scene
		if scene and scene.Fallen then
			scene.Fallen(unit, by)
		end
	elseif not by and model:GetAttribute("City") == true then
		Trouble.Report(context, "Body", at, nil, 1, os.clock())
	end
	if not by then
		return
	elseif not unit and Trouble.Subdue(model, true) then
		thank(by, at)
		return
	end
	local wanted = record(by)
	if unit and not Config.Lawful[unit.Row.Faction] then
		notice(by, notices.Hero, 0, 0)
		return
	end
	wanted.Kills += 1
	crime(by, if unit then "LawKill" else "Kill", at, unit ~= nil)
end

local function saved(model: Model, by: Player?)
	local unit = context.Units[model]
	if not unit or not Config.Lawful[unit.Row.Faction] then
		return
	end
	unit.Dead = nil
	local npcs = services.NpcService
	if npcs.Rally then
		npcs:Rally(model, Config.Trouble.Thanks.Rally)
	end
	if by then
		thank(by, model:GetPivot().Position)
	end
end

local function covered(player: Player, model: Instance?, point: Vector3)
	if
		coverLimit:Allow(player)
		and typeof(model) == "Instance"
		and model:IsA("Model")
		and typeof(point) == "Vector3"
		and point == point
	then
		services.NpcService:Veil(model, player, point)
	end
end

local function fired(player: Player, tool: Tools.Tool, origin: Vector3)
	if loud[tool.Family] then
		crime(player, "Gunfire", origin, false)
	end
end

function LawService.Crime(_self: any, player: Player, kind: string, position: Vector3?, direct: boolean?)
	crime(player, kind, position, direct)
end

function LawService.Shot(
	_self: any,
	part: BasePart,
	point: Vector3,
	impulse: Vector3,
	amount: number,
	by: Player?,
	kind: number?
): boolean
	return Air.Hit(context, part, point, impulse, amount, by, kind)
end

function LawService.Stars(_self: any, player: Player): number
	local wanted = context.Wanted[player]
	return if wanted then wanted.Heat.Stars else 0
end

function LawService.Raise(_self: any, player: Player, stars: number)
	local wanted = record(player)
	local now = os.clock()
	wanted.At, wanted.Velocity, wanted.Mode = where(player)
	if enabled(player) and Heat.Floor(wanted.Heat, stars, now) then
		wanted.WaveAt, wanted.AirAt = now + 1.5, now + 6
		wanted.Last = wanted.At
		publish(wanted)
	end
end

function LawService.Clear(_self: any, player: Player)
	local wanted = context.Wanted[player]
	if wanted then
		standDown(wanted, os.clock())
	end
end

function LawService.Scene(_self: any, player: Player, name: string): boolean
	return Scenes.Start(context, player, name, os.clock())
end

function LawService.Blocked(_self: any, model: Model, point: Vector3, away: Vector3)
	if Gear.Struck(model) then
		context.Services.FxService:Emit(Wire.Break, point, away, Wire.Debris.Glass + 16)
	end
end

function LawService.Stats(_self: any): { [string]: number }
	local wanted = 0
	for _, entry in context.Wanted do
		wanted += if entry.Heat.Stars > 0 then 1 else 0
	end
	return {
		Wanted = wanted,
		Units = Squad.Count(context, nil),
		Cars = #context.Cars,
		Boats = Marine.Count(context),
		Choppers = #context.Choppers,
		Troubles = Trouble.Count(),
		Patrols = Patrol.Count(),
	}
end

function LawService.Trouble(
	_self: any,
	kind: string,
	position: Vector3,
	culprit: Model?,
	severity: number?
): number?
	if position ~= position then
		return nil
	end
	return Trouble.Report(context, kind, position, culprit, severity, os.clock())
end

function LawService.Settle(_self: any, id: number)
	Trouble.Settle(id)
end

function LawService.Status(_self: any, id: number): string?
	return Trouble.Status(id)
end

function LawService.Patrol(_self: any, player: Player, kind: string): boolean
	return Patrol.Start(context, player, kind, os.clock())
end

function LawService.Boat(_self: any, player: Player, name: string?): boolean
	local at, velocity = where(player)
	local wanted = context.Wanted[player]
	local owner = if wanted and wanted.Heat.Stars > 0 then player else nil
	return at ~= nil
		and Marine.Send(context, name or Config.Marine.Visit, at, owner, nil, true, velocity * flat)
			~= nil
end

function LawService.Report(_self: any, player: Player, position: Vector3, _reason: string?)
	local wanted = context.Wanted[player]
	local now = os.clock()
	local at = wanted and wanted.At
	if
		not wanted
		or not at
		or wanted.Heat.Stars == 0
		or wanted.Seen
		or now - (wanted.Gaps.Tip or -math.huge) < Config.Tip.Gap
		or not ((position - at).Magnitude < Config.Tip.Reach)
	then
		return
	end
	wanted.Gaps.Tip = now
	wanted.Last = position
	notice(player, notices.Report, 0, 0)
end

function LawService.Init(_self: any, registry: { [string]: any })
	services = registry
	context = {
		Services = registry,
		Folder = nil :: any,
		Wanted = {},
		Units = {},
		Cars = {},
		Choppers = {},
		Host = { Where = where, Harm = struck, Rocket = rocket },
		Random = Random.new(),
		Crime = crime,
		Where = where,
		Harm = harm,
		Notice = notice,
	}
end

function LawService.Start(_self: any)
	alive = true
	context.Folder = Folders.Get("Law")
	task.spawn(Gear.Preload)
	local npcs, combat, traffic, flight =
		services.NpcService, services.CombatService, services.TrafficService, services.FlightService
	table.insert(
		connections,
		npcs.Struck:Connect(function(model: Model, by: Player?)
			hurt(model, by, "Assault", "LawAssault")
		end)
	)
	table.insert(
		connections,
		npcs.Knocked:Connect(function(model: Model, by: Player?)
			hurt(model, by, "Knockout", "LawAssault")
		end)
	)
	table.insert(connections, npcs.Killed:Connect(killed))
	table.insert(connections, npcs.Saved:Connect(saved))
	table.insert(
		connections,
		npcs.Grabbed:Connect(function(model: Model, player: Player, was: string)
			if was ~= "Down" and was ~= "Dead" then
				hurt(model, player, "Grab", "LawAssault")
			end
		end)
	)
	table.insert(connections, combat.Fired:Connect(fired))
	table.insert(connections, Packets.LawCover.OnServerEvent:Connect(covered))
	local vehicles = services.VehicleService
	table.insert(
		connections,
		vehicles.Wrecked:Connect(function(model: Model, by: Player?)
			Motor.Wrecked(context, model, by)
		end)
	)
	table.insert(
		connections,
		vehicles.Struck:Connect(function(model: Model, by: Player?)
			Motor.Struck(context, model, by)
		end)
	)
	table.insert(
		connections,
		vehicles.Driven:Connect(function(model: Model, player: Player)
			Motor.Stolen(context, model, player)
		end)
	)
	table.insert(
		connections,
		vehicles.Removed:Connect(function(model: Model)
			Motor.Gone(context, model)
		end)
	)
	table.insert(
		connections,
		traffic.Taken:Connect(function(player: Player, position: Vector3)
			crime(player, "CarTheft", position, false)
		end)
	)
	table.insert(
		connections,
		traffic.Crashed:Connect(function(player: Player, position: Vector3)
			crime(player, "Ram", position, false)
		end)
	)
	table.insert(
		connections,
		flight.Wrecked:Connect(function(player: Player, center: Vector3, share: number)
			local wanted = record(player)
			wanted.Rubble += share
			wanted.RubbleAt = center
		end)
	)
	table.insert(
		connections,
		services.StreetPropService.Knocked:Connect(function(player: Player, at: Vector3, count: number)
			local wanted = record(player)
			wanted.Rubble += count * Config.Rubble.Prop
			wanted.RubbleAt = at
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			local wanted = context.Wanted[player]
			if wanted then
				standDown(wanted, os.clock())
				context.Wanted[player] = nil
			end
			Blocks.Forget(player)
			coverLimit:Remove(player)
			thanked[player] = nil
		end)
	)
	worker = task.spawn(loop)
end

function LawService.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if worker and coroutine.status(worker) == "suspended" then
		task.cancel(worker)
	end
	worker = nil
	for model in context.Units do
		if model.Parent then
			services.NpcService:Remove(model)
		end
	end
	table.clear(context.Units)
	Trouble.Clear(context)
	Patrol.Clear()
	Motor.Clear(context)
	Marine.Clear()
	Air.Clear(context)
	Scenes.Clear(context)
	Blocks.Clear()
	for player in context.Wanted do
		player:SetAttribute("Stars", nil)
		player:SetAttribute("Search", nil)
		player:SetAttribute("Cuff", nil)
	end
	table.clear(context.Wanted)
end

return LawService
