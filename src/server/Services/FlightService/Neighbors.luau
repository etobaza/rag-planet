--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Packets = require(ReplicatedStorage.Packets)
type Entry = {
	Player: Player,
	State: Flight.State,
	X: number,
	Y: number,
	Z: number,
	I: number,
	J: number,
	K: number,
}
local Types = require(script.Parent.Types)
local Neighbors = {}
local shown: { [Player]: { [Model]: boolean } } = {}
local stamp = false

local function show(reader: Player, peer: Player)
	local character = peer.Character
	if not character or character.ModelStreamingMode ~= Enum.ModelStreamingMode.PersistentPerPlayer then
		return
	end
	local set = shown[reader]
	if not set then
		set = {}
		shown[reader] = set
	end
	if set[character] == nil then
		character:AddPersistentPlayer(reader)
	end
	set[character] = stamp
end

local function sweep()
	for reader, set in shown do
		for character, mark in set do
			if mark ~= stamp then
				set[character] = nil
				if character.Parent and reader.Parent then
					character:RemovePersistentPlayer(reader)
				end
			end
		end
		if next(set) == nil then
			shown[reader] = nil
		end
	end
end

local function position(state: Flight.State): (number, number, number)
	local r = Planet.Radius + state.Altitude
	local parallel = r * math.cos(state.Latitude)
	return parallel * math.sin(state.Longitude),
		r * math.sin(state.Latitude),
		parallel * math.cos(state.Longitude)
end

local function visit(reader: Entry, bucket: { Entry }, count: number): number
	for _, entry in bucket do
		if count >= Planet.PeerLimit then
			break
		end
		if
			entry == reader
			or (entry.X - reader.X) ^ 2 + (entry.Y - reader.Y) ^ 2 + (entry.Z - reader.Z) ^ 2 > Planet.PeerRange ^ 2
		then
			continue
		end
		local s = entry.State
		show(reader.Player, entry.Player)
		Packets.NearbyPilot:FireClient(
			reader.Player,
			entry.Player.UserId,
			s.Latitude,
			s.Longitude,
			s.Altitude,
			s.Velocity,
			s.Tumble
		)
		count += 1
	end
	return count
end

function Neighbors.Forget(player: Player)
	shown[player] = nil
end

function Neighbors.Publish(pilots: { [Player]: Types.Pilot })
	stamp = not stamp
	local grid: { [string]: { Entry } } = {}
	local readers: { Entry } = {}
	local flying = 0
	for player, pilot in pilots do
		if not pilot.Ready then
			continue
		end
		local x, y, z = position(pilot.State)
		local i, j, k =
			math.floor(x / Planet.PeerRange),
			math.floor(y / Planet.PeerRange),
			math.floor(z / Planet.PeerRange)
		local entry = { Player = player, State = pilot.State, X = x, Y = y, Z = z, I = i, J = j, K = k }
		table.insert(readers, entry)
		if not pilot.Walking then
			local cell = `{i}/{j}/{k}`
			local bucket = grid[cell]
			if not bucket then
				bucket = {}
				grid[cell] = bucket
			end
			table.insert(bucket, entry)
			flying += 1
		end
	end
	if flying == 0 or #readers < 2 then
		sweep()
		return
	end
	for _, reader in readers do
		local own = grid[`{reader.I}/{reader.J}/{reader.K}`]
		local count = if own then visit(reader, own, 0) else 0
		for i = 0, 26 do
			if count >= Planet.PeerLimit then
				break
			end
			if i == 13 then
				continue
			end
			local bucket =
				grid[`{reader.I + i % 3 - 1}/{reader.J + math.floor(i / 3) % 3 - 1}/{reader.K + math.floor(
					i / 9
				) - 1}`]
			if bucket then
				count = visit(reader, bucket, count)
			end
		end
	end
	sweep()
end

return Neighbors
