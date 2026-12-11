--!strict

local Pace = require(script.Parent.Parent.FlightController.Pace)

type Lamp = { Part: BasePart, Color: Color3, Even: boolean }
type Unit = {
	Model: Model,
	Chassis: BasePart,
	Lamps: { Lamp },
	Lit: boolean,
	Siren: string?,
	Voice: Sound?,
	Gap: number,
}
export type State = {
	Audio: any,
	Units: { [Model]: Unit },
	ScanAt: number,
	BlinkAt: number,
	Blink: boolean,
	Near: { Unit },
}

local Beacons = {}
local reach, pace, blink = 520, 8, 0.25
local voices = table.freeze({ 1, 2, 3 })
local black = Color3.new(0, 0, 0)
local bright =
	table.freeze({ LightRed = Color3.fromRGB(255, 60, 50), LightBlue = Color3.fromRGB(70, 130, 255) })

function Beacons.New(audio: any): State
	return { Audio = audio, Units = {}, ScanAt = 0, BlinkAt = 0, Blink = false, Near = {} }
end

local function lamps(unit: Unit, phase: boolean?)
	for _, lamp in unit.Lamps do
		local on = phase ~= nil and lamp.Even == phase
		lamp.Part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		lamp.Part.Color = if on then lamp.Color else lamp.Color:Lerp(black, 0.6)
	end
end

local function drop(state: State, unit: Unit)
	state.Units[unit.Model] = nil
	if unit.Voice then
		state.Audio:Stop(unit.Voice)
	end
	if unit.Model.Parent then
		lamps(unit, nil)
	end
end

local function collect(model: Model): { Lamp }
	local found: { Lamp } = {}
	local names: { string } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and string.sub(part.Name, 1, 5) == "Light" then
			table.insert(found, { Part = part, Color = bright[part.Name] or part.Color, Even = false })
			if not table.find(names, part.Name) then
				table.insert(names, part.Name)
			end
		end
	end
	table.sort(names)
	for _, lamp in found do
		lamp.Even = (table.find(names, lamp.Part.Name) or 1) % 2 == 0
	end
	return found
end

local function scan(state: State, eye: Vector3)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local folder = sandbox and sandbox:FindFirstChild("Vehicles")
	for _, unit in state.Units do
		if unit.Model.Parent ~= folder or unit.Model:GetAttribute("Rescue") ~= true then
			drop(state, unit)
		end
	end
	if not folder then
		return
	end
	for _, model in folder:GetChildren() do
		local chassis = if model:IsA("Model") then model.PrimaryPart else nil
		if not model:IsA("Model") or not chassis or model:GetAttribute("Rescue") ~= true then
			continue
		end
		local unit = state.Units[model]
		if not unit then
			unit = {
				Model = model,
				Chassis = chassis,
				Lamps = collect(model),
				Lit = false,
				Siren = nil,
				Voice = nil,
				Gap = math.huge,
			}
			state.Units[model] = unit
		end
		local siren = model:GetAttribute("Siren")
		local wrecked = model:GetAttribute("Wrecked") == true
		local lit = model:GetAttribute("Lights") == true and not wrecked
		if unit.Lit and not lit then
			lamps(unit, nil)
		end
		unit.Lit = lit
		unit.Siren = if type(siren) == "string" and not wrecked then siren else nil
		unit.Gap = (chassis.Position - eye).Magnitude
	end
	local near = state.Near
	table.clear(near)
	for _, unit in state.Units do
		if unit.Siren and unit.Gap < reach and unit.Chassis.AssemblyLinearVelocity.Magnitude > pace then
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
			unit.Voice = state.Audio:Drone("Rescue/" .. unit.Siren, unit.Chassis, 1, 1)
		elseif not kept and unit.Voice then
			state.Audio:Stop(unit.Voice)
			unit.Voice = nil
		end
	end
end

function Beacons.Step(state: State, clock: number, eye: Vector3)
	if clock >= state.ScanAt then
		state.ScanAt = clock + 0.5
		scan(state, eye)
	end
	if clock < state.BlinkAt or next(state.Units) == nil then
		return
	end
	state.BlinkAt = clock + blink
	state.Blink = not state.Blink
	for _, unit in state.Units do
		if unit.Lit and unit.Gap < reach then
			lamps(unit, state.Blink)
		end
	end
end

function Beacons.Destroy(state: State)
	for _, unit in state.Units do
		drop(state, unit)
	end
end

return Beacons
