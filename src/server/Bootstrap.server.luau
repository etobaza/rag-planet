--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local EditorOnly = require(script.Parent.Utils.EditorOnly)

EditorOnly.Strip()

local Lifecycle = require(ReplicatedStorage:WaitForChild("Lifecycle"))
local services = require(script.Parent.Registry)
local runtime = Lifecycle.new(services)

game:BindToClose(function()
	runtime:Destroy()
end)

runtime:Start()
require(ReplicatedStorage.Utils.StudioProbe).Open(ServerStorage, services)
script:SetAttribute("Ready", true)
