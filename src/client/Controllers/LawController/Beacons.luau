--!strict

local Pace = require(script.Parent.Parent.FlightController.Pace)

type Unit = {
	Model: Model,
	Chassis: BasePart,
	Red: { BasePart },
	Blue: { BasePart },
	Lit: boolean,
	Siren: string?,
	Voice: Sound?,
	Gap: number,
}
export type State = {
	Controllers: { [string]: any },
	Units: { [Model]: Unit },
	ScanAt: number,
	BlinkAt: number,
	Blink: boolean,
	Near: { Unit },
}

local Beacons = {}
local bright =
	table.freeze({ LightRed = Color3.fromRGB(255, 60, 50), LightBlue = Color3.fromRGB(70, 130, 255) })
local dim = table.freeze({ LightRed = Color3.fromRGB(96, 26, 24), LightBlue = Color3.fromRGB(28, 46, 100) })
local reach, pace = 520, 8
local voices = table.freeze({ 2, 3, 4 })

function Beacons.New(controllers: { [string]: any }): State
	return { Controllers = controllers, Units = {}, ScanAt = 0, BlinkAt = 0, Blink = false, Near = {} }
end

local function lamps(unit: Unit, red: boolean, blue: boolean)
	for _, part in unit.Red do
		part.Material = if red then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if red then bright.LightRed else dim.LightRed
	end
	for _, part in unit.Blue do
		part.Material = if blue then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if blue then bright.LightBlue else dim.LightBlue
	end
end

local function drop(state: State, unit: Unit)
	state.Units[unit.Model] = nil
	if unit.Voice then
		state.Controllers.AudioController:Stop(unit.Voice)
	end
	if unit.Model.Parent then
		lamps(unit, false, false)
	end
end

local function collect(unit: Unit)
	table.clear(unit.Red)
	table.clear(unit.Blue)
	for _, part in unit.Model:GetChildren() do
		if part:IsA("BasePart") and part.Name == "LightRed" then
			table.insert(unit.Red, part)
		elseif part:IsA("BasePart") and part.Name == "LightBlue" then
			table.insert(unit.Blue, part)
		end
	end
end

local function scan(state: State, eye: Vector3)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local folder = sandbox and sandbox:FindFirstChild("Vehicles")
	for _, unit in state.Units do
		if unit.Model.Parent ~= folder or unit.Model:GetAttribute("Law") == nil then
			drop(state, unit)
		end
	end
	if not folder then
		return
	end
	for _, model in folder:GetChildren() do
		local chassis = if model:IsA("Model") then model.PrimaryPart else nil
		if not model:IsA("Model") or not chassis or model:GetAttribute("Law") == nil then
			continue
		end
		local unit = state.Units[model]
		if not unit then
			unit = {
				Model = model,
				Chassis = chassis,
				Red = {},
				Blue = {},
				Lit = false,
				Siren = nil,
				Voice = nil,
				Gap = math.huge,
			}
			state.Units[model] = unit
		end
		if #unit.Red + #unit.Blue == 0 then
			collect(unit)
		end
		local siren = model:GetAttribute("Siren")
		local wrecked = model:GetAttribute("Wrecked") == true
		unit.Lit = model:GetAttribute("Lights") == true and not wrecked
		unit.Siren = if type(siren) == "string" and not wrecked then siren else nil
		unit.Gap = (chassis.Position - eye).Magnitude
		if not unit.Lit then
			lamps(unit, false, false)
		end
	end
	local audio = state.Controllers.AudioController
	local near = state.Near
	table.clear(near)
	for _, unit in state.Units do
		local moving = unit.Chassis.AssemblyLinearVelocity.Magnitude > pace
		if unit.Siren and moving and unit.Gap < reach then
			table.insert(near, unit)
		end
	end
	table.sort(near, function(a: Unit, b: Unit): boolean
		return a.Gap < b.Gap
	end)
	local room = voices[Pace.Tier()]
	for _, unit in state.Units do
		local kept = (table.find(near, unit) or room + 1) <= room
		if kept and unit.Siren and not unit.Voice then
			unit.Voice = audio:Drone("Law/" .. unit.Siren, unit.Chassis, 1, 1)
		elseif not kept and unit.Voice then
			audio:Stop(unit.Voice)
			unit.Voice = nil
		end
	end
end

function Beacons.Step(state: State, clock: number)
	if clock >= state.ScanAt then
		state.ScanAt = clock + 0.5
		local camera = workspace.CurrentCamera
		scan(state, if camera then camera.CFrame.Position else Vector3.zero)
	end
	if clock < state.BlinkAt then
		return
	end
	state.BlinkAt = clock + 0.22
	state.Blink = not state.Blink
	for _, unit in state.Units do
		if unit.Lit then
			lamps(unit, state.Blink, not state.Blink)
		end
	end
end

function Beacons.Destroy(state: State)
	for _, unit in state.Units do
		drop(state, unit)
	end
end

return Beacons
