--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Geodesy = require(ReplicatedStorage.World.Geodesy)
local Pilot = require(script.Parent.Pilot)
type Peer = { Rig: Pilot.Rig, State: Flight.State, Stamp: number, Frame: CFrame? }
export type Group = { [number]: Peer }
local Wingmates = {}

function Wingmates.Receive(
	group: Group,
	parent: Folder,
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
		local rig = Pilot.Create(parent)
		rig.Model.Name = `Pilot_{id}`
		group[id] = { Rig = rig, State = state, Stamp = os.clock(), Frame = nil }
	end
end

function Wingmates.Update(group: Group, viewer: Flight.State, anchor: Vector3, dt: number)
	for id, peer in group do
		local age = os.clock() - peer.Stamp
		if age > Planet.PeerInterval * 4 then
			peer.Rig.Model:Destroy()
			group[id] = nil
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
		local dir = if other.Velocity.Magnitude > 2 then other.Velocity.Unit else Vector3.new(0, 0, -1)
		local right = if math.abs(dir.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
		local target = CFrame.lookAt(pos, pos + dir, right)
			* CFrame.Angles(-math.min(1, other.Velocity.Magnitude / 45) * 1.24, 0, 0)
		local prior = peer.Frame
		local frame = if prior and (prior.Position - pos).Magnitude < 450
			then prior:Lerp(target, 1 - math.exp(-dt * 20))
			else target
		peer.Frame = frame
		Pilot.Update(peer.Rig, frame, other.Tumble, other.Velocity.Magnitude, dt)
	end
end

return Wingmates
