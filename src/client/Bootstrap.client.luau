--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local packages = ReplicatedStorage:WaitForChild("Packages")
packages:WaitForChild("Trove")
packages:WaitForChild("Packet")
packages:WaitForChild("ReplicaClient")
packages:WaitForChild("Vide")
packages:WaitForChild("VideRipple")

local Lifecycle = require(ReplicatedStorage:WaitForChild("Lifecycle"))
local controllers = require(script.Parent.Registry)
local runtime = Lifecycle.new(controllers)

script.Destroying:Connect(function()
	runtime:Destroy()
end)

runtime:Start()
require(ReplicatedStorage.Utils.StudioProbe).Open(script.Parent, controllers)
script:SetAttribute("Ready", true)
