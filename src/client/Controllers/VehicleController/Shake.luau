--!strict

local RunService = game:GetService("RunService")

local Shake = {}

local applyName = "VehicleShake"
local undoName = "VehicleShakeUndo"
local trauma = 0
local bound = false
local clock = 0
local before: CFrame? = nil
local written: CFrame? = nil

local function undo()
	local camera = workspace.CurrentCamera
	if camera and before and written and camera.CFrame == written then
		camera.CFrame = before
	end
	before, written = nil, nil
end

local function unbind()
	if bound then
		RunService:UnbindFromRenderStep(applyName)
		RunService:UnbindFromRenderStep(undoName)
		bound = false
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	trauma = math.max(0, trauma - dt * 1.7)
	clock += dt
	if trauma <= 0 or not camera then
		unbind()
		return
	end
	local amount = math.rad(trauma * trauma * 2.6)
	local pitch = math.noise(clock * 21, 0.5) * amount
	local yaw = math.noise(0.5, clock * 21) * amount
	local roll = math.noise(clock * 21, clock * 21 + 3) * amount * 0.4
	before = camera.CFrame
	camera.CFrame *= CFrame.Angles(pitch, yaw, roll)
	written = camera.CFrame
end

function Shake.Add(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
	if not bound and trauma > 0 then
		bound = true
		RunService:BindToRenderStep(undoName, Enum.RenderPriority.Camera.Value - 2, undo)
		RunService:BindToRenderStep(applyName, Enum.RenderPriority.Camera.Value + 4, step)
	end
end

function Shake.Clear()
	trauma = 0
	undo()
	unbind()
end

return Shake
