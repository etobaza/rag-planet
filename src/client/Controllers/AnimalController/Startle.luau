--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalSenses = require(ReplicatedStorage.Config.AnimalSenses)
local Packets = require(ReplicatedStorage.Packets)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Expression = require(script.Parent.Expression)
local Types = require(script.Parent.Types)

type View = Types.View

local Startle = {}
local jolt = AnimalSenses.Jolt
local wires: { [number]: AnimalSenses.Cue } = {}
for name, row in AnimalSenses.Wires :: { [string]: AnimalSenses.Cue } do
	wires[(Wire :: any)[name]] = row
end
local Cue = table.freeze({ Horn = 2, Bell = 3, Crash = 4, Wreck = 5 })
local vehicleCues: { [number]: number } =
	{ [Cue.Horn] = 0.6, [Cue.Bell] = 0.3, [Cue.Crash] = 0.9, [Cue.Wreck] = 1.2 }

local function near(views: { View }, at: Vector3, loud: number)
	local radius = jolt.Reach + jolt.PerLoud * loud
	local now = os.clock()
	for _, view in views do
		if view.Shown then
			local distance = (view.Root.Position - at).Magnitude
			if distance < radius then
				Expression.Kick(view, jolt.Gain * loud * (1 - distance / radius), now)
			end
		end
	end
end

function Startle.Connect(views: { View }): { any }
	local function visit(kind: number, at: Vector3, _direction: Vector3, amount: number)
		local row = wires[kind]
		if row then
			near(views, at, math.clamp(amount / row.Amount, 0.3, 1.5))
		end
	end
	return {
		Packets.SandboxFx.OnClientEvent:Connect(function(bytes: buffer)
			if #views > 0 then
				Wire.Decode(bytes, visit)
			end
		end),
		Packets.SandboxShot.OnClientEvent:Connect(function(_id: number, _shooter: Instance?, origin: Vector3)
			near(views, origin, 0.7)
		end),
		Packets.VehicleCue.OnClientEvent:Connect(function(code: number, _model: Instance?, point: Vector3)
			local loud = vehicleCues[code]
			if loud then
				near(views, point, loud)
			end
		end),
	}
end

return Startle
