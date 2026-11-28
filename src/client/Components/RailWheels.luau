--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Component = require(ReplicatedStorage.Packages.Component)

type State = {
	Instance: Model,
	Status: RBXScriptConnection?,
	Render: RBXScriptConnection?,
}

return function(_controllers: { [string]: any })
	local RailWheels = Component.new({ Tag = "RailWheels" }) :: any

	function RailWheels.Start(self: State)
		local model = self.Instance
		local body = model:FindFirstChild("Body")
		if not body or not body:IsA("BasePart") then
			return
		end
		local wheels: { [Weld]: { Rest: CFrame, Radius: number } } = {}
		for _, part in model:GetChildren() do
			local weld = part:FindFirstChild("RailWheel")
			local radius = weld and weld:GetAttribute("Radius")
			if weld and weld:IsA("Weld") and type(radius) == "number" then
				wheels[weld] = { Rest = weld.C0, Radius = radius }
			end
		end
		if not next(wheels) then
			return
		end
		local basis, origin = model:GetPivot(), body.Position
		local function refresh()
			if self.Render then
				self.Render:Disconnect()
				self.Render = nil
			end
			if not model:GetAttribute("RailRunning") then
				for weld, wheel in wheels do
					weld.C0 = wheel.Rest
				end
				return
			end
			local last = 0
			self.Render = RunService.RenderStepped:Connect(function()
				local camera = workspace.CurrentCamera
				if not camera or (camera.CFrame.Position - body.Position).Magnitude > 170 then
					return
				end
				local distance = basis:VectorToObjectSpace(body.Position - origin).Z
				if math.abs(distance - last) > 0.001 then
					last = distance
					for weld, wheel in wheels do
						weld.C0 = wheel.Rest * CFrame.Angles(distance / wheel.Radius, 0, 0)
					end
				end
			end)
		end
		self.Status = model:GetAttributeChangedSignal("RailRunning"):Connect(refresh)
		refresh()
	end

	function RailWheels.Stop(self: State)
		if self.Status then
			self.Status:Disconnect()
		end
		if self.Render then
			self.Render:Disconnect()
		end
	end

	return RailWheels
end
