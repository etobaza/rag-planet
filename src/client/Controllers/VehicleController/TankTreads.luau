--!strict

local Vehicles = require(game:GetService("ReplicatedStorage").Config.Vehicles)

export type State = {
	Belts: { BasePart },
	Folder: Folder?,
	Shoes: { BasePart },
	Frames: { CFrame },
	Phase: { number },
	Elapsed: number,
}

local TankTreads = {}
local pitch = 0.85584
local width = 1.88
local path = {
	Vector3.new(0, 0.12, -4.1352),
	Vector3.new(0, 0.12, -3.2794),
	Vector3.new(0, 0.12, -2.4235),
	Vector3.new(0, 0.12, -1.5677),
	Vector3.new(0, 0.12, -0.7118),
	Vector3.new(0, 0.12, 0.144),
	Vector3.new(0, 0.12, 0.9998),
	Vector3.new(0, 0.12, 1.8557),
	Vector3.new(0, 0.12, 2.7115),
	Vector3.new(0, 0.12, 3.5673),
	Vector3.new(0, 0.12, 4.4232),
	Vector3.new(0, 0.2536, 5.2679),
	Vector3.new(0, 0.4276, 6.106),
	Vector3.new(0, 0.6493, 6.9315),
	Vector3.new(0, 1.3114, 7.4507),
	Vector3.new(0, 2.1461, 7.3432),
	Vector3.new(0, 2.6547, 6.6727),
	Vector3.new(0, 2.7971, 5.828),
	Vector3.new(0, 2.9347, 4.9831),
	Vector3.new(0, 3.05, 4.1352),
	Vector3.new(0, 3.05, 3.2794),
	Vector3.new(0, 3.05, 2.4235),
	Vector3.new(0, 3.05, 1.5677),
	Vector3.new(0, 3.05, 0.7119),
	Vector3.new(0, 3.05, -0.144),
	Vector3.new(0, 3.05, -0.9998),
	Vector3.new(0, 3.05, -1.8557),
	Vector3.new(0, 3.05, -2.7115),
	Vector3.new(0, 3.05, -3.5673),
	Vector3.new(0, 3.0261, -4.4225),
	Vector3.new(0, 2.8884, -5.2674),
	Vector3.new(0, 2.7508, -6.1122),
	Vector3.new(0, 2.5458, -6.9413),
	Vector3.new(0, 1.8781, -7.4537),
	Vector3.new(0, 1.0448, -7.3371),
	Vector3.new(0, 0.543, -6.6622),
	Vector3.new(0, 0.369, -5.824),
	Vector3.new(0, 0.1951, -4.9858),
}
local shoeCount = #path
local trackCenter = Vector3.new(0, 1.6, 0)

local function sample(phase: number): Vector3
	local index = math.floor(phase)
	local first = path[index % shoeCount + 1]
	local nextPoint = path[(index + 1) % shoeCount + 1]
	return first:Lerp(nextPoint, phase - index)
end

function TankTreads.Bind(model: Model): State?
	local left, right = model:FindFirstChild("TrackL"), model:FindFirstChild("TrackR")
	if not left or not right or not left:IsA("BasePart") or not right:IsA("BasePart") then
		return nil
	end
	return {
		Belts = { left, right },
		Folder = nil,
		Shoes = {},
		Frames = {},
		Phase = { 0, 0 },
		Elapsed = 0,
	}
end

local function create(state: State, model: Model, scale: number)
	local folder = Instance.new("Folder")
	folder.Name = "MovingTreads"
	local template = Instance.new("Part")
	template.Name = "Tread"
	template.Size = Vector3.new(width, 0.245, pitch * 0.95) * scale
	template.Color = Color3.fromRGB(65, 68, 66)
	template.Material = Enum.Material.SmoothPlastic
	template.Anchored = true
	template.CanCollide = false
	template.CanQuery = false
	template.CanTouch = false
	template.CastShadow = false
	for _ = 1, shoeCount * 2 do
		local shoe = template:Clone()
		shoe.Parent = folder
		table.insert(state.Shoes, shoe)
	end
	template:Destroy()
	state.Folder = folder
	folder.Parent = model
	state.Elapsed = 1
end

function TankTreads.Clear(state: State)
	if not state.Folder then
		return
	end
	state.Folder:Destroy()
	state.Folder = nil
	table.clear(state.Shoes)
	table.clear(state.Frames)
	for _, belt in state.Belts do
		belt.LocalTransparencyModifier = 0
	end
end

function TankTreads.Step(
	state: State,
	chassis: BasePart,
	row: Vehicles.Row,
	dt: number,
	near: boolean
): boolean
	local frame = chassis.CFrame
	local origin = frame * CFrame.new(0, -row.Chassis[4], 0)
	local scale = row.Radius / 1.6
	local x = origin:PointToObjectSpace(state.Belts[2].Position).X
	local left = chassis:GetVelocityAtPosition(origin * Vector3.new(-x, 0, 0)):Dot(frame.LookVector)
	local right = chassis:GetVelocityAtPosition(origin * Vector3.new(x, 0, 0)):Dot(frame.LookVector)
	local threshold = if state.Folder then 0.35 else 0.8
	if not near or math.max(math.abs(left), math.abs(right)) < threshold then
		TankTreads.Clear(state)
		return false
	end
	if not state.Folder then
		create(state, chassis.Parent :: Model, scale)
	end
	state.Phase[1] = (state.Phase[1] + left * dt / (pitch * scale)) % shoeCount
	state.Phase[2] = (state.Phase[2] + right * dt / (pitch * scale)) % shoeCount
	state.Elapsed += dt
	if state.Elapsed < 1 / 30 then
		return true
	end
	state.Elapsed %= 1 / 30
	for side, belt in state.Belts do
		local lateral = (2 * side - 3) * x
		for index = 1, shoeCount do
			local phase = state.Phase[side] + index - 1
			local point = sample(phase)
			local tangent = (sample(phase + 0.28) - sample(phase - 0.28)).Unit
			local normal = tangent:Cross(Vector3.xAxis)
			if normal:Dot(point - trackCenter) < 0 then
				normal = -normal
			end
			local center = (point - normal * 0.025) * scale + Vector3.new(lateral, 0, 0)
			state.Frames[(side - 1) * shoeCount + index] = origin
				* CFrame.fromMatrix(center, Vector3.xAxis, normal)
		end
		belt.LocalTransparencyModifier = 1
	end
	workspace:BulkMoveTo(state.Shoes, state.Frames, Enum.BulkMoveMode.FireCFrameChanged)
	return true
end

return TankTreads
