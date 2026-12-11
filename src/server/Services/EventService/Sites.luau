--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Cruising = require(ReplicatedStorage.Utils.Cruising)
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Events = require(ReplicatedStorage.Config.Events)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Street = require(ReplicatedStorage.Sandbox.Street)
local Types = require(script.Parent.Types)

export type Spot = { Position: Vector3, Look: Vector3 }
export type Place = { Center: Vector3, Heading: number }

local Sites = {}

function Sites.Gap(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function Sites.Where(context: Types.Context, player: Player): Spot?
	local root = rootOf(player)
	if player:GetAttribute("Walking") == true then
		return if root then { Position = root.Position, Look = root.CFrame.LookVector } else nil
	end
	local position, velocity = context.Services.FlightService:Where(player)
	return if position then { Position = position, Look = velocity } else nil
end

local function park(spot: Spot): Place
	local position, look = spot.Position, spot.Look
	return {
		Center = EventPlan.Clamp(Vector3.new(position.X, Site.Floor, position.Z), 60),
		Heading = math.atan2(look.X, look.Z),
	}
end

local function place(spot: Spot): Place?
	if Site.Inside(spot.Position, Events.Fence) then
		return park(spot)
	end
	local center, heading = Street.Snap(spot.Position, spot.Look)
	return if center then { Center = center, Heading = heading } else nil
end

local function crowd(spots: { Spot }, reach: number): Spot
	local best, most = spots[1], 0
	for _, spot in spots do
		local count = 0
		for _, other in spots do
			if Sites.Gap(spot.Position, other.Position) <= reach then
				count += 1
			end
		end
		if count > most then
			best, most = spot, count
		end
	end
	return best
end

function Sites.Plan(context: Types.Context, owner: Player, radius: number): { Place }
	local reach = math.max(Events.Merge, radius * 2)
	local home: Spot = Sites.Where(context, owner) or { Position = Site.Center, Look = Vector3.zAxis }
	local places = { place(home) or park(home) }
	local spots: { Spot } = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if
			root
			and player ~= owner
			and player:GetAttribute("Walking") == true
			and not Cruising(player, root)
		then
			table.insert(spots, { Position = root.Position, Look = root.CFrame.LookVector })
		end
	end
	local center = places[1].Center
	while true do
		for index = #spots, 1, -1 do
			if Sites.Gap(spots[index].Position, center) <= reach then
				table.remove(spots, index)
			end
		end
		if #spots == 0 or #places >= Events.Sites then
			return places
		end
		local spot = crowd(spots, reach)
		local found = place(spot)
		if found then
			table.insert(places, found)
		end
		table.remove(spots, table.find(spots, spot))
		center = if found then found.Center else spot.Position
	end
end

return Sites
