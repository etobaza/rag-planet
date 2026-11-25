--!strict

export type Motion = { Frame: CFrame, Velocity: Vector3, Fall: number, Spin: Vector3, Start: number }

local Toss = {}

function Toss.Frame(motion: Motion, t: number): CFrame
	local frame = motion.Frame
	local position = frame.Position + motion.Velocity * t - Vector3.yAxis * (0.5 * motion.Fall * t * t)
	local rate = motion.Spin.Magnitude
	local turn = if rate > 1e-4 then CFrame.fromAxisAngle(motion.Spin / rate, rate * t) else CFrame.identity
	return CFrame.new(position) * turn * frame.Rotation
end

function Toss.Velocity(motion: Motion, t: number): Vector3
	return motion.Velocity - Vector3.yAxis * (motion.Fall * t)
end

function Toss.Write(model: Model, motion: Motion?)
	model:SetAttribute("ArcFrame", if motion then motion.Frame else nil)
	model:SetAttribute("ArcVelocity", if motion then motion.Velocity else nil)
	model:SetAttribute("ArcFall", if motion then motion.Fall else nil)
	model:SetAttribute("ArcSpin", if motion then motion.Spin else nil)
	model:SetAttribute("ArcTime", if motion then motion.Start else nil)
end

function Toss.Read(model: Model): Motion?
	local frame, velocity = model:GetAttribute("ArcFrame"), model:GetAttribute("ArcVelocity")
	local fall, spin, start =
		model:GetAttribute("ArcFall"), model:GetAttribute("ArcSpin"), model:GetAttribute("ArcTime")
	if
		typeof(frame) ~= "CFrame"
		or typeof(velocity) ~= "Vector3"
		or type(fall) ~= "number"
		or typeof(spin) ~= "Vector3"
		or type(start) ~= "number"
	then
		return nil
	end
	return { Frame = frame, Velocity = velocity, Fall = fall, Spin = spin, Start = start }
end

return table.freeze(Toss)
