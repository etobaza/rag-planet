--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Boats = require(ReplicatedStorage.Config.Boats)
local Lifecycle = require(ReplicatedStorage.Lifecycle)
local Packets = require(ReplicatedStorage.Packets)
local Planet = require(ReplicatedStorage.Config.Planet)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Marina = require(ReplicatedStorage.World.Marina)
local ModelLibrary = require(script.Parent.Parent.Utils.ModelLibrary)

local MarinaService: Lifecycle.System & { [string]: any } = { Name = "MarinaService" }

local services: { [string]: any } = {}
local limit = RateLimit.new(Boats.Take.Count, Boats.Take.Window)
local out: { [string]: Model } = {}
local connections: { RBXScriptConnection } = {}
local removed: any = nil
local seed, radius, size = Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell

local function whole(value: any, low: number, high: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= low and value <= high
end

local function walker(player: Player): BasePart?
	if player:GetAttribute("Walking") ~= true or services.VehicleService:Occupied(player) then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function take(player: Player, x: any, z: any, index: any): boolean
	if
		not limit:Allow(player)
		or not whole(x, -radius, radius)
		or not whole(z, -radius, radius)
		or not whole(index, 1, Boats.Marina.Most)
	then
		return false
	end
	local key = `{x},{z},{index}`
	local taken = out[key]
	if taken and taken.Parent then
		return false
	end
	local body = walker(player)
	local site = Layout.Describe(x, z, seed, radius, size)
	local dock = Marina.Of(site)
	local berth = dock and dock.Berths[index]
	if not body or not dock or not berth then
		return false
	end
	local spot = Marina.Place(site, dock.Side, berth.Along, berth.Out, Planet.SeaLevel)
	if ((spot - body.Position) * Vector3.new(1, 0, 1)).Magnitude > Boats.Take.Reach then
		return false
	end
	local row = Vehicles.Rows[berth.Kind]
	local hull = Boats.Hulls[row.Hull :: string]
	local keel = spot - Vector3.new(0, hull.Draft + hull.Points[1][2], 0)
	local paint = row.Paints[(berth.Paint - 1) % #row.Paints + 1]
	local vehicles = services.VehicleService
	local model = vehicles:Spawn(
		berth.Kind,
		CFrame.lookAlong(keel, Marina.Bow(dock.Side)),
		Color3.fromRGB(paint[1], paint[2], paint[3]),
		Boats.Marina.Most
	)
	if not model then
		return false
	end
	model:SetAttribute("Berth", key)
	out[key] = model
	if not vehicles:Seat(model, player) then
		vehicles:Remove(model)
		return false
	end
	return true
end

local function forget(model: Model)
	local key = model:GetAttribute("Berth")
	if type(key) == "string" and out[key] == model then
		out[key] = nil
		model:SetAttribute("Berth", nil)
	end
end

function MarinaService.Init(_self: any, registry: { [string]: any })
	services = registry
end

function MarinaService.Start(_self: any)
	Packets.BoatTake.OnServerInvoke = take
	removed = services.VehicleService.Removed:Connect(forget)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			limit:Remove(player)
		end)
	)
	task.spawn(function()
		for _, kind in Boats.Marina.Kinds do
			ModelLibrary.Replicate(`Boats/{kind}`, "BoatModels")
		end
		for name in Boats.Marina.Props do
			ModelLibrary.Replicate(`Boats/{name}`, "BoatModels")
		end
	end)
end

function MarinaService.Destroy(_self: any)
	Packets.BoatTake.OnServerInvoke = nil
	if removed then
		removed:Disconnect()
		removed = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(out)
end

return MarinaService
