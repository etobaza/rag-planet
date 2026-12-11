--!strict

local RunService = game:GetService("RunService")

export type State = {
	Eye: BasePart,
	Chassis: BasePart,
	Anchor: Vector3,
	Lift: number,
	Follow: boolean,
	Manual: number,
	Left: CFrame?,
	Height: number?,
	Slope: number,
}

local Chase = {
	Settle = 1.2,
	Tilt = math.rad(-11),
	SlopeShare = 0.7,
	SlopeRate = 3,
	YawRate = 2.6,
	PitchRate = 3.2,
	MinSpeed = 4,
	FullSpeed = 20,
	Rise = 10,
	Lag = 1.5,
	Slide = 0.5,
	Lead = 0.12,
}

local eyeBind = "VehicleChaseEye"
local followBind = "VehicleChaseFollow"

local function place(state: State, dt: number)
	local chassis = state.Chassis
	local target = chassis.CFrame:PointToWorldSpace(state.Anchor) + Vector3.yAxis * state.Lift
	local height = state.Height or target.Y
	height += (target.Y - height) * (1 - math.exp(-dt * Chase.Rise))
	height = math.clamp(height, target.Y - Chase.Lag, target.Y + Chase.Lag)
	state.Height = height
	state.Eye.CFrame = CFrame.new(target.X, height, target.Z)
end

local function follow(state: State, dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	local current = camera.CFrame
	local left = state.Left
	if left and current.LookVector:Dot(left.LookVector) < 0.99999 then
		state.Manual = now
	end
	state.Left = current
	local chassis = state.Chassis
	local velocity = chassis.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	local look = chassis.CFrame.LookVector
	local flat = look * Vector3.new(1, 0, 1)
	state.Slope += (math.asin(math.clamp(look.Y, -1, 1)) - state.Slope) * (1 - math.exp(-dt * Chase.SlopeRate))
	if
		not state.Follow
		or now - state.Manual < Chase.Settle
		or speed < Chase.MinSpeed
		or flat.Magnitude < 0.3
	then
		return
	end
	local share = math.clamp((speed - Chase.MinSpeed) / (Chase.FullSpeed - Chase.MinSpeed), 0, 1)
	local pitch, yaw = current:ToOrientation()
	local heading = flat.Unit
	local travel = velocity * Vector3.new(1, 0, 1)
	if travel.Magnitude > Chase.MinSpeed and travel:Dot(heading) > 0 then
		heading = (heading + travel.Unit * Chase.Slide).Unit
	end
	local goalYaw = math.atan2(-heading.X, -heading.Z) + chassis.AssemblyAngularVelocity.Y * Chase.Lead
	local goalPitch = math.clamp(state.Slope * Chase.SlopeShare + Chase.Tilt, -1.1, 0.6)
	local turn = (goalYaw - yaw + math.pi) % (2 * math.pi) - math.pi
	yaw += turn * (1 - math.exp(-dt * Chase.YawRate * share))
	pitch += (goalPitch - pitch) * (1 - math.exp(-dt * Chase.PitchRate * share))
	local focus = camera.Focus.Position
	local distance = (current.Position - focus).Magnitude
	camera.CFrame = CFrame.new(focus) * CFrame.fromOrientation(pitch, yaw, 0) * CFrame.new(0, 0, distance)
	state.Left = camera.CFrame
end

function Chase.Begin(model: Model, chassis: BasePart, margin: number, following: boolean): State
	local box, size = model:GetBoundingBox()
	local centre = chassis.CFrame:PointToObjectSpace(box.Position)
	local top = chassis.CFrame:PointToObjectSpace(box * Vector3.new(0, size.Y / 2, 0))
	local eye = Instance.new("Part")
	eye.Name = "VehicleEye"
	eye.Size = Vector3.one * 0.2
	eye.Transparency = 1
	eye.Anchored = true
	eye.CanCollide = false
	eye.CanQuery = false
	eye.CanTouch = false
	eye.CastShadow = false
	local state: State = {
		Eye = eye,
		Chassis = chassis,
		Anchor = Vector3.new(centre.X, 0, centre.Z),
		Lift = top.Y + margin,
		Follow = following,
		Manual = -math.huge,
		Left = nil,
		Height = nil,
		Slope = 0,
	}
	place(state, 0)
	eye.Parent = workspace.CurrentCamera
	RunService:BindToRenderStep(eyeBind, Enum.RenderPriority.Camera.Value - 5, function(dt: number)
		place(state, dt)
	end)
	RunService:BindToRenderStep(followBind, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		follow(state, dt)
	end)
	return state
end

function Chase.Follow(state: State, on: boolean)
	state.Follow = on
	state.Left = nil
end

function Chase.End(state: State)
	RunService:UnbindFromRenderStep(eyeBind)
	RunService:UnbindFromRenderStep(followBind)
	state.Eye:Destroy()
end

return Chase
