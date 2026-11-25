--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Link = { Joint: string, Weight: number, Bend: number }

local Flinch = {}
local slots = 3
local random = Random.new()

local function link(joint: string, weight: number, bend: number?): Link
	return { Joint = joint, Weight = weight, Bend = bend or 0 }
end

local function side(prefix: string): { [string]: { Link } }
	return {
		[prefix .. "UpperArm"] = {
			link(prefix .. "Shoulder", 1),
			link(prefix .. "Elbow", 0.4, 1),
			link("Waist", 0.22),
		},
		[prefix .. "LowerArm"] = {
			link(prefix .. "Elbow", 1, 1),
			link(prefix .. "Shoulder", 0.35),
			link(prefix .. "Wrist", 0.5),
		},
		[prefix .. "Hand"] = { link(prefix .. "Wrist", 1), link(prefix .. "Elbow", 0.35, 1) },
		[prefix .. "UpperLeg"] = {
			link(prefix .. "Hip", 1),
			link(prefix .. "Knee", 0.5, -1),
			link("Root", 0.3),
		},
		[prefix .. "LowerLeg"] = {
			link(prefix .. "Knee", 1, -1),
			link(prefix .. "Hip", 0.35),
			link("Root", 0.3),
		},
		[prefix .. "Foot"] = { link(prefix .. "Ankle", 1), link(prefix .. "Knee", 0.35, -1) },
	}
end

local chains: { [string]: { Link } } = {
	Head = { link("Neck", 1), link("Waist", 0.3) },
	UpperTorso = {
		link("Waist", 1),
		link("Neck", -0.4),
		link("LeftShoulder", 0.3),
		link("RightShoulder", 0.3),
	},
	LowerTorso = { link("Root", 0.6), link("Waist", 0.5), link("LeftHip", 0.3), link("RightHip", 0.3) },
}
for _, prefix in { "Left", "Right" } do
	for part, chain in side(prefix) do
		chains[part] = chain
	end
end

local dips: { [string]: number } = {
	Head = 0.2,
	UpperTorso = 0.4,
	LowerTorso = 1,
	LeftUpperLeg = 0.8,
	RightUpperLeg = 0.8,
	LeftLowerLeg = 1,
	RightLowerLeg = 1,
	LeftFoot = 0.5,
	RightFoot = 0.5,
}

function Flinch.Known(part: string): boolean
	return chains[part] ~= nil
end

function Flinch.Start(npc: Npc, part: string, power: number, direction: Vector3?, now: number)
	local chain = chains[part]
	if not chain then
		return
	end
	local pitch, roll = 1, random:NextNumber(-0.3, 0.3)
	if direction and direction.Magnitude > 0.01 then
		local localDirection = npc.Torso.CFrame:VectorToObjectSpace(direction)
		local flat = math.sqrt(localDirection.X * localDirection.X + localDirection.Z * localDirection.Z)
		if flat > 0.01 then
			pitch, roll = localDirection.Z / flat, -localDirection.X / flat
		end
	end
	local oldest, oldestStart = 1, math.huge
	for index = 1, slots do
		local flinch = npc.Flinches[index]
		if flinch.Start < oldestStart then
			oldest, oldestStart = index, flinch.Start
		end
	end
	local strength = math.clamp(power / 100, 0, 1)
	local slot = npc.Flinches[oldest]
	slot.Start = now
	slot.Duration = NpcLook.FlinchMin + (NpcLook.FlinchMax - NpcLook.FlinchMin) * strength
	slot.Power = math.clamp(power / 90, 0.2, 1)
	slot.Part = part
	slot.Pitch, slot.Roll = pitch, roll
end

local function envelope(elapsed: number, duration: number): number
	local rise = NpcLook.FlinchRise
	if elapsed < rise then
		local t = elapsed / rise
		return t * (2 - t)
	end
	local u = (elapsed - rise) / (duration - rise)
	return (1 - u) * (1 - u) * math.cos(u * 4.2)
end

function Flinch.Apply(npc: Npc, now: number): boolean
	local active = false
	local degrees = math.rad(NpcLook.FlinchDegrees)
	for index = 1, slots do
		local flinch = npc.Flinches[index]
		local elapsed = now - flinch.Start
		if elapsed >= 0 and elapsed < flinch.Duration then
			active = true
			local amount = envelope(elapsed, flinch.Duration) * flinch.Power
			for _, item in chains[flinch.Part] do
				local angle = degrees * amount * item.Weight
				local offset = if item.Bend ~= 0
					then CFrame.Angles(math.abs(angle) * item.Bend, 0, 0)
					else CFrame.Angles(angle * flinch.Pitch, 0, angle * flinch.Roll)
				Joints.Add(npc, npc.Motors[item.Joint], offset)
			end
			local dip = dips[flinch.Part]
			if dip then
				Joints.Add(
					npc,
					npc.Motors.Root,
					CFrame.new(0, -NpcLook.DipStuds * dip * amount * flinch.Power, 0)
				)
			end
		end
	end
	return active
end

function Flinch.Twitch(npc: Npc)
	local spread = math.rad(9)
	for _, motor in npc.MotorList do
		if motor.Name ~= "Root" then
			Joints.Add(
				npc,
				motor,
				CFrame.Angles(
					random:NextNumber(-spread, spread),
					random:NextNumber(-spread, spread),
					random:NextNumber(-spread, spread)
				)
			)
		end
	end
end

function Flinch.Blank(): { Types.Flinch }
	local list = table.create(slots)
	for index = 1, slots do
		list[index] =
			{ Start = -math.huge, Duration = 0, Power = 0, Part = "UpperTorso", Pitch = 0, Roll = 0 }
	end
	return list
end

return Flinch
