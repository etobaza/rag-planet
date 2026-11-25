--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Out = require(script.Parent.Out)
local Types = require(script.Parent.Types)
local Visuals = require(script.Parent.Visuals)

type State = Types.State

local Remote = {}
local streams: { [string]: string } = {
	Flamethrower = "FlameJet",
	BoilingWater = "WaterJet",
	FreezeRay = "FrostJet",
}
local loops: { [string]: { string } } = {
	Flamethrower = { "Element", "Flamethrower" },
	BoilingWater = { "Element", "Pour" },
	FreezeRay = { "Element", "FreezeRay" },
	Laser = { "Gadget", "LaserLoop" },
	GrowthRay = { "Gadget", "RayLoop" },
	ShrinkRay = { "Gadget", "RayLoop" },
	GravityGun = { "Gadget", "GravityHum" },
	Magnet = { "Gadget", "MagnetHum" },
}

local function muzzle(character: Model): Attachment?
	local found = character:FindFirstChild("Muzzle", true)
	if found and found:IsA("Attachment") then
		return found
	end
	local hand = character:FindFirstChild("RightHand")
	if hand then
		local grip = hand:FindFirstChild("GadgetGrip")
		if grip and grip:IsA("Attachment") then
			return grip
		end
	end
	return nil
end

local function stop(state: State, character: Model)
	local entry = state.Remotes[character]
	if not entry then
		return
	end
	state.Remotes[character] = nil
	Visuals.Free(state, entry.Ray)
	Out.Free(state, entry.Slot)
	Out.Stop(state, entry.Loop)
end

local function changed(state: State, character: Model)
	local point = character:GetAttribute("Beam")
	if typeof(point) ~= "Vector3" then
		stop(state, character)
		return
	end
	local entry = state.Remotes[character]
	if entry then
		entry.Point = point
		return
	end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - point).Magnitude > Config.FxRange then
		return
	end
	local id = character:GetAttribute("Tool")
	local tool = if type(id) == "number" then Tools.Get(id) else nil
	if not tool then
		return
	end
	local key = tool.Key
	local nozzle = muzzle(character)
	local slot = if nozzle and streams[key] then Out.Hold(state, streams[key], nozzle) else nil
	local loop = loops[key]
	local ray = if Gadgets.Beams[key] then Visuals.Ray(state, key) else nil
	if ray and nozzle then
		Visuals.Aim(ray, nozzle.WorldPosition, point, state.Now)
	end
	state.Remotes[character] = {
		Ray = ray,
		Slot = slot,
		Loop = if loop and nozzle then Out.Loop(state, loop[1], loop[2], nozzle) else nil,
		Point = point,
		Muzzle = nozzle,
	}
end

function Remote.Watch(state: State, character: Model): RBXScriptConnection?
	if character == state.Player.Character then
		return nil
	end
	return character:GetAttributeChangedSignal("Beam"):Connect(function()
		changed(state, character)
	end)
end

function Remote.Forget(state: State, character: Model)
	stop(state, character)
end

function Remote.Step(state: State, dt: number)
	for character, entry in state.Remotes do
		local nozzle = entry.Muzzle
		if not character.Parent or not nozzle or not nozzle.Parent then
			stop(state, character)
			continue
		end
		local ray = entry.Ray
		if ray then
			local current = ray.To.Position
			local goal = current:Lerp(entry.Point, math.min(1, dt * 14))
			Visuals.Aim(ray, nozzle.WorldPosition, goal, state.Now)
		end
	end
end

function Remote.Clear(state: State)
	for character in state.Remotes do
		stop(state, character)
	end
end

return Remote
