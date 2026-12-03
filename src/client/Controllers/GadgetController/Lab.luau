--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Out = require(script.Parent.Out)
local Types = require(script.Parent.Types)
local Visuals = require(script.Parent.Visuals)

type State = Types.State

local Lab = {}
local modes = Gadgets.Lab
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

Lab.Verbs = table.freeze({
	[modes.Spawn] = "Spawn",
	[modes.Launch] = "Launch",
	[modes.Explode] = "Explode",
	[modes.Heal] = "Heal",
	[modes.Delete] = "Delete",
	[modes.Barrel] = "Barrel",
})

local colors: { [number]: Color3 } = {
	[modes.Spawn] = Color3.fromRGB(120, 220, 255),
	[modes.Launch] = Color3.fromRGB(255, 220, 90),
	[modes.Explode] = Color3.fromRGB(255, 120, 60),
	[modes.Heal] = Color3.fromRGB(150, 240, 180),
	[modes.Delete] = Color3.fromRGB(255, 80, 80),
	[modes.Barrel] = Color3.fromRGB(200, 70, 50),
}

function Lab.Click(state: State): boolean
	local mode = state.Mode
	if mode == 0 then
		return false
	end
	local wait = if mode == modes.Spawn then Config.Lab.Spawn else Config.Lab.Click
	if state.Now - state.LabAt < wait then
		Out.Notice(state, "Wait a moment")
		return true
	end
	local context = state.Controllers.SandboxController:GetContext()
	local origin, direction = context.Aim()
	local character = state.Player.Character
	params.FilterDescendantsInstances = if character then { character, state.Folder } else { state.Folder }
	local hit = workspace:Raycast(origin, direction * Config.Lab.Reach, params)
	if not hit then
		Out.Sound(state, "UI", "Error", nil)
		return true
	end
	if mode == modes.Barrel and not Site.Inside(hit.Position, 40) then
		Out.Notice(state, "Barrels stay in the park")
		Out.Sound(state, "UI", "Error", nil)
		return true
	end
	state.LabAt = state.Now
	Packets.LabClick:Fire(mode, hit.Instance, hit.Position)
	Visuals.Ring(
		state,
		CFrame.lookAlong(hit.Position + hit.Normal * 0.2, hit.Normal),
		0.5,
		3,
		0.3,
		colors[mode] or Color3.new(1, 1, 1)
	)
	Out.Sound(state, "UI", "Click", nil)
	return true
end

return Lab
