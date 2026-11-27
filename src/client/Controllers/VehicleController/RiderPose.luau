--!strict

local Players = game:GetService("Players")

type Target = {
	Attachment: Attachment,
	Chain: string,
	Limb: string,
	Name: string,
}
type SeatPose = {
	Seat: Seat | VehicleSeat,
	Targets: { Target },
	Controls: { IKControl },
	Humanoid: Humanoid?,
}

export type State = { SeatPose }

local RiderPose = {}

local function target(
	targets: { Target },
	model: Model,
	name: string,
	chain: string,
	limb: string,
	control: string
)
	local marker = model:FindFirstChild(name, true)
	if marker and marker:IsA("Attachment") then
		table.insert(targets, { Attachment = marker, Chain = chain, Limb = limb, Name = control })
	end
end

function RiderPose.Bind(model: Model): State?
	local state: State = {}
	for _, seat in model:GetChildren() do
		if not seat:IsA("Seat") and not seat:IsA("VehicleSeat") then
			continue
		end
		local targets = {}
		for _, side in { "Left", "Right" } do
			if seat:IsA("VehicleSeat") then
				target(
					targets,
					model,
					side .. "Grip",
					side .. "UpperArm",
					side .. "Hand",
					"VehicleGrip" .. side
				)
			end
			target(
				targets,
				model,
				seat.Name .. side .. "Foot",
				side .. "UpperLeg",
				side .. "Foot",
				"VehicleFoot" .. side
			)
		end
		if #targets > 0 then
			table.insert(state, { Seat = seat, Targets = targets, Controls = {}, Humanoid = nil })
		end
	end
	return if #state > 0 then state else nil
end

local function clear(pose: SeatPose)
	for _, control in pose.Controls do
		control:Destroy()
	end
	table.clear(pose.Controls)
	pose.Humanoid = nil
end

function RiderPose.Clear(state: State)
	for _, pose in state do
		clear(pose)
	end
end

local function attachPose(pose: SeatPose, humanoid: Humanoid, character: Model)
	pose.Humanoid = humanoid
	for _, spec in pose.Targets do
		local chain = character:FindFirstChild(spec.Chain)
		local limb = character:FindFirstChild(spec.Limb)
		if chain and limb and chain:IsA("BasePart") and limb:IsA("BasePart") then
			local control = Instance.new("IKControl")
			control.Name = spec.Name
			control.Type = Enum.IKControlType.Position
			control.ChainRoot = chain
			control.EndEffector = limb
			control.Target = spec.Attachment
			control.SmoothTime = 0.07
			control.Parent = humanoid
			table.insert(pose.Controls, control)
		end
	end
end

function RiderPose.Update(state: State, near: boolean)
	for _, pose in state do
		local id = pose.Seat:GetAttribute("Rider")
		local player = if near and type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		local character = player and player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if pose.Humanoid ~= humanoid then
			clear(pose)
			if humanoid and character and humanoid.RigType == Enum.HumanoidRigType.R15 then
				attachPose(pose, humanoid, character)
			end
		end
	end
end

return RiderPose
