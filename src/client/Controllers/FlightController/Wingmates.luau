--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Geodesy = require(ReplicatedStorage.World.Geodesy)
local Pilot = require(script.Parent.Pilot)
local Poses = require(script.Parent.Poses)
local Soar = require(script.Parent.Soar)
type Peer = {
	Rig: Pilot.Rig?,
	State: Flight.State,
	Stamp: number,
	Frame: CFrame?,
	Heading: number,
	Turn: number,
}
export type Group = { [number]: Peer }
local Wingmates = {}

function Wingmates.Receive(
	group: Group,
	id: number,
	lat: number,
	lon: number,
	alt: number,
	vel: Vector3,
	tumble: number
)
	local state = { Latitude = lat, Longitude = lon, Altitude = alt, Velocity = vel, Tumble = tumble }
	local peer = group[id]
	if peer then
		peer.State, peer.Stamp = state, os.clock()
	else
		group[id] = { Rig = nil, State = state, Stamp = os.clock(), Frame = nil, Heading = 0, Turn = 0 }
	end
end

local function veil(item: Instance, hidden: number)
	if item:IsA("BasePart") or item:IsA("Decal") then
		(item :: any).LocalTransparencyModifier = hidden
	end
end

local function embody(id: number, parent: Instance): Pilot.Rig?
	local player = Players:GetPlayerByUserId(id)
	local character = player and player.Character
	if not player or not character or not player:HasAppearanceLoaded() then
		return nil
	end
	local rig = Pilot.Copy(character, parent)
	if rig then
		rig.Model.Name = `Pilot_{id}`
		for _, item in rig.Model:GetDescendants() do
			veil(item, 0)
		end
	end
	return rig
end

function Wingmates.Veil()
	local own = Players.LocalPlayer
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player == own or not character then
			continue
		end
		local hidden = if player:GetAttribute("Walking") == true then 0 else 1
		for _, item in character:GetDescendants() do
			veil(item, hidden)
		end
	end
end

function Wingmates.Update(group: Group, parent: Instance, viewer: Flight.State, anchor: Vector3, dt: number)
	for id, peer in group do
		local age = os.clock() - peer.Stamp
		if age > Planet.PeerInterval * 4 then
			if peer.Rig then
				peer.Rig.Model:Destroy()
			end
			group[id] = nil
			continue
		end
		local rig = peer.Rig or embody(id, parent)
		peer.Rig = rig
		if not rig then
			continue
		end
		local other = peer.State
		local x, n = Geodesy.Relative(
			viewer.Latitude,
			viewer.Longitude,
			other.Latitude,
			other.Longitude,
			Planet.Radius + viewer.Altitude
		)
		local offset = Vector3.new(x, other.Altitude - viewer.Altitude, -n)
			+ other.Velocity * math.min(age, Planet.PeerInterval)
		local pos = anchor + offset * Planet.SurfaceScale
		local velocity = other.Velocity
		local speed = velocity.Magnitude
		local power = Flight.PowerAt(other.Altitude, speed)
		local tumble = other.Tumble > 0
		if not tumble then
			peer.Heading, peer.Turn = Soar.Steer(peer.Heading, peer.Turn, velocity, nil, dt)
		end
		local target = CFrame.new(pos) * Soar.Attitude(velocity, peer.Heading, power, peer.Turn, 0)
		local prior = peer.Frame
		local frame = if prior and (prior.Position - pos).Magnitude < 450
			then prior:Lerp(target, 1 - math.exp(-dt * 20))
			else target
		peer.Frame = frame
		if (pos - anchor).Magnitude > Poses.Range then
			rig.Root.CFrame = frame
		else
			Pilot.Update(rig, frame, Pilot.Sample(frame, velocity, power, peer.Turn, false, 0, tumble), dt)
		end
		Pilot.Plume(rig, if other.Altitude < Planet.AuraCeiling then 0 else speed)
	end
end

return Wingmates
