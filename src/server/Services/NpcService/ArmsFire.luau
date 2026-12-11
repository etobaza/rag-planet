--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ArmsData = require(ReplicatedStorage.Sandbox.Arms)
local Ballistics = require(ReplicatedStorage.Sandbox.Ballistics)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Gadgets = require(ReplicatedStorage.Config.Gadgets)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Sightline = require(script.Parent.Parent.Parent.Utils.Sightline)
local Brain = require(script.Parent.Brain)
local Move = require(script.Parent.Move)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

export type Mark = {
	Npc: Npc?,
	Player: Player?,
	Part: BasePart,
	Position: Vector3,
	Velocity: Vector3,
	Hurt: boolean,
}

export type Kit = {
	Key: string,
	Tool: Tools.Tool,
	Row: ArmsData.Row,
	Given: Player?,
	Intent: string,
	Ward: Player?,
	Prey: Npc?,
	Until: number,
	Raised: boolean,
	RaisedAt: number,
	Left: number,
	Mag: number,
	NextAt: number,
	Reload: number,
	Uses: number,
	Placed: any,
	PlacedAt: number,
	Away: Vector3?,
	AwayUntil: number,
	ShowAt: number,
	ScanAt: number,
	Busy: number,
	Report: number,
	Stir: number,
	Drop: boolean,
	Fell: boolean,
}

export type Hooks = {
	Shove: ((world: World, player: Player, from: Vector3, power: number, topple: number) -> ())?,
	Grudge: ((world: World, npc: Npc, other: Npc, now: number) -> ())?,
	Provoke: ((world: World, npc: Npc, player: Player, now: number, eager: boolean?) -> ())?,
	Defended: ((
		world: World,
		npc: Npc,
		target: Npc,
		name: string,
		part: BasePart,
		toward: Vector3,
		at: number
	) -> boolean)?,
}

local Fire = {
	Hooks = {} :: Hooks,
	Stats = { Shots = 0, Projectiles = 0, Blasts = 0, Refused = 0 },
}
local config = NpcConfig.Arms
local random = Random.new()
local shots = RateLimit.new(config.Shots, 1)
local launches = RateLimit.new(config.Projectiles, 1)
local blasts = RateLimit.new(config.Blasts, 1)
local perDummy = RateLimit.new(config.PerDummy, 1)
local nearby: { Npc } = {}
local others: { Vector3 } = {}
local placed: { any } = {}
local growth = Gadgets.Growth

local function roll(): number
	return random:NextNumber()
end

local function services(world: World): (any, any)
	local combat = world.Services.CombatService
	return combat, combat:Context()
end

local function flat(vector: Vector3): Vector3
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 0.01 then level.Unit else Vector3.zAxis
end

function Fire.Use(world: World, npc: Npc, kit: Kit)
	kit.Uses = kit.Uses % 250 + 1
	world.Set(npc, "Use", kit.Uses)
end

function Fire.Cue(world: World, at: Vector3, name: string)
	world.Services.FxService:Emit(Wire.Cue, at, Vector3.yAxis, Wire.Cues[name])
end

function Fire.Raise(world: World, npc: Npc, kit: Kit, on: boolean, now: number)
	if kit.Raised ~= on then
		kit.Raised, kit.RaisedAt = on, now
		world.Set(npc, "Aim", if on then kit.Tool.Id else nil)
	end
end

function Fire.Muzzle(npc: Npc): Vector3
	local rig = npc.Rig
	local hand = rig.Parts.RightHand
	local from = if hand then hand.Position else rig.Root.Position + Vector3.yAxis
	return from + rig.Root.CFrame.LookVector * config.Muzzle * npc.Scale + Vector3.yAxis * 0.2
end

function Fire.Crowd(world: World, npc: Npc, mark: Mark, at: Vector3, radius: number): { Vector3 }
	table.clear(others)
	for _, other in world.Near(at, radius, nearby) do
		if other ~= npc and other ~= mark.Npc and other.Mode ~= "Dead" then
			table.insert(others, other.Rig.Root.Position)
		end
	end
	for _, viewer in world.Viewers do
		if viewer.Player ~= mark.Player and (viewer.Position - at).Magnitude <= radius then
			table.insert(others, viewer.Position)
		end
	end
	return others
end

function Fire.Open(world: World, npc: Npc, mark: Mark, origin: Vector3, goal: Vector3, now: number): boolean
	local clear, stop = Sightline.Shot(origin, goal, now)
	if not clear and (stop - goal).Magnitude > 2.5 then
		return false
	end
	local span = (goal - origin).Magnitude
	local crowd = Fire.Crowd(world, npc, mark, (origin + goal) / 2, span / 2 + 4)
	return ArmsData.Fire(origin, goal, crowd, config.Slack)
end

function Fire.Stir(world: World, kit: Kit, kind: string, at: Vector3, now: number)
	if now < kit.Stir then
		return
	end
	kit.Stir = now + config.Stir
	world.Services.NpcService:Stimulus(kind, at, 60)
end

function Fire.Report(world: World, npc: Npc, kit: Kit, kind: string, now: number)
	if now < kit.Report then
		return
	end
	kit.Report = now + config.Report
	local law = world.Services.LawService
	if law and law.Trouble then
		law:Trouble(kind, npc.Rig.Root.Position, npc.Rig.Model, 1)
	end
end

local function strike(
	world: World,
	npc: Npc,
	kit: Kit,
	mark: Mark,
	kind: number,
	amount: number,
	point: Vector3,
	direction: Vector3,
	impulse: number,
	now: number
)
	local target = mark.Npc
	if target then
		local combat, context = services(world)
		combat.Hits.Apply(context, mark.Part, kind, amount, point, direction, impulse, nil, false, kit.Tool)
		local grudge = Fire.Hooks.Grudge
		if grudge and not target.Zombie and target.Body.Conscious and target.Grudge ~= npc then
			grudge(world, target, npc, now)
		end
	elseif mark.Player and mark.Hurt then
		local shove = Fire.Hooks.Shove
		if shove then
			local heavy = kit.Tool.Weight >= 5 or kind == Body.Blast
			local push = config.Stagger
			shove(
				world,
				mark.Player,
				npc.Rig.Root.Position,
				push[1] * (if heavy then 1.6 else 1),
				if heavy then push[2] * 2 else 0
			)
		end
	end
end

local function relay(npc: Npc, tool: Tools.Tool, origin: Vector3, velocity: Vector3)
	local stamp = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local seen = player.Character and player.Character.PrimaryPart
		if seen and (seen.Position - origin).Magnitude <= Sandbox.FxRange then
			Packets.SandboxShot:FireClient(player, tool.Id, npc.Rig.Model, origin, velocity, stamp)
		end
	end
end

local function fly(world: World, npc: Npc, tool: Tools.Tool, origin: Vector3, velocity: Vector3, options: any)
	local combat, context = services(world)
	options.Ignore = { npc.Rig.Model }
	if combat.Projectiles.Launch(context, nil, tool, origin, velocity, options) then
		Fire.Stats.Projectiles += 1
		relay(npc, tool, origin, velocity)
	end
end

local function blast(world: World, at: Vector3, tool: Tools.Tool)
	local combat, context = services(world)
	Fire.Stats.Blasts += 1
	combat.Charges.Blast(context, at, tool, nil)
end

local function scatter(world: World, npc: Npc, at: Vector3, radius: number, now: number)
	for _, other in world.Near(at, radius, nearby) do
		if other ~= npc and other.Body.Conscious and not other.Zombie and other.Law == nil then
			Brain.Scare(world, other, at, 45, now)
		end
	end
end

local function chained(world: World, at: Vector3, radius: number): boolean
	local combat = world.Services.CombatService
	return combat.Charges.Near(at, radius)
end

local function landing(world: World, tool: Tools.Tool, fuse: number): any
	local combat = world.Services.CombatService
	local key = tool.Key
	if key == "Grenade" then
		return {
			Fuse = math.max(0.4, fuse),
			Expire = function(_context: any, shot: any)
				blast(world, shot.Position, tool)
			end,
		}
	elseif key == "FireJar" or key == "PoisonSplash" then
		return { Land = combat.Throw.Splash }
	elseif key == "StickyBomb" then
		return {
			Land = function(context: any, _shot: any, result: RaycastResult): boolean
				local frame, part = combat.Explosive.Seat(result)
				local charge = combat.Charges.Place(context, nil, tool, frame, part, tool.Fuse)
				table.insert(placed, { Charge = charge, At = os.clock() })
				return false
			end,
		}
	elseif key == "Boomerang" then
		return { Land = combat.Shots.Blunt, Expire = function() end }
	elseif tool.Sticks then
		return { Land = combat.Shots.Pierce }
	end
	return { Land = combat.Shots.Blunt }
end

local function liveCharges(world: World): number
	local charges = world.Services.CombatService.Charges
	local now = os.clock()
	for index = #placed, 1, -1 do
		local entry = placed[index]
		if entry.Charge.Live and now - entry.At > config.LooseSeconds then
			charges.Release(entry.Charge)
		end
		if not entry.Charge.Live then
			table.remove(placed, index)
		end
	end
	return #placed
end

function Fire.Shoot(world: World, npc: Npc, kit: Kit, mark: Mark, now: number)
	local tool, row = kit.Tool, kit.Row
	if now < kit.Reload then
		return
	end
	if row.Mag > 0 and kit.Mag <= 0 then
		kit.Mag = row.Mag
		kit.Reload = now + row.Reload * (0.9 + 0.3 * roll())
		kit.Left = 0
		Fire.Raise(world, npc, kit, false, now)
		Fire.Cue(world, Fire.Muzzle(npc), "Reload")
		if roll() < 0.5 then
			Speech.Say(world, npc, "ArmsReload", now)
		end
		return
	end
	if not kit.Raised then
		Fire.Raise(world, npc, kit, true, now)
		kit.NextAt = math.max(kit.NextAt, now + row.Aim * (0.85 + 0.3 * roll()))
		if row.Aim >= 1.5 then
			Speech.Say(world, npc, "ArmsAim", now)
		end
		return
	end
	local fired = 0
	while now >= kit.NextAt and fired < 3 do
		if kit.Left <= 0 then
			kit.Left = ArmsData.Count(row.Burst, roll)
		end
		if not Fire.Bullet(world, npc, kit, mark, now) then
			kit.NextAt = now + 0.45
			return
		end
		fired += 1
		kit.Left -= 1
		kit.Mag -= 1
		local gap = if kit.Left > 0
			then math.max(row.Gap, tool.Cooldown * 0.9)
			else math.max(ArmsData.Pause(row.Rest, roll), tool.Cooldown)
		kit.NextAt = math.max(kit.NextAt, now - 0.15) + gap
		if row.Mag > 0 and kit.Mag <= 0 then
			return
		end
	end
end

function Fire.Bullet(world: World, npc: Npc, kit: Kit, mark: Mark, now: number): boolean
	local tool, row = kit.Tool, kit.Row
	if not shots:Allow(Fire) or not perDummy:Allow(npc.Id) then
		return true
	end
	local origin = Fire.Muzzle(npc)
	local goal = mark.Position
	if not Fire.Open(world, npc, mark, origin, goal, now) then
		Fire.Stats.Refused += 1
		return false
	end
	local _, far = ArmsData.Band(row, tool.Range, npc.Scale)
	local chance =
		ArmsData.Chance(row, (goal - origin).Magnitude, far, mark.Velocity.Magnitude, now - kit.RaisedAt)
	local landed = 0
	for _ = 1, tool.Pellets do
		if roll() < chance then
			landed += 1
		end
	end
	local hit = landed > 0 and (mark.Npc ~= nil or mark.Hurt)
	local point = if hit then goal else ArmsData.Miss(origin, goal, roll)
	local direction = (point - origin).Unit
	world.Set(npc, "Shots", (npc.Attrs.Shots or 0) % 250 + 1)
	world.Services.FxService:Emit(Wire.Shot, origin, direction, tool.Id)
	Fire.Stats.Shots += 1
	if hit then
		local share = landed / tool.Pellets
		strike(
			world,
			npc,
			kit,
			mark,
			tool.Kind,
			tool.Damage * landed,
			point,
			direction,
			tool.Impulse * 0.6 * math.max(share, 0.35),
			now
		)
	end
	Fire.Stir(world, kit, "Shot", origin, now)
	Fire.Report(world, npc, kit, "Shooting", now)
	return true
end

function Fire.Throw(world: World, npc: Npc, kit: Kit, mark: Mark, now: number)
	local tool, row = kit.Tool, kit.Row
	if now < kit.NextAt or now < kit.Busy then
		return
	end
	if not kit.Raised then
		Fire.Raise(world, npc, kit, true, now)
		kit.NextAt = now + row.Aim + row.Cook
		if row.Cook > 0 then
			Speech.Say(world, npc, "ArmsWarn", now, true)
		end
		if tool.Key == "Grenade" then
			Fire.Cue(world, Fire.Muzzle(npc), "Pin")
		end
		return
	end
	local at = npc.Rig.Root.Position
	local origin = Fire.Muzzle(npc) + Vector3.yAxis * 0.6
	local gap = (mark.Position - origin).Magnitude
	local goal = ArmsData.Lead(origin, mark.Position, mark.Velocity, tool.Speed, tool.Lob)
	goal = ArmsData.Err(goal, gap, row.Accuracy, roll)
	local safe = ArmsData.Safe(row, tool.Radius)
	if safe > 0 then
		local crowd = Fire.Crowd(world, npc, mark, goal, safe)
		local risky = (goal - at).Magnitude < safe or not ArmsData.Clear(goal, safe, crowd)
		if risky or chained(world, goal, tool.Radius) then
			Fire.Stats.Refused += 1
			kit.NextAt = now + 0.8
			return
		end
	end
	if not launches:Allow(Fire) then
		return
	end
	local velocity = ArmsData.Lob(origin, goal, tool.Speed, tool.Lob, tool.Key)
	local limit = Combat.LaunchLimit(tool.Speed, tool.Lob, tool.Range, Ballistics.Fall(tool.Key))
	if velocity.Magnitude > limit then
		velocity = velocity.Unit * limit
	end
	Fire.Use(world, npc, kit)
	kit.Busy = now + 0.35
	kit.NextAt = now + math.max(ArmsData.Pause(row.Rest, roll), tool.Cooldown)
	local cooked = tool.Fuse - row.Cook
	local started = os.clock()
	task.delay(0.22, function()
		if not npc.Rig.Model.Parent then
			return
		end
		local from = Fire.Muzzle(npc) + Vector3.yAxis * 0.6
		local fumbled = not npc.Body.Conscious or npc.Mode == "Down"
		local options = landing(world, tool, cooked - (os.clock() - started))
		local throw = if fumbled then Vector3.new(0, 4, 0) else velocity
		if tool.Key == "Boomerang" and not fumbled then
			local home = npc.Rig.Root
			local forward, right = Combat.Heading((goal - from).Unit)
			local reach = math.clamp(gap, 12, tool.Range)
			local width, length = Combat.Loop(reach, tool.Range)
			local duration = length / tool.Speed
			throw = forward * tool.Speed
			options.Path = function(shot: any, dt: number): (Vector3, Vector3, boolean)
				local t = math.min(shot.Age / duration, 1)
				local spot = Combat.Boomerang(from, forward, right, reach, width, t, home.Position)
				return spot, (spot - shot.Position) / math.max(dt, 1e-3), t >= 1
			end
		end
		fly(world, npc, tool, from, throw, options)
	end)
	Fire.Raise(world, npc, kit, false, now)
	if safe > 0 then
		scatter(world, npc, goal, safe, now)
		kit.Away, kit.AwayUntil = Move.Away(npc, at, goal, safe + 6), now + config.Retreat
	end
	Fire.Report(world, npc, kit, if safe > 0 then "Shooting" else "Brawl", now)
end

function Fire.Launch(world: World, npc: Npc, kit: Kit, mark: Mark, now: number)
	local tool, row = kit.Tool, kit.Row
	if now < kit.Reload or now < kit.Busy then
		return
	end
	if row.Mag > 0 and kit.Mag <= 0 then
		kit.Mag = row.Mag
		kit.Reload = now + row.Reload
		Fire.Raise(world, npc, kit, false, now)
		Fire.Cue(world, Fire.Muzzle(npc), "Reload")
		return
	end
	if not kit.Raised then
		Fire.Raise(world, npc, kit, true, now)
		kit.NextAt = math.max(kit.NextAt, now + row.Aim * (0.85 + 0.3 * roll()))
		return
	end
	if now < kit.NextAt then
		return
	end
	local origin = Fire.Muzzle(npc)
	local goal = ArmsData.Lead(origin, mark.Position, mark.Velocity, tool.Speed, 0)
	goal = ArmsData.Err(goal, (goal - origin).Magnitude, row.Accuracy, roll)
	local safe = ArmsData.Safe(row, tool.Radius)
	local clear = Fire.Open(world, npc, mark, origin, goal, now)
	if safe > 0 then
		local crowd = Fire.Crowd(world, npc, mark, goal, safe)
		clear = clear
			and (goal - npc.Rig.Root.Position).Magnitude >= safe
			and ArmsData.Clear(goal, safe, crowd)
			and not chained(world, goal, tool.Radius)
	end
	if not clear then
		Fire.Stats.Refused += 1
		kit.NextAt = now + 0.6
		return
	end
	if not launches:Allow(Fire) then
		return
	end
	if kit.Left <= 0 then
		kit.Left = ArmsData.Count(row.Burst, roll)
	end
	kit.Left -= 1
	kit.Mag -= 1
	kit.NextAt = now
		+ (if kit.Left > 0 then math.max(row.Gap, tool.Cooldown) else ArmsData.Pause(row.Rest, roll))
	local rocket = tool.Key == "Rocket"
	local speed = if rocket then tool.Speed * 0.65 else tool.Speed
	local velocity = if rocket
		then (goal - origin).Unit * speed
		else ArmsData.Lob(origin, goal, speed, 0, tool.Key)
	if velocity.Magnitude > speed * 1.4 then
		velocity = velocity.Unit * speed * 1.4
	end
	world.Set(npc, "Shots", (npc.Attrs.Shots or 0) % 250 + 1)
	local combat = world.Services.CombatService
	local options: any = { Power = 1, Solid = rocket }
	if rocket then
		options.Land = function(_context: any, _shot: any, result: RaycastResult): boolean
			blast(world, result.Position + result.Normal * 0.5, tool)
			return false
		end
		options.Expire = function(_context: any, shot: any)
			blast(world, shot.Position, tool)
		end
		world.Services.FxService:Emit(Wire.Smoke, origin - velocity.Unit * 3, -velocity.Unit, 8)
		scatter(world, npc, goal, safe, now)
	else
		options.Land = if tool.Key == "Slingshot" then combat.Shots.Blunt else combat.Shots.Pierce
		options.Expire = function() end
	end
	fly(world, npc, tool, origin, velocity, options)
	Fire.Stir(world, kit, "Shot", origin, now)
	Fire.Report(world, npc, kit, "Shooting", now)
end

local function ground(at: Vector3, now: number): CFrame?
	local spot = Sightline.Ground(at + Vector3.new(0, 4, 0), 14, now)
	return if spot then CFrame.new(spot + Vector3.new(0, 0.12, 0)) else nil
end

function Fire.Place(world: World, npc: Npc, kit: Kit, mark: Mark, now: number): boolean
	local tool, row = kit.Tool, kit.Row
	local combat, context = services(world)
	local at = npc.Rig.Root.Position
	local safe = ArmsData.Safe(row, tool.Radius)
	local charge = kit.Placed
	if charge then
		if not charge.Live then
			kit.Placed, kit.NextAt = nil, now + ArmsData.Pause(row.Rest, roll)
			return false
		end
		local spot = charge.Handle.Position
		if Move.Distance(at, spot) < safe then
			Fire.Raise(world, npc, kit, false, now)
			Move.To(npc, Move.Away(npc, at, spot, safe + 6), NpcConfig.JogSpeed * 1.15, now)
			Brain.Pose(world, npc, nil)
			return true
		end
		Move.Stop(npc)
		Move.Face(npc, spot)
		if tool.Key == "C4" then
			Fire.Raise(world, npc, kit, true, now)
			local caught = (mark.Position - spot).Magnitude <= tool.Radius * 0.7
			local clear = ArmsData.Clear(spot, safe, Fire.Crowd(world, npc, mark, spot, safe))
			if clear and (caught or now - kit.PlacedAt > 14) and blasts:Allow(Fire) then
				Fire.Use(world, npc, kit)
				Fire.Stats.Blasts += 1
				Fire.Cue(world, Fire.Muzzle(npc), "Detonate")
				combat.Charges.Detonate(context, charge)
				kit.Placed, kit.NextAt = nil, now + ArmsData.Pause(row.Rest, roll)
				Fire.Report(world, npc, kit, "Shooting", now)
			end
		elseif now - kit.PlacedAt > (if tool.Key == "Mine" then 20 else 8) then
			kit.Placed, kit.NextAt = nil, now + ArmsData.Pause(row.Rest, roll)
		end
		return true
	end
	if now < kit.NextAt or liveCharges(world) >= config.Charges then
		return false
	end
	local toward = flat(at - mark.Position)
	local goal = mark.Position + toward * (if tool.Key == "Mine" then 5 else 2.5)
	goal = Vector3.new(goal.X, at.Y, goal.Z)
	if Move.Distance(at, goal) > 2.5 then
		Fire.Raise(world, npc, kit, false, now)
		Move.To(npc, goal, NpcConfig.JogSpeed, now)
		Brain.Pose(world, npc, nil)
		return true
	end
	Move.Stop(npc)
	local crowd = Fire.Crowd(world, npc, mark, goal, safe)
	local host = if tool.Key == "C4" and mark.Npc then mark.Part else nil
	local frame = if host then host.CFrame * CFrame.new(0, 0, host.Size.Z / 2) else ground(goal, now)
	if not frame or not ArmsData.Clear(goal, safe, crowd) or chained(world, goal, tool.Radius) then
		Fire.Stats.Refused += 1
		kit.NextAt = now + 2
		return false
	end
	Fire.Use(world, npc, kit)
	local made = combat.Charges.Place(context, nil, tool, frame, host, nil)
	table.insert(placed, { Charge = made, At = now })
	kit.Placed, kit.PlacedAt = made, now
	if tool.Key == "C4" or tool.Key == "Mine" then
		Fire.Cue(world, frame.Position, "Arm")
	end
	if tool.Key ~= "Mine" then
		Speech.Say(world, npc, "ArmsWarn", now, true)
		scatter(world, npc, goal, safe, now)
	end
	return true
end

local function tick(world: World, npc: Npc, kit: Kit, mark: Mark, now: number): boolean
	local row = kit.Row
	if not kit.Raised then
		Fire.Raise(world, npc, kit, true, now)
		kit.NextAt = math.max(kit.NextAt, now + row.Aim)
		return false
	end
	if now < kit.NextAt then
		return false
	end
	local origin = Fire.Muzzle(npc)
	if not Fire.Open(world, npc, mark, origin, mark.Position, now) then
		Fire.Stats.Refused += 1
		kit.NextAt = now + 0.5
		return false
	end
	if not shots:Allow(Fire) then
		return false
	end
	if kit.Left <= 0 then
		kit.Left = ArmsData.Count(row.Burst, roll)
	end
	kit.Left -= 1
	kit.NextAt = now + (if kit.Left > 0 then math.max(row.Gap, 0.2) else ArmsData.Pause(row.Rest, roll))
	return true
end

local beams: { [string]: { any } } = {
	Flamethrower = { Body.Fire, 2, Wire.Fire, 2 },
	Laser = { Body.Sharp, 0.3, Wire.Spark, 2 },
	BoilingWater = { Body.Fire, 3, Wire.Steam, 3 },
	FreezeRay = { Body.Cold, 3, Wire.Frost, 2 },
	Taser = { Body.Shock, 1, Wire.Zap, 2 },
	Lightning = { Body.Shock, 1, Wire.Bolt, 6 },
}

local function zap(world: World, npc: Npc, kit: Kit, mark: Mark, now: number)
	local tool = kit.Tool
	local spec = beams[tool.Key]
	local origin = Fire.Muzzle(npc)
	local direction = (mark.Position - origin).Unit
	local effects = world.Services.FxService
	if tool.Key ~= "Flamethrower" and tool.Key ~= "BoilingWater" then
		effects:Emit(Wire.Shot, origin, direction, tool.Id)
	else
		effects:Emit(Wire.Smoke, origin, direction, 2)
	end
	local kind = if spec then spec[1] :: number else tool.Kind
	local amount = tool.Damage * (if spec then spec[2] :: number else 1)
	strike(world, npc, kit, mark, kind, amount, mark.Position, direction, tool.Impulse * 0.4, now)
	if spec then
		effects:Emit(spec[3] :: number, mark.Position, -direction, spec[4] :: number)
	end
	Fire.Stir(world, kit, "Weapon", origin, now)
end

local function resize(world: World, mark: Mark, grow: boolean)
	local target = mark.Npc
	if not target then
		return
	end
	local model = target.Rig.Model
	local current = model:GetScale()
	local scale = Fields.Scale(current, grow, growth.Step, growth.Min, growth.Max)
	if math.abs(scale - current) > 1e-3 then
		world.Services.NpcService:Resize(model, scale)
		world.Services.FxService:Emit(Wire.Swirl, mark.Position, Vector3.yAxis, 3)
	end
end

local function push(world: World, npc: Npc, kit: Kit, mark: Mark, now: number)
	local direction = flat(mark.Position - npc.Rig.Root.Position)
	local lift = kit.Tool.Key == "GravityGun"
	local velocity = if lift
		then direction * 8 + Vector3.new(0, 46, 0)
		else direction * 58 + Vector3.new(0, 18, 0)
	local target = mark.Npc
	world.Services.FxService:Emit(Wire.Shot, Fire.Muzzle(npc), direction, kit.Tool.Id)
	if target then
		world.Ragdoll(target, now, 2.5)
		world.Push(target, Ragdoll.Torso(target.Rig), velocity)
		local grudge = Fire.Hooks.Grudge
		if grudge and target.Body.Conscious and not target.Zombie then
			grudge(world, target, npc, now)
		end
	elseif mark.Player and mark.Hurt then
		local shove = Fire.Hooks.Shove
		if shove then
			shove(world, mark.Player, npc.Rig.Root.Position, velocity.Magnitude * 0.5, 1.2)
		end
	end
end

local function lasso(world: World, npc: Npc, mark: Mark, now: number)
	local target = mark.Npc
	local hand = npc.Rig.Parts.RightHand
	if not target or not hand then
		return
	end
	local torso = Ragdoll.Torso(target.Rig)
	local from = Instance.new("Attachment")
	from.Name = "ArmsLasso"
	from.Parent = hand
	local to = Instance.new("Attachment")
	to.Name = "ArmsLasso"
	to.Parent = torso
	local rope = Instance.new("RopeConstraint")
	rope.Attachment0, rope.Attachment1 = from, to
	rope.Length = (hand.Position - torso.Position).Magnitude + 2
	rope.Visible = true
	rope.Thickness = 0.08
	rope.Color = BrickColor.new(Color3.fromRGB(198, 164, 112))
	rope.Parent = hand
	Debris:AddItem(rope, 1.4)
	Debris:AddItem(from, 1.4)
	Debris:AddItem(to, 1.4)
	world.Ragdoll(target, now, 2.5)
	local pull = flat(npc.Rig.Root.Position - torso.Position)
	world.Push(target, torso, pull * config.Lasso + Vector3.new(0, 10, 0))
end

local function blink(world: World, npc: Npc, mark: Mark, now: number)
	local at = npc.Rig.Root.Position
	local band = config.Blink
	local away = Move.Away(npc, at, mark.Position, band[1] + (band[2] - band[1]) * roll())
	local spot = Sightline.Ground(away + Vector3.new(0, 30, 0), 60, now)
	if not spot or npc.Rig.Root.Anchored then
		return
	end
	local effects = world.Services.FxService
	effects:Emit(Wire.Swirl, at, Vector3.yAxis, 4)
	Fire.Cue(world, at, "Blink")
	local root = npc.Rig.Root
	root.CFrame = CFrame.new(spot + Vector3.new(0, 3 * npc.Scale, 0)) * root.CFrame.Rotation
	effects:Emit(Wire.Swirl, spot, Vector3.yAxis, 4)
end

local function dart(world: World, npc: Npc, kit: Kit, mark: Mark)
	local tool = kit.Tool
	local combat = world.Services.CombatService
	local origin = Fire.Muzzle(npc)
	local goal = ArmsData.Lead(origin, mark.Position, mark.Velocity, tool.Speed, 0)
	goal = ArmsData.Err(goal, (goal - origin).Magnitude, kit.Row.Accuracy, roll)
	local velocity = ArmsData.Lob(origin, goal, tool.Speed, 0, tool.Key)
	local cure = if tool.Key == "SleepDart"
		then "Sleep"
		elseif tool.Key == "MedicineDart" then "MedicineDart"
		else nil
	fly(world, npc, tool, origin, velocity, {
		Land = function(context: any, shot: any, result: RaycastResult): boolean
			local part = result.Instance
			local keep = combat.Shots.Pierce(context, shot, result)
			local model = if cure and part:IsA("BasePart") then world.Services.NpcService:Find(part) else nil
			if model and cure then
				world.Services.NpcService:Treat(model, cure, part, nil)
			end
			return keep
		end,
		Expire = function() end,
	})
end

function Fire.Gadget(world: World, npc: Npc, kit: Kit, mark: Mark, now: number): boolean
	local use = kit.Row.Use
	if use == "Beam" or use == "Freeze" then
		if tick(world, npc, kit, mark, now) then
			zap(world, npc, kit, mark, now)
		end
		return true
	elseif use == "Resize" then
		if mark.Npc and tick(world, npc, kit, mark, now) then
			world.Services.FxService:Emit(
				Wire.Shot,
				Fire.Muzzle(npc),
				(mark.Position - Fire.Muzzle(npc)).Unit,
				kit.Tool.Id
			)
			resize(world, mark, kit.Key == "GrowthRay")
		end
		return mark.Npc ~= nil
	elseif use == "Push" then
		if tick(world, npc, kit, mark, now) then
			kit.Left = 0
			push(world, npc, kit, mark, now)
		end
		return true
	elseif use == "Dart" then
		if tick(world, npc, kit, mark, now) and launches:Allow(Fire) then
			kit.Left = 0
			Fire.Use(world, npc, kit)
			dart(world, npc, kit, mark)
		end
		return true
	end
	if now < kit.NextAt then
		return false
	end
	local target = mark.Npc
	kit.NextAt = now + ArmsData.Pause(kit.Row.Rest, roll)
	if use == "Float" and target then
		local gadgets = world.Services.GadgetService
		Fire.Use(world, npc, kit)
		if gadgets and gadgets.Float then
			local torso = Ragdoll.Torso(target.Rig)
			gadgets:Float(torso, torso.Position)
		end
		Speech.Say(world, npc, "ArmsShow", now)
	elseif use == "Lasso" and target then
		Fire.Use(world, npc, kit)
		Fire.Cue(world, Fire.Muzzle(npc), "Lasso")
		lasso(world, npc, mark, now)
	elseif use == "Sign" and target then
		local gadgets = world.Services.GadgetService
		Fire.Use(world, npc, kit)
		if gadgets and gadgets.Sign and gadgets:Sign(target.Rig.Model) then
			Speech.Say(world, npc, "ArmsShow", now)
		end
	elseif
		use == "Blink" and (Move.Distance(npc.Rig.Root.Position, mark.Position) < 8 or npc.Body.Pain > 30)
	then
		Fire.Use(world, npc, kit)
		blink(world, npc, mark, now)
	elseif use == "Shout" then
		Fire.Use(world, npc, kit)
		Fire.Cue(world, Fire.Muzzle(npc), "Shout")
		Speech.Say(world, npc, "ArmsShout", now, true)
		scatter(world, npc, npc.Rig.Root.Position, 25, now)
		Fire.Stir(world, kit, "Scream", npc.Rig.Root.Position, now)
	elseif use == "Show" then
		Fire.Show(world, npc, kit, now)
	elseif use == "Fumble" then
		Fire.Use(world, npc, kit)
		Speech.Say(world, npc, "ArmsFumble", now, true)
		kit.Drop = roll() < config.Fumble
	end
	return false
end

function Fire.Show(world: World, npc: Npc, kit: Kit, now: number)
	local tool = kit.Tool
	Fire.Use(world, npc, kit)
	Speech.Say(world, npc, "ArmsShow", now, true)
	if tool.Key == "Fireworks" and liveCharges(world) < config.Charges then
		local at = npc.Rig.Root.Position + npc.Rig.Root.CFrame.LookVector * 6
		local frame = ground(at, now)
		if frame then
			local combat, context = services(world)
			table.insert(
				placed,
				{ Charge = combat.Charges.Place(context, nil, tool, frame, nil, nil), At = now }
			)
		end
	else
		world.Act(npc, "Flex")
	end
end

function Fire.Forget(npc: Npc)
	perDummy:Remove(npc.Id)
end

function Fire.Swing(world: World, npc: Npc, kit: Kit, mark: Mark, reach: number, now: number)
	local tool, row = kit.Tool, kit.Row
	if now < kit.NextAt or now < kit.Busy then
		return
	end
	if kit.Left <= 0 then
		kit.Left = ArmsData.Count(row.Combo, roll)
		if row.Charged > 0 and roll() < row.Charged and not kit.Raised then
			Fire.Raise(world, npc, kit, true, now)
			kit.NextAt = now + math.max(tool.Hold, 0.5) * (0.6 + 0.4 * roll())
			return
		end
	end
	local charge = if kit.Raised then 1 else 0
	local alt = row.Move ~= "" and kit.Left == 1 and roll() < 0.22
	local club = row.Use ~= "Swing"
	local windup = if club then 0.2 else math.max(tool.Windup, 0.12)
	Fire.Use(world, npc, kit)
	Fire.Raise(world, npc, kit, false, now)
	kit.Left -= 1
	local recover = if club then 0.5 else tool.Windup + tool.Active + tool.Recovery
	kit.Busy = now + windup + 0.1
	kit.NextAt = now + math.max(tool.Cooldown, recover) * (0.95 + 0.3 * roll())
	if kit.Left <= 0 then
		kit.NextAt += ArmsData.Pause(row.Rest, roll)
	end
	if tool.Key == "Chainsaw" and roll() < 0.3 then
		Speech.Say(world, npc, "ArmsShout", now)
		Fire.Cue(world, Fire.Muzzle(npc), "Rev")
	end
	task.delay(windup, function()
		Fire.Land(world, npc, kit, mark, reach, charge, if alt then row.Move else "", club)
	end)
end

function Fire.Land(
	world: World,
	npc: Npc,
	kit: Kit,
	mark: Mark,
	reach: number,
	charge: number,
	alt: string,
	club: boolean
)
	if not npc.Rig.Model.Parent or not npc.Body.Conscious or npc.Mode == "Down" or npc.Mode == "Dead" then
		return
	end
	local tool = kit.Tool
	local from = npc.Rig.Root.Position
	local part = mark.Part
	local offset = (part.Position - from) * Vector3.new(1, 0, 1)
	if offset.Magnitude > reach + 1.5 or not part.Parent then
		return
	end
	local toward = flat(offset)
	local now = os.clock()
	local target = mark.Npc
	if not target then
		if mark.Player and mark.Hurt then
			local shove = Fire.Hooks.Shove
			if shove then
				local weight = math.clamp(tool.Weight, 1, 6)
				shove(
					world,
					mark.Player,
					from,
					8 + weight * 3 * (1 + charge),
					if weight >= 5 or charge > 0 then 1.2 else 0
				)
			end
		end
		return
	end
	local defended = Fire.Hooks.Defended
	if defended and defended(world, npc, target, "Hook", part, toward, now) then
		return
	end
	local parts = target.Rig.Parts
	local struck = part
	if alt == "Sweep" then
		struck = parts.LeftLowerLeg or parts.RightLowerLeg or part
	elseif alt == "Thrust" or roll() < 0.3 then
		struck = parts.Head or part
	end
	if club then
		strike(world, npc, kit, mark, Body.Blunt, config.Club, struck.Position, toward, 300, now)
		return
	end
	local scaleDamage, scaleKnock = Combat.Scale(tool, charge)
	local amount = tool.Damage * scaleDamage * (if alt == "Shove" then 0.2 else 1)
	local limb = Body.Parts[struck.Name]
	if tool.Edge > 0 and limb and limb ~= "Torso" and limb ~= "Head" then
		amount *= 1 + tool.Edge * 0.5
	end
	local downed = target.Mode == "Down" or target.Mode == "Dead"
	local direction, impulse =
		Combat.Swing(tool, struck.Name, toward, scaleKnock, npc.Rig.Root.AssemblyLinearVelocity, downed)
	if alt == "Shove" then
		impulse *= 1.8
	end
	strike(world, npc, kit, {
		Npc = target,
		Player = nil,
		Part = struck,
		Position = struck.Position,
		Velocity = mark.Velocity,
		Hurt = true,
	}, tool.Kind, amount, struck.Position, direction, impulse, now)
	if tool.Knockout > 0 and target.Body.Alive then
		target.Body.Daze = math.max(target.Body.Daze, tool.Knockout)
		world.Ragdoll(target, now)
	elseif alt == "Sweep" and target.Body.Alive then
		world.Knock(target, 1.5 + roll(), now)
	end
	Fire.Report(world, npc, kit, "Brawl", now)
end

return Fire
