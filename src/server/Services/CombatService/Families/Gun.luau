--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Charges = require(script.Parent.Parent.Charges)
local Hits = require(script.Parent.Parent.Hits)
local Types = require(script.Parent.Parent.Types)

type Shot = {
	Tool: number,
	At: number,
	Origin: Vector3,
	Direction: Vector3,
	Aim: boolean,
	Left: number,
	Used: number,
}

local Gun = {}
local history = 6
local shots: { [Types.Fighter]: { Shot } } = setmetatable({} :: any, { __mode = "k" })
local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Exclude
walls.IgnoreWater = true
local thick = RaycastParams.new()
thick.FilterType = Enum.RaycastFilterType.Include
local filteredAt = -math.huge

local function refresh()
	local now = os.clock()
	if now - filteredAt < 1 then
		return
	end
	filteredAt = now
	local list: { Instance } = {}
	local sandbox = workspace:FindFirstChild("Sandbox")
	if sandbox then
		for _, name in { "Npcs", "Charges" } do
			local folder = sandbox:FindFirstChild(name)
			if folder then
				table.insert(list, folder)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	walls.FilterDescendantsInstances = list
end

local function matching(fighter: Types.Fighter, tool: Tools.Tool, point: Vector3, size: number): Shot?
	local list = shots[fighter]
	if not list then
		return nil
	end
	local now = os.clock()
	local late = 1 + math.min(fighter.Player:GetNetworkPing() * 2, 0.6)
	for index = #list, 1, -1 do
		local shot = list[index]
		local offset = point - shot.Origin
		local along = offset:Dot(shot.Direction)
		if shot.Tool == tool.Id and shot.Left > 0 and now - shot.At <= late and along > -2 then
			local spread = tool.Spread * (if shot.Aim then 0.45 else 1) + 0.03
			local off = (offset - shot.Direction * along).Magnitude
			if along <= tool.Range + 4 and off <= 2 + along * spread + size * 0.5 then
				return shot
			end
		end
	end
	return nil
end

local function cost(material: Enum.Material): number
	return Combat.Materials[material.Name] or 20
end

local function clear(shot: Shot, tool: Tools.Tool, part: BasePart, point: Vector3): boolean
	refresh()
	local offset = point - shot.Origin
	local hit = workspace:Raycast(shot.Origin, offset, walls)
	if not hit or hit.Instance == part or (hit.Position - point).Magnitude < 0.6 then
		return true
	end
	thick.FilterDescendantsInstances = { hit.Instance }
	local direction = offset.Unit
	local exit =
		workspace:Raycast(hit.Position + direction * Combat.WallLimit, -direction * Combat.WallLimit, thick)
	if not exit then
		return false
	end
	local depth = Combat.WallLimit - exit.Distance
	return depth <= Combat.WallLimit and depth * cost(hit.Material) <= tool.Pierce
end

function Gun.Fire(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	local _, _, aiming = Combat.Unpack(charge)
	local list = shots[fighter]
	if not list then
		list = {}
		shots[fighter] = list
	end
	if #list >= history then
		table.remove(list, 1)
	end
	table.insert(list, {
		Tool = tool.Id,
		At = os.clock(),
		Origin = origin,
		Direction = direction,
		Aim = aiming,
		Left = tool.Pellets * Combat.Pierced(tool.Pierce) + 2,
		Used = 0,
	})
	context.Services.FxService:Emit(Wire.Shot, origin, direction, tool.Id, fighter.Player)
end

function Gun.Hit(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	part: BasePart,
	point: Vector3,
	direction: Vector3
)
	debug.profilebegin("Sandbox Gun Hit")
	local shot = matching(fighter, tool, point, part.Size.Magnitude)
	if not shot or not clear(shot, tool, part, point) then
		debug.profileend()
		return
	end
	shot.Left -= 1
	shot.Used += 1
	if Charges.Hit(context, part) then
		debug.profileend()
		return
	end
	local distance = (point - shot.Origin).Magnitude
	local amount = tool.Damage * math.max(0.4, 1 - 0.15 * math.max(0, shot.Used - tool.Pellets))
	local kind = tool.Kind
	local limb = Body.Parts[part.Name]
	if tool.Shred > 0 and limb and limb ~= "Torso" and limb ~= "Head" and distance < 12 + 10 * tool.Shred then
		amount *= 1 + 0.5 * tool.Shred
		kind = Body.Sharp
	end
	local impulse = tool.Impulse
	if tool.Pellets > 1 and Hits.Victim(part) and distance > 12 then
		impulse *= 0.3
	end
	if context.Services.NpcService:Find(part) then
		impulse *= Sandbox.BulletForce[context.Services.ProgressService:Setting(fighter.Player, "BulletForce") :: number]
	end
	Hits.Apply(context, part, kind, amount, point, direction, impulse, fighter.Player, true, tool)
	debug.profileend()
end

return Gun
