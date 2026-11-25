--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

local Hazards = {}
local flat = Vector3.new(1, 0, 1)

function Hazards.Remember(npc: Npc, position: Vector3, radius: number, seconds: number, now: number)
	local fears = npc.Fears
	for index = #fears, 1, -1 do
		local fear = fears[index]
		if fear.Until <= now then
			table.remove(fears, index)
		elseif ((fear.Position - position) * flat).Magnitude < fear.Radius then
			fear.Until = math.max(fear.Until, now + seconds)
			fear.Radius = math.max(fear.Radius, radius)
			return
		end
	end
	if #fears >= NpcConfig.FearSpots then
		table.remove(fears, 1)
	end
	table.insert(fears, { Position = position, Radius = radius, Until = now + seconds })
end

function Hazards.Incident(
	world: World,
	position: Vector3,
	radius: number?,
	seconds: number?,
	killed: boolean?
)
	local now = os.clock()
	local span = seconds or (if killed then NpcConfig.FearKilled else NpcConfig.FearHurt)
	local area = math.clamp(radius or 14, NpcConfig.FearRadius[1], NpcConfig.FearRadius[2])
	local sight = NpcConfig.FearSight
	for _, npc in world.Npcs do
		if npc.Body.Alive and npc.Body.Conscious and not npc.Zombie then
			local distance = ((npc.Rig.Root.Position - position) * flat).Magnitude
			if distance <= sight then
				Hazards.Remember(npc, position, area, span, now)
			end
		end
	end
end

function Hazards.Feared(npc: Npc, point: Vector3, now: number): boolean
	for _, fear in npc.Fears do
		if fear.Until > now and ((fear.Position - point) * flat).Magnitude < fear.Radius then
			return true
		end
	end
	return false
end

function Hazards.Inside(npc: Npc, now: number): Types.Fear?
	local at = npc.Rig.Root.Position
	for _, fear in npc.Fears do
		if fear.Until > now and ((fear.Position - at) * flat).Magnitude < fear.Radius then
			return fear
		end
	end
	return nil
end

function Hazards.Refresh(world: World)
	table.clear(world.Charges)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local charges = sandbox and sandbox:FindFirstChild("Charges")
	if not charges then
		return
	end
	for _, item in charges:GetChildren() do
		if item:IsA("BasePart") then
			table.insert(world.Charges, item.Position)
		elseif item:IsA("Model") then
			table.insert(world.Charges, item:GetPivot().Position)
		end
		if #world.Charges >= 24 then
			return
		end
	end
end

function Hazards.Charge(world: World, at: Vector3, range: number): Vector3?
	local best, gap = nil, range
	for _, position in world.Charges do
		local distance = ((position - at) * flat).Magnitude
		if distance < gap then
			best, gap = position, distance
		end
	end
	return best
end

return Hazards
