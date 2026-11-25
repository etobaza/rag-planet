--!strict

local RunService = game:GetService("RunService")

local Shake = {}

local bindName = "VehicleShake"
local trauma = 0
local bound = false
local clock = 0

local function step(dt: number)
	local camera = workspace.CurrentCamera
	trauma = math.max(0, trauma - dt * 1.7)
	clock += dt
	if trauma <= 0 or not camera then
		RunService:UnbindFromRenderStep(bindName)
		bound = false
		return
	end
	local amount = math.rad(trauma * trauma * 2.6)
	local pitch = math.noise(clock * 21, 0.5) * amount
	local yaw = math.noise(0.5, clock * 21) * amount
	local roll = math.noise(clock * 21, clock * 21 + 3) * amount * 0.4
	camera.CFrame *= CFrame.Angles(pitch, yaw, roll)
end

function Shake.Add(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
	if not bound and trauma > 0 then
		bound = true
		RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value + 2, step)
	end
end

function Shake.Clear()
	trauma = 0
	if bound then
		RunService:UnbindFromRenderStep(bindName)
		bound = false
	end
end

return Shake
