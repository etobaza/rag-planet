--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ballistics = require(ReplicatedStorage.Sandbox.Ballistics)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Charges = require(script.Parent.Parent.Charges)
local Projectiles = require(script.Parent.Parent.Projectiles)
local Shots = require(script.Parent.Parent.Shots)
local Types = require(script.Parent.Parent.Types)

type Live = Projectiles.Live

local Explosive = {}
local slope = math.cos(math.rad(35))

local function seat(result: RaycastResult): (CFrame, BasePart?)
	local normal = result.Normal
	local part = result.Instance
	local tangent = if math.abs(normal.Y) > 0.95
		then Vector3.xAxis
		else Vector3.new(0, 1, 0):Cross(normal).Unit
	local frame = CFrame.fromMatrix(result.Position + normal * 0.12, tangent, normal)
	return frame, if part:IsA("BasePart") then part else nil
end
Explosive.Seat = seat

local function ignoring(player: Player): { Instance }
	local list: { Instance } = {}
	if player.Character then
		table.insert(list, player.Character)
	end
	local sandbox = workspace:FindFirstChild("Sandbox")
	for _, name in { "Npcs", "Charges", "Zones" } do
		local folder = sandbox and sandbox:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	return list
end

local function floor(player: Player, at: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoring(player)
	return workspace:Raycast(at + Vector3.new(0, 2.5, 0), Vector3.new(0, -9, 0), params)
end

local function lay(
	context: Types.Context,
	player: Player,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	ahead: number
)
	local character = player.Character
	local root = character and character.PrimaryPart
	local base = if root then root.Position else origin
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local at = base + (if flat.Magnitude > 0.05 then flat.Unit else Vector3.zero) * ahead
	local hit = floor(player, at)
	if not hit or hit.Normal.Y < slope then
		return
	end
	local frame, part = seat(hit)
	Charges.Place(context, player, tool, frame, if part and not part.Anchored then part else nil, nil)
end

function Explosive.Fire(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	local power, _, alt = Combat.Unpack(charge)
	local player = fighter.Player
	local key = tool.Key
	if key == "C4" and alt then
		Charges.DetonateAll(context, player, tool)
		return
	elseif key == "Mine" then
		lay(context, player, tool, origin, direction, 4)
		return
	elseif key == "TNT" and alt then
		lay(context, player, tool, origin, direction, 1.5)
		return
	elseif alt then
		return
	end
	local limit = Combat.LaunchLimit(tool.Speed, tool.Lob, tool.Range, Ballistics.Fall(key))
	local velocity = direction * power * limit
	local started = os.clock()
	Projectiles.Launch(context, player, tool, origin, velocity, {
		Land = function(landing: Types.Context, _shot: Live, result: RaycastResult): boolean
			local frame, part = seat(result)
			local host = if part and (key ~= "TNT" or not part.Anchored) then part else nil
			local fuse = if key == "Fireworks" then tool.Fuse else tool.Fuse - (os.clock() - started)
			Charges.Place(landing, player, tool, frame, host, fuse)
			return false
		end,
		Expire = function(expiring: Types.Context, shot: Live)
			Charges.Blast(expiring, shot.Position, tool, player)
		end,
	})
	Shots.Relay(player, tool, origin, velocity)
end

return Explosive
