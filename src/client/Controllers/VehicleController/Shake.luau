--!strict

local RunService = game:GetService("RunService")

local Shake = {
	Stiffness = 220,
	Damping = 18,
	Kick = 0.6,
}

local applyName = "VehicleShake"
local undoName = "VehicleShakeUndo"
local trauma = 0
local bound = false
local clock = 0
local nod, nodSpeed = 0, 0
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

local function settle(dt: number): boolean
	local step = math.min(dt, 0.05)
	nodSpeed -= (Shake.Stiffness * nod + Shake.Damping * nodSpeed) * step
	nod += nodSpeed * step
	if math.abs(nod) < 1e-4 and math.abs(nodSpeed) < 1e-3 then
		nod, nodSpeed = 0, 0
		return true
	end
	return false
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	trauma = math.max(0, trauma - dt * 1.7)
	clock += dt
	local still = settle(dt)
	if (trauma <= 0 and still) or not camera then
		unbind()
		return
	end
	local amount = math.rad(trauma * trauma * 2.6)
	local pitch = math.noise(clock * 21, 0.5) * amount + nod
	local yaw = math.noise(0.5, clock * 21) * amount
	local roll = math.noise(clock * 21, clock * 21 + 3) * amount * 0.4
	before = camera.CFrame
	camera.CFrame *= CFrame.Angles(pitch, yaw, roll)
	written = camera.CFrame
end

local function bind()
	if not bound then
		bound = true
		RunService:BindToRenderStep(undoName, Enum.RenderPriority.Camera.Value - 2, undo)
		RunService:BindToRenderStep(applyName, Enum.RenderPriority.Camera.Value + 4, step)
	end
end

function Shake.Add(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
	if trauma > 0 then
		bind()
	end
end

function Shake.Bump(speed: number)
	nodSpeed = math.clamp(nodSpeed + speed, -Shake.Kick, Shake.Kick)
	if nodSpeed ~= 0 then
		bind()
	end
end

function Shake.Clear()
	trauma = 0
	nod, nodSpeed = 0, 0
	undo()
	unbind()
end

return Shake
