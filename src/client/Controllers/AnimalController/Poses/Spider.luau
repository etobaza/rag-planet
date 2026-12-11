--!strict

local Gait = require(script.Parent.Parent.Gait)
local Rigs = require(script.Parent.Parent.Rigs)
local Types = require(script.Parent.Parent.Types)

type View = Types.View
type Leg = { Foot: Vector3, From: Vector3, To: Vector3, Moving: number, Group: number }

local Spider = {}
local angles = CFrame.Angles
local up = Vector3.yAxis
local reach = 11.5
local stepTime = 0.18

local function legs(view: View): { Leg }
	local list: { Leg }? = view.Extra.Legs
	if list then
		return list
	end
	local made: { Leg } = {}
	for index = 1, 8 do
		local group = if index == 1 or index == 3 or index == 6 or index == 8 then 1 else 2
		made[index] =
			{ Foot = Vector3.zero, From = Vector3.zero, To = Vector3.zero, Moving = -1, Group = group }
	end
	view.Extra.Legs = made
	view.Extra.Fresh = true
	return made
end

local function climbing(view: View): boolean
	local state = view.State
	return state == "Descend" or state == "Haul" or state == "Climb"
end

local function solve(
	hip: Vector3,
	foot: Vector3,
	a: number,
	b: number,
	bend: Vector3
): (CFrame, CFrame, Vector3)
	local offset = foot - hip
	local distance = math.clamp(offset.Magnitude, math.abs(a - b) + 0.05, a + b - 0.05)
	local direction = if offset.Magnitude > 1e-3 then offset.Unit else Vector3.new(0, -1, 0)
	local cosine = math.clamp((a * a + distance * distance - b * b) / (2 * a * distance), -1, 1)
	local side = bend - direction * bend:Dot(direction)
	side = if side.Magnitude > 1e-3 then side.Unit else up
	local knee = hip + direction * cosine * a + side * math.sqrt(1 - cosine * cosine) * a
	local tip = hip + direction * distance
	return CFrame.lookAt((hip + knee) / 2, knee), CFrame.lookAt((knee + tip) / 2, tip), knee
end

function Spider.Pose(view: View, dt: number, _now: number)
	local t = view.Elapsed
	local state = view.State
	local scale = view.Rig.Scale
	local list = legs(view)
	local body = CFrame.identity
	local lift = 0
	if climbing(view) then
		local upward = state ~= "Descend"
		body = Gait.Pivot(view, angles(if upward then 1.45 else -1.45, 0, 0))
		lift = 2.2 * scale
	elseif state == "Lunge" then
		body = Gait.Pivot(view, angles(0.25, 0, 0))
		lift = Gait.Window(t, 0, 0.5) * 1.2 * scale
	elseif state == "Wrap" then
		body = Gait.Pivot(view, angles(0.15, math.sin(t * 12) * 0.25, math.sin(t * 9) * 0.1))
	elseif state == "Drink" or state == "Snap" then
		body = Gait.Pivot(view, angles(-0.2 + Gait.Pulse(t, 1, 0.5) * 0.15, 0, 0))
	elseif state == "Notice" or state == "Alert" then
		body = Gait.Pivot(view, angles(0.18, 0, 0))
	elseif state == "Freeze" then
		body = Gait.Pivot(view, angles(-0.08, 0, 0))
		lift = -0.3 * scale
	elseif state == "Drum" then
		body = Gait.Pivot(view, angles(0.12 + Gait.Pulse(t, 0.18, 0.5) * 0.12, 0, 0))
	end
	local breathe = math.sin(os.clock() * 1.7) * 0.05
	view.Body = body * CFrame.new(0, breathe, 0)
	view.Lift = lift
	Gait.Set(
		view,
		"Abdomen",
		angles(math.sin(os.clock() * 1.3) * 0.05, math.sin(view.Phase * math.pi * 4) * 0.06, 0)
	)
	local root = view.Root * CFrame.new(0, lift, 0)
	local frames: { CFrame } = view.Extra.LegFrames or {}
	view.Extra.LegFrames = frames
	local femur = Rigs.Pieces.Femur.Size.Z * scale
	local tibia = Rigs.Pieces.Tibia.Size.Z * scale
	local fresh = view.Extra.Fresh == true
	view.Extra.Fresh = false
	local moving = view.Speed > 0.3 or climbing(view)
	local stepping = 0
	for _, leg in list do
		if leg.Moving >= 0 then
			stepping = leg.Group
		end
	end
	for index, socket in Rigs.Sockets do
		local leg = list[index]
		local hip = root * (body * (socket.Tip * scale))
		local out = socket.Out
		local home: Vector3
		if climbing(view) then
			local along = if index % 4 <= 1 then 2.5 else -2.5
			home = root * (body * ((socket.Tip + out * 2.6 + Vector3.new(0, 0, along)) * scale))
		else
			local flat = Vector3.new(out.X, 0, out.Z).Unit
			home = root * (Vector3.new(socket.Tip.X, 0, socket.Tip.Z) * scale + flat * reach * scale)
			if state == "Lunge" and (index == 1 or index == 5) then
				home = root * ((socket.Tip + Vector3.new(out.X * 2, 4, -3)) * scale)
			end
		end
		if fresh then
			leg.Foot = home
		end
		local lead = if climbing(view) then Vector3.zero else view.Velocity * stepTime
		if leg.Moving >= 0 then
			leg.Moving += dt / stepTime
			local k = math.min(1, leg.Moving)
			leg.Foot = leg.From:Lerp(leg.To, k) + up * math.sin(k * math.pi) * 1.4 * scale
			if k >= 1 then
				leg.Moving = -1
				leg.Foot = leg.To
			end
		elseif (leg.Foot - home).Magnitude > 2.5 * scale and (stepping == 0 or stepping == leg.Group) then
			leg.From, leg.To, leg.Moving = leg.Foot, home + lead, 0
			stepping = leg.Group
		elseif not moving and climbing(view) then
			leg.Foot = home
		end
		local bend = (up * 1.6 + (hip - root.Position) * Vector3.new(1, 0, 1)).Unit
		local upper, lower = solve(hip, leg.Foot, femur, tibia, bend)
		frames[index * 2 - 1] = upper
		frames[index * 2] = lower
	end
	local yaw = Gait.Look(view, "Body", 0.3, 0.2)
	Gait.Set(view, "Body", angles(0, yaw * 0.3, 0))
end

return Spider
