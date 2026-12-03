--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Lab = {}
local config = Config.Lab
local modes = Gadgets.Lab
local barrelColor = Color3.fromRGB(176, 42, 32)
local barrelPhysics = PhysicalProperties.new(1.2, 0.5, 0.2)

local function notice(player: Player, code: number)
	Packets.SandboxNotice:FireClient(player, code, 0)
end

local function target(context: Context, item: Instance?, point: Vector3): Model?
	local npcs = context.Services.NpcService
	local model = if item then npcs:Find(item) else nil
	if model then
		return model
	end
	local best, bestDistance = nil, 6
	for _, other in Query.Bodies(context) do
		local torso = Query.Torso(context, other)
		local distance = if torso then (torso.Position - point).Magnitude else math.huge
		if distance < bestDistance then
			best, bestDistance = other, distance
		end
	end
	return best
end

local function crowded(player: Player): boolean
	local root = Query.Root(player)
	if not root then
		return false
	end
	for _, other in Players:GetPlayers() do
		local theirs = Query.Root(other)
		if other ~= player and theirs and (theirs.Position - root.Position).Magnitude < config.Alone then
			return true
		end
	end
	return false
end

local function explode(context: Context, barrel: Types.Barrel)
	local index = table.find(context.Barrels, barrel)
	if not index then
		return
	end
	table.remove(context.Barrels, index)
	local center = barrel.Part.Position
	barrel.Part:Destroy()
	local combat = context.Services.CombatService
	local by = if barrel.Owner.Parent then barrel.Owner else nil
	task.defer(function()
		combat.Hits.Explode(
			combat:Context(),
			center,
			config.BarrelRadius,
			Body.Blast,
			config.BarrelDamage,
			config.BarrelFling * 40,
			by,
			config.BarrelFling
		)
	end)
end

local function barrel(context: Context, player: Player, point: Vector3)
	if #context.Barrels >= config.BarrelLimit then
		local oldest = table.remove(context.Barrels, 1)
		if oldest then
			oldest.Part:Destroy()
		end
	end
	local part = Query.Part(context, "Barrel", Vector3.new(3.6, 2.8, 2.8), barrelColor, Enum.Material.Metal)
	part.Shape = Enum.PartType.Cylinder
	part.Anchored = false
	part.CanCollide = true
	part.CanQuery = true
	part.CustomPhysicalProperties = barrelPhysics
	part.CFrame = CFrame.new(point + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	part:SetAttribute("Gadget", "Barrel")
	part:SetAttribute("Health", config.BarrelHealth)
	part.Parent = context.Folder
	local record: Types.Barrel =
		{ Part = part, Owner = player, Last = Vector3.zero, Armed = os.clock() + 0.5 }
	table.insert(context.Barrels, record)
	part:GetAttributeChangedSignal("Health"):Connect(function()
		local health = part:GetAttribute("Health")
		if type(health) == "number" and health <= 0 then
			explode(context, record)
		end
	end)
end

local function spawn(context: Context, player: Player, point: Vector3, park: boolean)
	local npcs = context.Services.NpcService
	local city = context.Services.CityFolkService
	if npcs:Count() + config.Ring > Sandbox.NpcLimit then
		notice(player, Gadgets.Notices.WorldFull)
		return
	end
	local placed = false
	for _, spot in Fields.Ring(point, config.Ring, config.RingRadius, math.random() * math.pi * 2) do
		if park then
			npcs:Spawn(spot, player)
		else
			local ground = city:Ground(spot)
			placed = (ground ~= nil and city:Summon(ground, player) ~= nil) or placed
		end
	end
	if not park and not placed then
		notice(player, Gadgets.Notices.NoGround)
	end
end

local function launch(context: Context, player: Player, model: Model, root: BasePart)
	local torso = Query.Torso(context, model)
	if not torso then
		return
	end
	local away = torso.Position - root.Position
	local flat = Vector3.new(away.X, 0, away.Z)
	local heading = if flat.Magnitude > 0.1 then flat.Unit else root.CFrame.LookVector
	local impulse = (heading + Vector3.new(0, config.LaunchUp, 0)).Unit * config.Launch * 40
	context.Services.NpcService:Hit(torso, Body.Blunt, 0, torso.Position, impulse, player)
	context.Fx(Gadgets.Fx.Launch, model, torso.Position, impulse.Unit, nil)
end

function Lab.Click(context: Context, player: Player, mode: number, item: Instance?, point: Vector3)
	local root = Query.Root(player)
	local park = Site.Inside(point, 40)
	if
		not root
		or (point - root.Position).Magnitude > config.Reach
		or (mode == modes.Barrel and not park)
	then
		return
	end
	local wait = if mode == modes.Spawn then config.Spawn else config.Click
	if not Query.Timer(context, player, "Lab", wait) then
		return
	end
	local npcs = context.Services.NpcService
	if mode == modes.Spawn then
		spawn(context, player, point, park)
	elseif mode == modes.Explode then
		local combat = context.Services.CombatService
		combat.Hits.Explode(
			combat:Context(),
			point,
			config.ExplodeRadius,
			Body.Blast,
			config.ExplodeDamage,
			config.ExplodeFling * 40,
			player
		)
	elseif mode == modes.Barrel then
		barrel(context, player, point)
	else
		local model = target(context, item, point)
		if not model then
			return
		end
		if mode == modes.Launch then
			launch(context, player, model, root)
		elseif mode == modes.Heal then
			npcs:Treat(model, "Revive", nil, player)
		elseif mode == modes.Delete then
			if npcs:Despawn(model, player, crowded(player)) then
				context.Fx(Gadgets.Fx.Pop, nil, point, Vector3.zero, nil)
			else
				notice(player, Gadgets.Notices.NotYours)
			end
		end
	end
end

function Lab.Step(context: Context, _dt: number, now: number)
	for index = #context.Barrels, 1, -1 do
		local item = context.Barrels[index]
		local part = item.Part
		if not part.Parent then
			table.remove(context.Barrels, index)
			continue
		end
		local velocity = part.AssemblyLinearVelocity
		local change = (velocity - item.Last).Magnitude
		item.Last = velocity
		if now >= item.Armed and change > config.BarrelImpact then
			explode(context, item)
		end
	end
end

function Lab.Left(context: Context, player: Player)
	for index = #context.Barrels, 1, -1 do
		local item = context.Barrels[index]
		if item.Owner == player then
			table.remove(context.Barrels, index)
			item.Part:Destroy()
		end
	end
end

function Lab.Clear(context: Context)
	for _, item in context.Barrels do
		item.Part:Destroy()
	end
	table.clear(context.Barrels)
end

return Lab
