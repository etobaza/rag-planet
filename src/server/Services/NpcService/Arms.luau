--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ArmsData = require(ReplicatedStorage.Sandbox.Arms)
local Body = require(ReplicatedStorage.Sandbox.Body)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Fire = require(script.Parent.ArmsFire)
local Gear = require(script.Parent.ArmsGear)
local Brain = require(script.Parent.Brain)
local Hazards = require(script.Parent.Hazards)
local Move = require(script.Parent.Move)
local Prefs = require(script.Parent.Prefs)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World
type Kit = Fire.Kit
type Mark = Fire.Mark
type Slot = { Band: string, Until: number }
type Reach = { Item: Model, At: number }

local Arms = {}
local config = NpcConfig.Arms
local kits: { [Npc]: Kit } = {}
local slots: { [Npc]: Slot } = {}
local reaching: { [Npc]: Reach } = {}
local random = Random.new()
local nearby: { Npc } = {}
local melee: { [string]: boolean } = { Swing = true, Club = true, Treat = true }

Arms.Hooks = Fire.Hooks

local function viewerOf(world: World, player: Player): Types.Viewer?
	for _, viewer in world.Viewers do
		if viewer.Player == player then
			return viewer
		end
	end
	return nil
end

local function make(key: string, by: Player?, now: number): Kit?
	local tool, row = Tools.ByKey[key], ArmsData.Row(key)
	if not tool or not row then
		return nil
	end
	return {
		Key = key,
		Tool = tool,
		Row = row,
		Given = by,
		Intent = "",
		Ward = nil,
		Prey = nil,
		Until = 0,
		Raised = false,
		RaisedAt = now,
		Left = 0,
		Mag = row.Mag,
		NextAt = 0,
		Reload = 0,
		Uses = 0,
		Placed = nil,
		PlacedAt = 0,
		Away = nil,
		AwayUntil = 0,
		ShowAt = now + random:NextNumber(config.ShowEvery[1], config.ShowEvery[2]),
		ScanAt = 0,
		Busy = 0,
		Report = 0,
		Stir = 0,
		Drop = false,
		Fell = false,
	}
end

local function hostile(held: Kit): boolean
	return held.Row.Hostile and held.Row.Use ~= "Bare" and held.Row.Use ~= "Fumble"
end

local function band(npc: Npc): string
	return if npc.Lod <= NpcConfig.ThinkNear
		then "Near"
		elseif npc.Lod <= NpcConfig.ThinkMid then "Mid"
		else "Far"
end

local function cap(name: string): number
	local active = config.Active
	return if name == "Near" then active.Near elseif name == "Mid" then active.Mid else active.Far
end

local function slot(npc: Npc, now: number): boolean
	local name = band(npc)
	local hold = now + npc.Lod * 2 + 0.5
	local mine = slots[npc]
	if mine and mine.Band == name and mine.Until > now then
		mine.Until = hold
		return true
	end
	local count = 0
	for other, entry in slots do
		if entry.Until <= now or other.Rig.Model.Parent == nil then
			slots[other] = nil
		elseif entry.Band == name and other ~= npc then
			count += 1
		end
	end
	if count >= cap(name) then
		return false
	end
	slots[npc] = { Band = name, Until = hold }
	return true
end

function Arms.Held(npc: Npc): string?
	local held = kits[npc]
	return if held then held.Key else nil
end

function Arms.Npc(target: Npc): Mark
	local torso = Ragdoll.Torso(target.Rig)
	return {
		Npc = target,
		Player = nil,
		Part = torso,
		Position = torso.Position,
		Velocity = target.Rig.Root.AssemblyLinearVelocity,
		Hurt = true,
	}
end

function Arms.Player(world: World, player: Player, root: BasePart): Mark
	local viewer = viewerOf(world, player)
	return {
		Npc = nil,
		Player = player,
		Part = root,
		Position = root.Position,
		Velocity = root.AssemblyLinearVelocity,
		Hurt = viewer ~= nil and viewer.HurtMe,
	}
end

function Arms.Give(world: World, npc: Npc, key: string?, by: Player?): boolean
	if npc.Law or npc.Zombie or not npc.Body.Alive then
		return false
	end
	local now = os.clock()
	local old = kits[npc]
	if old then
		Fire.Raise(world, npc, old, false, now)
	end
	if key == nil then
		kits[npc], slots[npc] = nil, nil
		world.Set(npc, "Weapon", nil)
		if npc.Role == "Armed" then
			npc.Role = ""
			world.Set(npc, "Role", nil)
		end
		return true
	end
	if npc.Body.Limbs.RightArm.Severed then
		return false
	end
	local made = make(key, by, now)
	if not made then
		return false
	end
	if old then
		made.Intent, made.Ward, made.Until = old.Intent, old.Ward, old.Until
	end
	kits[npc] = made
	world.Set(npc, "Weapon", key)
	if made.Row.Use == "Treat" then
		npc.Kit, npc.Defib = true, npc.Defib or key == "Defibrillator"
		world.Set(npc, "Kit", if npc.Defib then "Defib" else "Medic")
	elseif hostile(made) and npc.Role ~= "Brute" then
		npc.Role = "Armed"
		world.Set(npc, "Role", "Armed")
	end
	return true
end

function Arms.Dress(world: World, npc: Npc, prefs: Prefs.Prefs, by: Player?)
	local key = Gear.Choose(npc, prefs, world.Services.ProgressService, by)
	if key then
		Arms.Give(world, npc, key, nil)
	end
end

function Arms.Show(world: World, npc: Npc, key: string?)
	if npc.Law then
		return
	end
	local held = kits[npc]
	local shown = if key == nil then (if held then held.Key else nil) elseif key == "" then nil else key
	world.Set(npc, "Weapon", shown)
end

function Arms.Drop(world: World, npc: Npc, push: Vector3?): Model?
	local held = kits[npc]
	if not held or npc.Law then
		return nil
	end
	Arms.Give(world, npc, nil)
	local root = npc.Rig.Root
	local hand = npc.Rig.Parts.RightHand or root
	local velocity = push or root.AssemblyLinearVelocity + root.CFrame.LookVector * 4 + Vector3.new(0, 8, 0)
	local dropped = Gear.Drop(held.Key, hand.CFrame, velocity)
	if dropped then
		task.delay(0.45, function()
			local part = dropped.PrimaryPart
			if part and dropped.Parent then
				Fire.Cue(world, part.Position, "Clatter")
			end
		end)
	end
	return dropped
end

function Arms.Forget(npc: Npc)
	kits[npc], slots[npc], reaching[npc] = nil, nil, nil
	Fire.Forget(npc)
end

function Arms.Fall(world: World, npc: Npc, now: number)
	local held = kits[npc]
	if not held or held.Fell or npc.Law then
		return
	end
	held.Fell, held.Away, held.Left = true, nil, 0
	Fire.Raise(world, npc, held, false, now)
	if not npc.Body.Alive or random:NextNumber() < config.DropChance then
		Arms.Drop(world, npc, nil)
	end
end

function Arms.Struck(world: World, npc: Npc, part: BasePart, amount: number, now: number)
	local held = kits[npc]
	if not held or npc.Law or not npc.Body.Conscious then
		return
	end
	local hand = part.Name == "RightHand" or part.Name == "RightLowerArm"
	local roll = random:NextNumber()
	if
		(hand and amount >= config.Disarm and roll < 0.7)
		or (amount >= config.Wrench and roll < config.DropChance)
	then
		Arms.Drop(world, npc, nil)
		Speech.Say(world, npc, "ArmsFumble", now, true)
	end
end

function Arms.Move(npc: Npc): string?
	local held = kits[npc]
	local move = if held and held.Row.Use == "Bare" then held.Row.Move else ""
	return if move ~= "" and NpcConfig.Moves[move] then move else nil
end

local function retreat(world: World, npc: Npc, held: Kit, now: number): boolean
	local away = held.Away
	if not away then
		return false
	end
	if now >= held.AwayUntil or Move.Distance(npc.Rig.Root.Position, away) < 2 then
		held.Away = nil
		return false
	end
	Fire.Raise(world, npc, held, false, now)
	Move.To(npc, away, NpcConfig.JogSpeed * 1.15, now)
	Brain.Pose(world, npc, nil)
	return true
end

function Arms.Fight(world: World, npc: Npc, mark: Mark, now: number): boolean
	local held = kits[npc]
	if not held then
		return false
	end
	local row = held.Row
	local use = row.Use
	if use == "Fumble" then
		Fire.Gadget(world, npc, held, mark, now)
		if held.Drop then
			held.Drop = false
			Arms.Drop(world, npc, nil)
		end
		return false
	elseif use == "Bare" or use == "Show" or not slot(npc, now) then
		Fire.Raise(world, npc, held, false, now)
		return false
	end
	if retreat(world, npc, held, now) then
		return true
	end
	local at = npc.Rig.Root.Position
	local danger = if held.Placed then nil else Hazards.Charge(world, at, config.Flinch)
	if danger then
		held.Away, held.AwayUntil = Move.Away(npc, at, danger, config.Flinch * 2), now + config.Retreat
		Speech.Say(world, npc, "Panic", now)
		return retreat(world, npc, held, now)
	end
	local threaten = mark.Player ~= nil and not mark.Hurt and not melee[use]
	if use == "Place" and not threaten and Fire.Place(world, npc, held, mark, now) then
		return true
	end
	local near, far = ArmsData.Band(row, held.Tool.Range, npc.Scale)
	local distance = Move.Distance(at, mark.Position)
	if distance > far then
		if distance > far + 6 then
			Fire.Raise(world, npc, held, false, now)
		end
		Move.To(npc, mark.Position, NpcConfig.JogSpeed, now)
		Brain.Pose(world, npc, nil)
		return true
	elseif distance < near then
		Move.To(npc, Move.Away(npc, at, mark.Position, near + 4), NpcConfig.JogSpeed, now)
		Brain.Pose(world, npc, nil)
		return true
	end
	Move.Stop(npc)
	Move.Face(npc, mark.Position)
	Brain.Pose(world, npc, nil)
	if threaten then
		Fire.Raise(world, npc, held, true, now)
		if now >= held.ShowAt then
			held.ShowAt = now + 8
			Speech.Say(world, npc, "ArmsAim", now)
		end
	elseif use == "Shoot" then
		Fire.Shoot(world, npc, held, mark, now)
	elseif use == "Throw" then
		Fire.Throw(world, npc, held, mark, now)
	elseif use == "Launch" then
		Fire.Launch(world, npc, held, mark, now)
	elseif melee[use] then
		Fire.Swing(world, npc, held, mark, far, now)
	elseif use ~= "Place" then
		Fire.Gadget(world, npc, held, mark, now)
	end
	if held.Drop then
		held.Drop = false
		Arms.Drop(world, npc, nil)
	end
	return true
end

local function stand(world: World, npc: Npc, held: Kit, now: number)
	held.Prey = nil
	Fire.Raise(world, npc, held, false, now)
	world.Set(npc, "Look", 0)
	Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
end

local function hunt(world: World, npc: Npc, held: Kit, now: number): boolean
	local prey = held.Prey
	local range = config.HuntRange * (if held.Intent == "Hunt" then 2 else 1) * 1.5
	if
		not prey
		or not prey.Zombie
		or not prey.Body.Alive
		or prey.Rig.Model.Parent == nil
		or now >= npc.Until
		or Move.Distance(npc.Rig.Root.Position, prey.Rig.Root.Position) > range
	then
		stand(world, npc, held, now)
		return true
	end
	world.Set(npc, "Look", -prey.Id)
	if Arms.Fight(world, npc, Arms.Npc(prey), now) then
		return true
	end
	stand(world, npc, held, now)
	return false
end

local function chase(world: World, npc: Npc, held: Kit, prey: Npc, now: number)
	held.Prey = prey
	Brain.Enter(world, npc, "Hunt", "Chase", now, 30, nil)
	Speech.Say(world, npc, "ArmsHunt", now)
end

local function zombie(world: World, at: Vector3, range: number): Npc?
	local best: Npc?, gap = nil, range
	for _, other in world.Near(at, range, nearby) do
		if other.Zombie and other.Body.Alive then
			local distance = Move.Distance(other.Rig.Root.Position, at)
			if distance < gap then
				best, gap = other, distance
			end
		end
	end
	return best
end

local function protect(world: World, npc: Npc, held: Kit, now: number): boolean
	local ward = held.Ward
	local character = ward and ward.Character
	local root = character and character.PrimaryPart
	if not ward or not root then
		held.Intent, held.Ward = "", nil
		return false
	end
	for _, other in world.Near(root.Position, config.GuardRange, nearby) do
		local angry = other.AngryAt == ward and now < other.AngryUntil and other.Body.Conscious
		if other ~= npc and other.Zombie and other.Body.Alive then
			chase(world, npc, held, other, now)
			return true
		elseif other ~= npc and angry then
			local grudge = Fire.Hooks.Grudge
			if grudge then
				grudge(world, npc, other, now)
				Speech.Say(world, npc, "ArmsGuard", now)
			end
			return false
		end
	end
	if npc.State ~= "Follow" and Brain.Calm(npc) then
		npc.Follow, npc.FollowUntil = ward, held.Until
		Brain.Enter(world, npc, "Follow", "Follow", now, math.max(1, held.Until - now), nil)
	end
	return false
end

local function resent(world: World, npc: Npc, now: number)
	local npcs = world.Services.NpcService
	local provoke = Fire.Hooks.Provoke
	if not npcs.Grudge or not provoke then
		return
	end
	local player, amount = npcs:Grudge(npc.Rig.Model)
	local viewer = if player and amount >= config.Resent then viewerOf(world, player) else nil
	local near = viewer ~= nil and Move.Distance(viewer.Position, npc.Rig.Root.Position) <= config.ShowRange
	if viewer and near and (viewer.FightBack or viewer.Fighters) then
		provoke(world, npc, viewer.Player, now, true)
	end
end

local function flourish(world: World, npc: Npc, held: Kit, now: number)
	held.ShowAt = now + random:NextNumber(config.ShowEvery[1], config.ShowEvery[2])
	local at = npc.Rig.Root.Position
	for _, viewer in world.Viewers do
		if Move.Distance(viewer.Position, at) <= config.ShowRange then
			Move.Stop(npc)
			Move.Face(npc, viewer.Position)
			Fire.Show(world, npc, held, now)
			return
		end
	end
end

local function scan(world: World, npc: Npc, held: Kit, now: number): boolean
	local calm = Brain.Calm(npc)
	if hostile(held) and (calm or npc.State == "Panic" or npc.State == "Follow") then
		local range = config.HuntRange * (if held.Intent == "Hunt" then 2 else 1)
		local prey = zombie(world, npc.Rig.Root.Position, range)
		if prey then
			chase(world, npc, held, prey, now)
			return true
		end
	end
	if held.Intent == "Guard" then
		return protect(world, npc, held, now)
	end
	if not calm then
		return false
	end
	if hostile(held) and random:NextNumber() < 0.2 then
		resent(world, npc, now)
	end
	local showoff = held.Intent == "Show" or npc.Traits.Persona == "Showoff"
	if showoff and now >= held.ShowAt and held.Row.Use ~= "Treat" then
		flourish(world, npc, held, now)
	end
	return false
end

local function grab(world: World, npc: Npc, now: number): boolean
	local reach = reaching[npc]
	if reach then
		if now < reach.At then
			Move.Stop(npc)
			return true
		end
		reaching[npc] = nil
		Brain.Pose(world, npc, nil)
		local key = Gear.Take(reach.Item)
		if key and Arms.Give(world, npc, key, nil) then
			Speech.Say(world, npc, "ArmsTake", now)
		end
		return true
	end
	if now < (npc.Hits.ArmsLook or 0) or npc.Body.Limbs.RightArm.Severed or Body.Arms(npc.Body) == 0 then
		return false
	end
	local at = npc.Rig.Root.Position
	local item = Gear.Nearest(at, config.Grab)
	if not item then
		npc.Hits.ArmsLook = now + 1.5
		return false
	end
	local spot = item:GetPivot().Position
	if Move.Distance(at, spot) > config.GrabReach then
		Move.To(npc, spot, NpcConfig.JogSpeed, now)
		Brain.Pose(world, npc, nil)
		return true
	end
	Move.Stop(npc)
	Move.Face(npc, spot)
	reaching[npc] = { Item = item, At = now + 0.6 }
	Brain.Pose(world, npc, "Treat")
	return true
end

function Arms.Think(world: World, npc: Npc, now: number): boolean
	local held = kits[npc]
	if not held then
		local scared = npc.State == "Fight" or npc.State == "Brawl" or npc.State == "Panic"
		return scared and grab(world, npc, now)
	end
	held.Fell = false
	if held.Drop then
		held.Drop = false
		Arms.Drop(world, npc, nil)
		return false
	end
	if npc.State == "Fight" or npc.State == "Brawl" then
		return false
	end
	if held.Intent ~= "" and now >= held.Until then
		held.Intent, held.Ward = "", nil
	end
	if npc.State == "Hunt" then
		return hunt(world, npc, held, now)
	end
	if held.Raised then
		Fire.Raise(world, npc, held, false, now)
	end
	if now < held.ScanAt then
		return false
	end
	held.ScanAt = now + math.max(0.6, npc.Lod * 2)
	return scan(world, npc, held, now)
end

function Arms.Guard(world: World, npc: Npc, player: Player, now: number): boolean
	local held = kits[npc]
	if not held or not hostile(held) then
		return false
	end
	held.Intent, held.Ward, held.Until = "Guard", player, now + config.GuardSeconds
	npc.Follow, npc.FollowUntil = player, held.Until
	Brain.Enter(world, npc, "Follow", "Follow", now, config.GuardSeconds, nil)
	return true
end

function Arms.Engage(
	world: World,
	npc: Npc,
	other: Npc?,
	player: Player?,
	intent: string,
	now: number
): boolean
	local held = kits[npc]
	local hooks = Fire.Hooks
	if intent == "Guard" then
		return player ~= nil and Arms.Guard(world, npc, player, now)
	elseif intent == "Hunt" or intent == "Show" then
		if not held then
			return false
		end
		held.Intent, held.Until, held.ScanAt, held.ShowAt = intent, now + config.GuardSeconds, 0, 0
		return true
	elseif other then
		if other == npc or not other.Body.Alive then
			return false
		elseif other.Zombie then
			if not held or not hostile(held) then
				return false
			end
			chase(world, npc, held, other, now)
			return true
		end
		local grudge = hooks.Grudge
		if not grudge then
			return false
		end
		grudge(world, npc, other, now)
		if intent == "Duel" then
			grudge(world, other, npc, now)
		end
		return npc.Grudge == other
	elseif player then
		local viewer = viewerOf(world, player)
		local provoke = hooks.Provoke
		if not viewer or not provoke or not (viewer.FightBack or viewer.Fighters) then
			return false
		end
		provoke(world, npc, player, now, true)
		return npc.AngryAt == player
	end
	npc.Grudge, npc.AngryAt = nil, nil
	if held then
		held.Intent, held.Ward, held.Prey = "", nil, nil
	end
	if npc.State == "Fight" or npc.State == "Brawl" or npc.State == "Hunt" then
		Move.Stop(npc)
		Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
	end
	return true
end

function Arms.Receive(world: World, npc: Npc, player: Player, now: number): string
	local viewer = viewerOf(world, player)
	local tool = viewer and viewer.Tool
	if not tool then
		local item = Gear.Nearest(npc.Rig.Root.Position, config.GrabReach * 3)
		local key = if item then Gear.Take(item) else nil
		if not item or not key or not Arms.Give(world, npc, key, nil) then
			return "Shrug"
		end
		world.Act(npc, "Bow")
		Speech.Say(world, npc, "ArmsTake", now)
		return "ArmsTake"
	end
	local row = ArmsData.Row(tool.Key)
	local progress = world.Services.ProgressService
	if not row or row.Use == "Bare" or not progress or not progress:Owns(player, tool.Id) then
		return "Confused"
	end
	return if Arms.Give(world, npc, tool.Key, player) then "ArmsTake" else "Cant"
end

function Arms.Return(world: World, npc: Npc, player: Player): boolean
	local held = kits[npc]
	if not held or held.Given ~= player then
		return false
	end
	Arms.Give(world, npc, nil)
	return true
end

function Arms.Stats(): { [string]: number }
	local armed, active, now = 0, 0, os.clock()
	for _ in kits do
		armed += 1
	end
	for _, entry in slots do
		if entry.Until > now then
			active += 1
		end
	end
	local stats = Fire.Stats
	return {
		Armed = armed,
		Active = active,
		Shots = stats.Shots,
		Projectiles = stats.Projectiles,
		Blasts = stats.Blasts,
		Refused = stats.Refused,
		Loose = Gear.Count(),
	}
end

return Arms
