--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Hits = require(script.Hits)
local Projectiles = require(script.Projectiles)
local ToolModels = require(script.ToolModels)
local Types = require(script.Types)
local Vitals = require(script.Vitals)

type Fighter = Types.Fighter

local CombatService = {
	Name = "CombatService",
	Actions = Sandbox.Actions,
	Fired = Signal.new(),
}
local context: Types.Context = { Services = {}, Fighters = {} }
local fighters = context.Fighters
local reviving = false
local connections: { any } = {}
local limits: { [string]: typeof(RateLimit.new(1, 1)) } = {
	Equip = RateLimit.new(12, 1),
	Loadout = RateLimit.new(20, 1),
	Fire = RateLimit.new(30, 1),
	Hit = RateLimit.new(60, 1),
	Grab = RateLimit.new(6, 1),
	Action = RateLimit.new(6, 1),
	Tear = RateLimit.new(3, 1),
	Aim = RateLimit.new(15, 1),
	Spawn = RateLimit.new(2, 1),
	Revive = RateLimit.new(1, 3),
}
local handlers: { [string]: any } = {
	Held = require(script.Held),
	Hand = require(script.Families.Hand),
	Melee = require(script.Families.Melee),
	Gun = require(script.Families.Gun),
	Throw = require(script.Families.Throw),
	Launcher = require(script.Families.Launcher),
	Explosive = require(script.Families.Explosive),
	Beam = require(script.Families.Beam),
	Gadget = require(script.Families.Gadget),
	Medic = require(script.Families.Medic),
}

local function root(player: Player): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function finite(value: Vector3): boolean
	return value == value and value.Magnitude < 1e7
end

local function ready(fighter: Fighter, tool: Tools.Tool): boolean
	local now = os.clock()
	local last = fighter.Used[tool.Id] or 0
	if now - last < tool.Cooldown * 0.7 then
		return false
	end
	fighter.Used[tool.Id] = now
	return true
end

local function equipped(player: Player, id: number): (Fighter?, Tools.Tool?)
	local fighter = fighters[player]
	local tool = fighter and fighter.Tool
	if not fighter or not tool or tool.Id ~= id then
		return nil, nil
	end
	return fighter, tool
end

local function bind(player: Player, character: Model)
	local fighter = fighters[player]
	if not fighter then
		return
	end
	fighter.Rig = Ragdoll.Build(character)
	Vitals.Bind(player, character)
	fighter.Grabbed, fighter.GrabbedPart, fighter.Held = nil, nil, nil
	character:SetAttribute("Tool", 0)
	local equippedTool = fighter.Tool
	if equippedTool then
		character:SetAttribute("Tool", equippedTool.Id)
	end
	task.defer(function()
		if player.Character == character and fighters[player] == fighter then
			handlers.Held.Attach(context, fighter)
		end
	end)
end

local function joined(player: Player)
	local loadout = {}
	for index, key in Tools.Starter do
		loadout[index] = Tools.ByKey[key].Id
	end
	local progress = context.Services.ProgressService
	if progress then
		loadout = progress:Loadout(player)
	end
	fighters[player] = {
		Player = player,
		Loadout = loadout,
		Slot = 0,
		Tool = nil,
		Used = {},
		Rig = nil,
		Grabbed = nil,
		GrabbedPart = nil,
		Held = nil,
		RagdollUntil = 0,
	}
	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character)
			bind(player, character)
		end)
	)
	if player.Character then
		bind(player, player.Character)
	end
end

local function left(player: Player)
	local fighter = fighters[player]
	if fighter and fighter.Grabbed then
		context.Services.NpcService:Release(fighter.Grabbed, player)
	end
	fighters[player] = nil
	Vitals.Release(player)
	for _, limit in limits do
		limit:Remove(player)
	end
end

local function equip(player: Player, slot: number)
	if not limits.Equip:Allow(player) or typeof(slot) ~= "number" or slot % 1 ~= 0 then
		return
	end
	local fighter = fighters[player]
	if not fighter or slot < 0 or slot > Tools.Slots then
		return
	end
	local id = if slot == 0 then 0 else fighter.Loadout[slot] or 0
	fighter.Slot = slot
	fighter.Tool = Tools.Get(id)
	local character = player.Character
	if character then
		character:SetAttribute("Tool", id)
	end
	local held = handlers.Held
	if held then
		held.Attach(context, fighter)
	end
end

local function setLoadout(player: Player, slot: number, id: number)
	if not limits.Loadout:Allow(player) or typeof(slot) ~= "number" or typeof(id) ~= "number" then
		return
	end
	local fighter = fighters[player]
	local clearing = id == 0 and slot > 1
	if not fighter or slot % 1 ~= 0 or slot < 1 or slot > Tools.Slots or not (clearing or Tools.Get(id)) then
		return
	end
	local progress = context.Services.ProgressService
	if progress and not clearing and not progress:Owns(player, id) then
		return
	end
	fighter.Loadout[slot] = id
	if progress then
		progress:SaveSlot(player, slot, id)
	end
	if fighter.Slot == slot then
		equip(player, slot)
	end
end

local function acted(player: Player)
	local character = player.Character
	if character then
		local count = character:GetAttribute("Act")
		character:SetAttribute("Act", ((if type(count) == "number" then count else 0) + 1) % 256)
	end
end

local function aimed(player: Player, pitch: number, yaw: number)
	if not limits.Aim:Allow(player) or typeof(pitch) ~= "number" or typeof(yaw) ~= "number" then
		return
	end
	if pitch % 1 ~= 0 or yaw % 1 ~= 0 or math.abs(pitch) > 89 or math.abs(yaw) > 90 then
		return
	end
	local character = player.Character
	if character and fighters[player] then
		character:SetAttribute("Aim", Vector2.new(pitch, yaw * 2))
	end
end

local function hit(player: Player, id: number, part: Instance, point: Vector3, direction: Vector3)
	if not limits.Hit:Allow(player) or typeof(id) ~= "number" or typeof(point) ~= "Vector3" then
		return
	end
	if typeof(direction) ~= "Vector3" or typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		return
	end
	local fighter, tool = equipped(player, id)
	local origin = root(player)
	if not fighter or not tool or not origin or not finite(point) or direction.Magnitude < 0.01 then
		return
	end
	if (origin.Position - point).Magnitude > tool.Range + Sandbox.ReachSlack + part.Size.Magnitude then
		return
	end
	if tool.Family == "Hand" or tool.Family == "Medic" then
		acted(player)
	end
	local custom = handlers[tool.Family]
	if custom and custom.Hit then
		custom.Hit(context, fighter, tool, part, point, direction.Unit)
		return
	end
	if not ready(fighter, tool) and tool.Pellets <= 1 then
		return
	end
	Hits.Apply(context, part, tool.Kind, tool.Damage, point, direction.Unit, tool.Impulse, player, true, tool)
end

local function fire(player: Player, id: number, origin: Vector3, direction: Vector3, charge: number)
	if not limits.Fire:Allow(player) or typeof(id) ~= "number" or typeof(origin) ~= "Vector3" then
		return
	end
	if typeof(direction) ~= "Vector3" or typeof(charge) ~= "number" or charge ~= charge then
		return
	end
	local fighter, tool = equipped(player, id)
	local body = root(player)
	if not fighter or not tool or not body or not finite(origin) or direction.Magnitude < 0.01 then
		return
	end
	if (body.Position - origin).Magnitude > 12 or not ready(fighter, tool) then
		return
	end
	local power = math.clamp(charge, 0, 1)
	acted(player)
	CombatService.Fired:Fire(player, tool, origin, direction.Unit)
	local street = context.Services.StreetPropService
	if street and (tool.Family == "Gun" or tool.Family == "Melee") then
		street:Shot(player, origin, direction.Unit, tool)
	end
	local custom = handlers[tool.Family]
	if custom and custom.Fire then
		custom.Fire(context, fighter, tool, origin, direction.Unit, power)
		return
	end
	if tool.Speed <= 0 then
		return
	end
	local velocity = direction.Unit * tool.Speed * (0.55 + 0.45 * power)
	Projectiles.Launch(context, player, tool, origin, velocity)
	local shooter = player.Character
	if shooter then
		for _, other in Players:GetPlayers() do
			if other ~= player then
				Packets.SandboxShot:FireClient(
					other,
					tool.Id,
					shooter,
					origin,
					velocity,
					workspace:GetServerTimeNow()
				)
			end
		end
	end
end

local function grabbable(part: BasePart): boolean
	if part.Anchored or not part:IsDescendantOf(workspace) then
		return false
	end
	local sandbox = workspace:FindFirstChild("Sandbox")
	return sandbox ~= nil and part:IsDescendantOf(sandbox)
end

local function grab(player: Player, part: Instance, point: Vector3): boolean
	if not limits.Grab:Allow(player) or typeof(part) ~= "Instance" or typeof(point) ~= "Vector3" then
		return false
	end
	local fighter = fighters[player]
	local origin = root(player)
	if not fighter or not origin or not part:IsA("BasePart") or not grabbable(part) then
		return false
	end
	if (origin.Position - part.Position).Magnitude > Sandbox.GrabReach + Sandbox.ReachSlack then
		return false
	end
	if fighter.Grabbed then
		context.Services.NpcService:Release(fighter.Grabbed, player)
		fighter.Grabbed = nil
	end
	local npcModel = context.Services.NpcService:Find(part)
	if npcModel then
		if not context.Services.NpcService:Grab(npcModel, player) then
			return false
		end
		context.Services.ProgressService:Grabbed(player, npcModel)
		fighter.Grabbed = npcModel
	else
		pcall(part.SetNetworkOwner, part, player)
	end
	fighter.GrabbedPart = part
	return true
end

local function release(player: Player, velocity: Vector3)
	if not limits.Grab:Allow(player) or typeof(velocity) ~= "Vector3" then
		return
	end
	local fighter = fighters[player]
	if not fighter then
		return
	end
	local model = fighter.Grabbed
	local part = fighter.GrabbedPart
	fighter.Grabbed, fighter.GrabbedPart = nil, nil
	if model then
		context.Services.NpcService:Release(model, player)
		context.Services.ProgressService:Thrown(player, model)
	elseif part and part.Parent then
		task.delay(Sandbox.OwnershipSeconds, function()
			if part.Parent and not part.Anchored then
				pcall(part.SetNetworkOwnershipAuto, part)
			end
		end)
	end
end

local function reviveAll(player: Player)
	if reviving or not context.Services.PlaygroundService:Reset(player) then
		return
	end
	reviving = true
	local npcs = context.Services.NpcService
	local ok, reason = xpcall(npcs.ReviveAll, debug.traceback, npcs, player)
	reviving = false
	if not ok then
		error(reason)
	end
	context.Services.FxService:Reset()
end

local function spawnDummy(player: Player, origin: BasePart, point: Vector3)
	if not limits.Spawn:Allow(player) or player:GetAttribute("Walking") ~= true then
		return
	end
	local notices = Gadgets.Notices
	if (point - origin.Position).Magnitude >= 90 then
		Packets.SandboxNotice:FireClient(player, notices.TooFar, 0)
		return
	end
	local services = context.Services
	local spawned: Model? = nil
	if Site.Inside(point, -6) then
		spawned = services.NpcService:Spawn(point, player)
	else
		local spot = services.CityFolkService:Ground(point)
		if not spot then
			Packets.SandboxNotice:FireClient(player, notices.NoGround, 0)
			return
		end
		spawned = services.CityFolkService:Summon(spot, player)
	end
	if not spawned then
		Packets.SandboxNotice:FireClient(player, notices.WorldFull, 0)
	end
end

local function action(player: Player, id: number, point: Vector3)
	if not limits.Action:Allow(player) or typeof(id) ~= "number" or typeof(point) ~= "Vector3" then
		return
	end
	local fighter = fighters[player]
	local origin = root(player)
	if not fighter or not origin or not finite(point) then
		return
	end
	local actions = CombatService.Actions
	local npcs = context.Services.NpcService
	if id == actions.Ragdoll then
		CombatService:Topple(player, math.huge)
	elseif id == actions.GetUp then
		CombatService:Topple(player, 0)
	elseif id == actions.Revive then
		if limits.Revive:Allow(player) and player:GetAttribute("Walking") == true then
			reviveAll(player)
		end
	elseif id == actions.Spawn then
		spawnDummy(player, origin, point)
	elseif id == actions.Clear then
		npcs:Clear(player)
	elseif id == actions.Home then
		local character = player.Character
		if
			character
			and player:GetAttribute("Walking")
			and character:GetAttribute("RocketRiding") ~= true
			and character:GetAttribute("ElevatorRiding") ~= true
		then
			context.Services.VehicleService:Eject(player)
			CombatService:Topple(player, 0)
			character:PivotTo(Site.Spawn())
		end
	elseif id == actions.Slam then
		handlers.Hand.Slam(context, fighter, origin, point)
	end
end

local function tear(player: Player, part: Instance)
	if limits.Tear:Allow(player) then
		handlers.Hand.Tear(context, player, part)
	end
end

function CombatService.Land(
	_self: any,
	player: Player,
	part: BasePart,
	point: Vector3,
	direction: Vector3,
	count: number
)
	local fighter = fighters[player]
	local tool = fighter and fighter.Tool
	if tool then
		for _ = 1, math.min(count, tool.Pellets) do
			hit(player, tool.Id, part, point, direction)
		end
	end
end

function CombatService.Topple(_self: any, player: Player, seconds: number)
	local fighter = fighters[player]
	local rig = fighter and fighter.Rig
	if
		not fighter
		or not rig
		or not rig.Model.Parent
		or rig.Model:GetAttribute("RocketRiding") == true
		or rig.Model:GetAttribute("ElevatorRiding") == true
	then
		return
	end
	local on = seconds > 0 and player:GetAttribute("Walking") == true
	fighter.RagdollUntil = if on then os.clock() + seconds else 0
	Ragdoll.Set(rig, on)
	rig.Model:SetAttribute("Ragdoll", on)
end

function CombatService.Register(_self: any, family: string, handler: any)
	handlers[family] = handler
end

function CombatService.Intercept(_self: any, player: Player, point: Vector3): boolean
	return Projectiles.Intercept(context, player, point)
end

function CombatService.Fighter(_self: any, player: Player): Fighter?
	return fighters[player]
end

function CombatService.Context(_self: any): Types.Context
	return context
end

function CombatService.Init(_self: any, registry: { [string]: any })
	context.Services = registry
end

function CombatService.Start(_self: any)
	ToolModels.Preload(function(key: string)
		for _, fighter in fighters do
			if fighter.Tool and fighter.Tool.Key == key then
				handlers.Held.Attach(context, fighter)
			end
		end
	end)
	table.insert(connections, Players.PlayerAdded:Connect(joined))
	table.insert(connections, Players.PlayerRemoving:Connect(left))
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	local progress = context.Services.ProgressService
	if progress then
		table.insert(
			connections,
			progress.LoadoutChanged:Connect(function(player: Player, loadout: { number })
				local fighter = fighters[player]
				if fighter then
					fighter.Loadout = loadout
					local current = if fighter.Tool then fighter.Tool.Id else 0
					if fighter.Slot > 0 and current ~= (loadout[fighter.Slot] or 0) then
						equip(player, fighter.Slot)
					end
				end
			end)
		)
	end
	table.insert(connections, Packets.ToolEquip.OnServerEvent:Connect(equip))
	table.insert(connections, Packets.ToolLoadout.OnServerEvent:Connect(setLoadout))
	table.insert(connections, Packets.ToolHit.OnServerEvent:Connect(hit))
	table.insert(connections, Packets.ToolFire.OnServerEvent:Connect(fire))
	table.insert(connections, Packets.AvatarAim.OnServerEvent:Connect(aimed))
	table.insert(connections, Packets.GrabEnd.OnServerEvent:Connect(release))
	table.insert(connections, Packets.SandboxAction.OnServerEvent:Connect(action))
	table.insert(connections, Packets.HandTear.OnServerEvent:Connect(tear))
	Packets.GrabStart.OnServerInvoke = grab
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			Projectiles.Step(context, math.min(dt, 0.1))
			local now = os.clock()
			Vitals.Step(now)
			for player, fighter in fighters do
				if fighter.RagdollUntil > 0 and now >= fighter.RagdollUntil then
					CombatService:Topple(player, 0)
				end
			end
		end)
	)
end

function CombatService.Destroy(_self: any)
	Packets.GrabStart.OnServerInvoke = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	Projectiles.Clear()
	Vitals.Clear()
	table.clear(fighters)
end

CombatService.Hits = Hits
CombatService.Projectiles = Projectiles
CombatService.Charges = require(script.Charges)
CombatService.Shots = require(script.Shots)
CombatService.Throw = require(script.Families.Throw)
CombatService.Explosive = require(script.Families.Explosive)

return CombatService
