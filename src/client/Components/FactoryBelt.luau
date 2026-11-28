--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Component = require(ReplicatedStorage.Packages.Component)

type Belt = {
	Instance: Model,
	StopWatching: RBXScriptConnection?,
	Update: RBXScriptConnection?,
}

return function(_controllers: { [string]: any })
	local FactoryBelt = Component.new({ Tag = "FactoryBelt" }) :: any

	function FactoryBelt.Start(self: Belt)
		local line = self.Instance
		local surface = line:FindFirstChild("BeltSurface")
		local skin = if surface then surface:FindFirstChildOfClass("Texture") else nil
		local rollers: { [BasePart]: CFrame } = {}
		for _, tile in line:GetChildren() do
			for _, name in { "DriveRoller", "TailRoller" } do
				local roller = tile:FindFirstChild(name)
				if roller and roller:IsA("BasePart") then
					rollers[roller] = roller:GetPivot()
				end
			end
		end
		local distance = 0
		local function speedChanged()
			if self.Update then
				self.Update:Disconnect()
				self.Update = nil
			end
			local speed = line:GetAttribute("BeltSpeed")
			if type(speed) ~= "number" or speed == 0 then
				return
			end
			self.Update = RunService.RenderStepped:Connect(function(dt)
				distance += speed * dt
				local camera = workspace.CurrentCamera
				if not camera or (line:GetPivot().Position - camera.CFrame.Position).Magnitude > 185 then
					return
				end
				if skin then
					skin.OffsetStudsV = -distance % skin.StudsPerTileV
				end
				local turn = -distance / 0.61
				for roller, rest in rollers do
					if (rest.Position - camera.CFrame.Position).Magnitude < 110 then
						roller:PivotTo(rest * CFrame.Angles(turn, 0, 0))
					end
				end
			end)
		end
		self.StopWatching = line:GetAttributeChangedSignal("BeltSpeed"):Connect(speedChanged)
		speedChanged()
	end

	function FactoryBelt.Stop(self: Belt)
		if self.Update then
			self.Update:Disconnect()
		end
		if self.StopWatching then
			self.StopWatching:Disconnect()
		end
	end

	return FactoryBelt
end
