--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Packets = require(ReplicatedStorage.Packets)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Hits = require(script.Parent.Parent.Hits)
local Types = require(script.Parent.Parent.Types)

local Hand = {}

local shoveReach, shoveSpeed, shoveLift, shoveCooldown, dummyMass = 12, 24, 0.28, 0.4, 14
local tearCooldown, slamCooldown = 0.5, 1.5
local tearKey, slamKey = 0, -1
local slamRadius, slamPower, slamReach = 90, 70, 16

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function direction(raw: Vector3, origin: BasePart): Vector3
	local flat = Vector3.new(raw.X, 0, raw.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(origin.CFrame.LookVector.X, 0, origin.CFrame.LookVector.Z)
	end
	return (flat.Unit + Vector3.yAxis * shoveLift).Unit
end

local function shoveProp(
	context: Types.Context,
	player: Player,
	part: BasePart,
	point: Vector3,
	push: Vector3
)
	local vehicles = context.Services.VehicleService
	local woken = vehicles:Wake(part, player)
	if not part:IsDescendantOf(workspace) or not part:CanSetNetworkOwnership() then
		return
	end
	local impulse = push * shoveSpeed * math.min(part.AssemblyMass, dummyMass)
	local owner = part:GetNetworkOwner()
	if owner == nil then
		part:ApplyImpulseAtPosition(impulse, point)
	elseif (owner ~= player or woken) and vehicles:Find(part) then
		Packets.VehiclePush:FireClient(owner, part, impulse, part.CFrame:PointToObjectSpace(point))
	elseif owner ~= player then
		Packets.SandboxPush:FireClient(owner, part, impulse)
	end
end

function Hand.Hit(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	part: BasePart,
	point: Vector3,
	raw: Vector3
)
	local player = fighter.Player
	local origin = rootOf(player)
	local now = os.clock()
	if
		not origin
		or fighter.Grabbed
		or fighter.GrabbedPart
		or now - (fighter.Used[tool.Id] or 0) < shoveCooldown * 0.7
	then
		return
	end
	if (origin.Position - point).Magnitude > shoveReach + Sandbox.ReachSlack + part.Size.Magnitude then
		return
	end
	fighter.Used[tool.Id] = now
	local push = direction(raw, origin)
	local services = context.Services
	local npcs = services.NpcService
	local model = npcs:Find(part)
	if model then
		npcs:Ragdoll(model)
		npcs:Hit(
			part,
			Body.Blunt,
			0,
			point,
			push * shoveSpeed / Sandbox.ImpulseScale,
			player,
			part:GetNetworkOwner() == player
		)
		services.FxService:Emit(Wire.Thud, point, -push, 2, player)
		return
	end
	local victim = Hits.Victim(part)
	if victim then
		Hits.Player(
			context,
			victim,
			part,
			Body.Blunt,
			0,
			point,
			push * shoveSpeed / Sandbox.ImpulseScale,
			player
		)
		return
	end
	shoveProp(context, player, part, point, push)
end

function Hand.Tear(context: Types.Context, player: Player, part: Instance)
	local fighter = context.Fighters[player]
	if not fighter or typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		return
	end
	local model = fighter.Grabbed
	local now = os.clock()
	if not model or not part:IsDescendantOf(model) or now - (fighter.Used[tearKey] or 0) < tearCooldown then
		return
	end
	local limb = Body.Parts[part.Name]
	local rootName = limb and Body.Roots[limb]
	local npcs = context.Services.NpcService
	local body = npcs:Body(model)
	local joint = rootName and model:FindFirstChild(rootName)
	if not limb or not body or not joint or not joint:IsA("BasePart") or joint:GetAttribute("Severed") then
		return
	end
	local state = body.Limbs[limb]
	if not state or state.Severed then
		return
	end
	fighter.Used[tearKey] = now
	local scale = if limb == "Head" then 1.6 else 1
	local torso = model:FindFirstChild("UpperTorso")
	local away = if torso and torso:IsA("BasePart") then joint.Position - torso.Position else Vector3.yAxis
	local outward = if away.Magnitude > 0.01 then away.Unit else Vector3.yAxis
	npcs:Hit(joint, Body.Sharp, (state.Health + 1) / scale, joint.Position, outward, player, true)
	if state.Severed then
		context.Services.ProgressService:Stunt(player, "ShakeRip", 1)
	end
end

function Hand.Slam(context: Types.Context, fighter: Types.Fighter, origin: BasePart, point: Vector3)
	local now = os.clock()
	local player = fighter.Player
	if player:GetAttribute("Walking") ~= true or (origin.Position - point).Magnitude > slamReach then
		return
	end
	if now - (fighter.Used[slamKey] or 0) < slamCooldown then
		return
	end
	fighter.Used[slamKey] = now
	local npcs = context.Services.NpcService
	if npcs.Shockwave then
		npcs:Shockwave(point, slamRadius, slamPower, player)
	end
end

return Hand
