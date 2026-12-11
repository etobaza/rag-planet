--!strict

export type Drive = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Attachment: Attachment,
	Align: AlignOrientation,
	Lift: VectorForce,
	Engaged: boolean,
	Heading: number,
	Turn: number,
}

local Soar = { Lean = math.rad(22), Bank = math.rad(32), Tilt = math.rad(45), DashAt = 0.15 }
local still: { [Enum.AnimationPriority]: boolean } = {
	[Enum.AnimationPriority.Core] = true,
	[Enum.AnimationPriority.Idle] = true,
	[Enum.AnimationPriority.Movement] = true,
}

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function Soar.Attitude(velocity: Vector3, heading: number, power: number, turn: number, tilt: number): CFrame
	local facing = CFrame.Angles(0, heading, 0)
	local ahead = velocity:Dot(facing.LookVector)
	local side = velocity:Dot(facing.RightVector)
	local pitch = -Soar.Lean * math.clamp(ahead / 45, -0.5, 1)
	local bank = math.clamp(math.clamp(side / 120 - turn * 0.3, -1, 1) * Soar.Bank + tilt, -1.1, 1.1)
	local upright = facing * CFrame.Angles(pitch, 0, -bank)
	local speed = velocity.Magnitude
	local dash = math.clamp(power / Soar.DashAt, 0, 1) * math.clamp((speed - 15) / 35, 0, 1)
	if dash <= 0 then
		return upright
	end
	local along = velocity / speed
	local up = if math.abs(along.Y) > 0.97 then facing.LookVector else Vector3.yAxis
	local laid = CFrame.lookAt(Vector3.zero, along, up)
		* CFrame.Angles(-math.pi / 2, 0, 0)
		* CFrame.Angles(0, bank * 0.8, 0)
	return upright:Lerp(laid, dash * dash * (3 - 2 * dash))
end

function Soar.Strafe(tilt: number, strafe: number, speed: number, dt: number): number
	local goal = math.clamp(strafe, -1, 1) * math.clamp((speed - 35) / 120, 0, 1) * Soar.Tilt
	return tilt + (goal - tilt) * (1 - math.exp(-dt * 5))
end

function Soar.Steer(
	heading: number,
	turn: number,
	velocity: Vector3,
	facing: number?,
	dt: number
): (number, number)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local goal = if facing
		then facing
		elseif flat.Magnitude > 2.5 then math.atan2(-flat.X, -flat.Z)
		else heading
	local change = wrap(goal - heading) * (1 - math.exp(-dt * (if facing then 14 else 7)))
	return wrap(heading + change), turn + (change / math.max(dt, 1e-3) - turn) * (1 - math.exp(-dt * 6))
end

function Soar.Bind(model: Model, humanoid: Humanoid, root: BasePart): Drive
	local attachment = Instance.new("Attachment")
	attachment.Name = "FlightDrive"
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = "FlightAttitude"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.Responsiveness = 24
	align.MaxTorque = math.huge
	align.MaxAngularVelocity = 16
	align.Enabled = false
	align.Parent = root
	local lift = Instance.new("VectorForce")
	lift.Name = "FlightLift"
	lift.Attachment0 = attachment
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.ApplyAtCenterOfMass = true
	lift.Enabled = false
	lift.Parent = root
	local _, yaw = root.CFrame:ToOrientation()
	return {
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Attachment = attachment,
		Align = align,
		Lift = lift,
		Engaged = false,
		Heading = yaw,
		Turn = 0,
	}
end

function Soar.Engage(drive: Drive, on: boolean)
	if drive.Engaged == on then
		return
	end
	drive.Engaged = on
	local humanoid = drive.Humanoid
	local seat = humanoid.SeatPart
	drive.Align.Enabled, drive.Lift.Enabled = on, on
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not on and seat == nil)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not on)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, not on)
	local animate = drive.Model:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		animate.Enabled = not on
	end
	if on then
		local _, yaw = drive.Root.CFrame:ToOrientation()
		drive.Heading, drive.Turn = yaw, 0
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				if still[track.Priority] then
					track:Stop(0.2)
				end
			end
		end
		humanoid:ChangeState(Enum.HumanoidStateType.Flying)
	elseif seat then
		humanoid:ChangeState(Enum.HumanoidStateType.Seated)
	elseif humanoid.Health > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

function Soar.Hold(drive: Drive)
	local humanoid = drive.Humanoid
	if humanoid:GetState() ~= Enum.HumanoidStateType.Flying and humanoid.Health > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.Flying)
	end
end

function Soar.Release(drive: Drive, on: boolean)
	drive.Align.Enabled, drive.Lift.Enabled = drive.Engaged and not on, drive.Engaged and not on
end

function Soar.Push(drive: Drive, velocity: Vector3, attitude: CFrame)
	local root = drive.Root
	root.AssemblyLinearVelocity = velocity
	drive.Align.CFrame = attitude
	drive.Lift.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
end

function Soar.Unbind(drive: Drive)
	Soar.Engage(drive, false)
	drive.Align:Destroy()
	drive.Lift:Destroy()
	drive.Attachment:Destroy()
end

return Soar
