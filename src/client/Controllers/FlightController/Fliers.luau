--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Pilot = require(script.Parent.Pilot)
local Poses = require(script.Parent.Poses)
local Soar = require(script.Parent.Soar)

export type Flier = {
	Character: Model?,
	Pose: Poses.Rig?,
	Posed: boolean,
	Heading: number,
	Turn: number,
	RetryAt: number,
}
export type Group = { [Player]: Flier }
export type Visit = (
	character: Model,
	root: BasePart,
	velocity: Vector3,
	power: number,
	armed: boolean,
	ragdoll: boolean
) -> ()

local Fliers = {}
local scale = Planet.SurfaceScale

local function settle(flier: Flier)
	if flier.Posed and flier.Pose then
		Poses.Rest(flier.Pose)
	end
	flier.Posed = false
end

local function armed(character: Model): boolean
	local id = character:GetAttribute("Tool")
	local tool = if type(id) == "number" then Tools.Get(id) else nil
	return tool ~= nil and tool.Family ~= "Hand"
end

function Fliers.Create(cleanup: typeof(Trove.new())): Group
	local group: Group = {}
	local own = Players.LocalPlayer
	local watched: { [Player]: { RBXScriptConnection } } = {}
	local function check(player: Player)
		local aloft = player:GetAttribute("Flying") == true and player:GetAttribute("Walking") == true
		local flier = group[player]
		if aloft and not flier then
			group[player] = { Character = nil, Pose = nil, Posed = false, Heading = 0, Turn = 0, RetryAt = 0 }
		elseif not aloft and flier then
			settle(flier)
			group[player] = nil
		end
	end
	local function watch(player: Player)
		if player == own then
			return
		end
		watched[player] = {
			player:GetAttributeChangedSignal("Flying"):Connect(function()
				check(player)
			end),
			player:GetAttributeChangedSignal("Walking"):Connect(function()
				check(player)
			end),
		}
		check(player)
	end
	local function forget(player: Player)
		local connections = watched[player]
		if connections then
			for _, connection in connections do
				connection:Disconnect()
			end
		end
		watched[player], group[player] = nil, nil
	end
	cleanup:Add(Players.PlayerAdded:Connect(watch))
	cleanup:Add(Players.PlayerRemoving:Connect(forget))
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	cleanup:Add(function()
		for player in watched do
			forget(player)
		end
	end)
	return group
end

local function bind(flier: Flier, character: Model?, now: number): Poses.Rig?
	if character ~= flier.Character then
		settle(flier)
		flier.Character, flier.Pose, flier.RetryAt = character, nil, 0
	end
	if not character or flier.Pose or now < flier.RetryAt then
		return flier.Pose
	end
	flier.RetryAt = now + 1
	flier.Pose = Poses.Bind(character)
	return flier.Pose
end

function Fliers.Step(group: Group, eye: Vector3, dt: number, visit: Visit)
	local now = os.clock()
	for player, flier in group do
		local character = player.Character
		local rig = bind(flier, character, now)
		if not rig or not character then
			continue
		end
		local root = rig.Root
		local frame = root.CFrame
		local velocity = root.AssemblyLinearVelocity / scale
		local power = Flight.PowerAt((frame.Position.Y - Planet.RenderHeight) / scale, velocity.Magnitude)
		local ragdoll = character:GetAttribute("Ragdoll") == true
		local holding = armed(character)
		flier.Heading, flier.Turn = Soar.Steer(flier.Heading, flier.Turn, velocity, nil, dt)
		if ragdoll or (frame.Position - eye).Magnitude > Poses.Range then
			settle(flier)
		else
			Poses.Update(rig, Pilot.Sample(frame, velocity, power, flier.Turn, holding, 0, false), dt)
			flier.Posed = true
		end
		visit(character, root, velocity, power, holding, ragdoll)
	end
end

return Fliers
