--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Config = require(ReplicatedStorage.Config.Rescue)
local Planet = require(ReplicatedStorage.Config.Planet)
local Bearing = require(ReplicatedStorage.Rescue.Bearing)
local Beacons = require(script.Beacons)

export type Pin = { X: number, Y: number, Angle: number, Edge: boolean, Near: boolean, Text: string }

local RescueController = { Name = "RescueController" }
local player = Players.LocalPlayer
local controllers: { [string]: any } = {}
local connection: RBXScriptConnection? = nil
local beacons: Beacons.State? = nil
local pin = Vide.source(nil :: Pin?)
local tune = Config.Ping
local target: Model? = nil
local gap = 0
local heard: { [Model]: boolean } = {}
local scanAt, markAt = 0, 0
local margin, refresh = 48, 0.08

local function eye(): Vector3
	local character = player.Character
	local root = character and character.PrimaryPart
	if root then
		return root.Position
	end
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function head(model: Model): Vector3?
	local root = model.PrimaryPart
	return if root then root.Position + Vector3.yAxis * 3 else nil
end

local function scan(from: Vector3)
	local best: Model?, distance = nil, tune.Range
	local sandbox = workspace:FindFirstChild("Sandbox")
	local folder = sandbox and sandbox:FindFirstChild("Npcs")
	local wanted = controllers.DataController:Get({ "Settings", "AccidentPing" }) ~= false
	if folder and wanted then
		for _, model in folder:GetChildren() do
			local point = model:GetAttribute("Alert") == true and model:IsA("Model") and head(model)
			local away = if point then (point - from).Magnitude else math.huge
			if away < distance then
				best, distance = model :: Model, away
			end
		end
	end
	for model in heard do
		if model ~= best and model:GetAttribute("Alert") ~= true then
			heard[model] = nil
		end
	end
	if best and not heard[best] then
		heard[best] = true
		controllers.AudioController:Play("Rescue/Ping")
	end
	target, gap = best, distance
	if not best and pin() then
		pin(nil)
	end
end

local function mark(camera: Camera)
	local model = target
	local point = model and head(model)
	if not point then
		pin(nil)
		return
	end
	local inset = GuiService:GetGuiInset()
	local spot = Bearing.Project(camera.CFrame, camera.FieldOfView, camera.ViewportSize, inset, point, margin)
	pin({
		X = spot.X,
		Y = spot.Y,
		Angle = spot.Angle,
		Edge = spot.Edge,
		Near = gap <= tune.Marker,
		Text = `{math.round(gap / Planet.SurfaceScale)} m`,
	})
end

local function step()
	local clock = os.clock()
	local from = eye()
	if beacons then
		Beacons.Step(beacons, clock, from)
	end
	if clock >= scanAt then
		scanAt = clock + tune.Scan
		scan(from)
	end
	local camera = workspace.CurrentCamera
	if target and camera and clock >= markAt then
		markAt = clock + refresh
		mark(camera)
	end
end

function RescueController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function RescueController.Start(_self: any)
	beacons = Beacons.New(controllers.AudioController)
	connection = RunService.Heartbeat:Connect(step)
end

function RescueController.Destroy(_self: any)
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if beacons then
		Beacons.Destroy(beacons)
		beacons = nil
	end
	table.clear(heard)
	target = nil
	pin(nil)
end

function RescueController.GetPin(_self: any): Pin?
	return pin()
end

return RescueController
