--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Boats = require(ReplicatedStorage.Config.Boats)
local Sail = require(ReplicatedStorage.Sandbox.Sail)
local Pace = require(script.Parent.Parent.FlightController.Pace)

type Slot = { Emitter: ParticleEmitter }
type Boat = {
	Model: Model,
	Bow: CFrame,
	Stern: CFrame,
	Spray: Slot?,
	Wash: Slot?,
	Marked: number,
	Slapped: number,
}
export type Hooks = { Fx: any, Audio: any, Ui: any }

local Helm = {}
local wake, slap = Boats.Wake, Boats.Slap
local level = Sail.Level
local boats: { [Model]: Boat } = {}
local hooks: Hooks? = nil
local helmed: Model? = nil
local hintedAt = -math.huge
local budget = { 2, 4, 6 }
local hints = {
	[Enum.PreferredInput.Touch] = "Pedals throttle, the stick steers. Leave beside a pontoon to step ashore",
	[Enum.PreferredInput.Gamepad] = "R2 and L2 throttle, the left stick steers. B leaves beside a pontoon",
	[Enum.PreferredInput.KeyboardAndMouse] = "W and S throttle, A and D steer. E leaves beside a pontoon",
}

local function free(slot: Slot?)
	if slot and hooks then
		hooks.Fx:Free(slot)
	end
end

local function stream(slot: Slot?, chassis: BasePart, offset: CFrame, rate: number): Slot?
	if rate < 1 or not hooks then
		free(slot)
		return nil
	end
	if not slot then
		return hooks.Fx:Hold("Spray", chassis, offset, rate)
	end
	local emitter = slot.Emitter
	if math.abs(emitter.Rate - rate) > rate * 0.15 then
		emitter.Rate = rate
	end
	return slot
end

local function quiet(boat: Boat)
	free(boat.Spray)
	free(boat.Wash)
	boat.Spray, boat.Wash = nil, nil
end

function Helm.Start(given: Hooks)
	hooks = given
end

function Helm.Add(model: Model)
	local row, spec = Sail.Spec(model)
	if not row or not spec then
		return
	end
	local line = spec.Draft + spec.Points[1][2] - row.Chassis[4]
	boats[model] = {
		Model = model,
		Bow = CFrame.new(0, line, -spec.Length * 0.28) * CFrame.Angles(math.rad(35), 0, 0),
		Stern = CFrame.new(0, line, spec.Prop[3] + 0.5) * CFrame.Angles(math.rad(60), 0, 0),
		Spray = nil,
		Wash = nil,
		Marked = 0,
		Slapped = 0,
	}
end

function Helm.Remove(model: Model)
	local boat = boats[model]
	if boat then
		quiet(boat)
		boats[model] = nil
	end
end

local function hint(driven: Model?)
	if driven == helmed then
		return
	end
	helmed = driven
	local now = os.clock()
	if not driven or not boats[driven] or not hooks or not hooks.Ui or now - hintedAt < 60 then
		return
	end
	hintedAt = now
	hooks.Ui:Toast(
		hints[UserInputService.PreferredInput] or hints[Enum.PreferredInput.KeyboardAndMouse],
		"Info",
		"Helm"
	)
end

local function float(model: Model, chassis: BasePart)
	if chassis:IsGrounded() or chassis.ReceiveAge ~= 0 then
		return
	end
	local hull = Sail.Bind(model)
	if hull and os.clock() - hull.Applied > 0.1 then
		Sail.Park(hull)
	end
end

local function knock(boat: Boat, chassis: BasePart, clock: number)
	local hull = Sail.Live(boat.Model)
	local hit = hull and hull.State.Slap or 0
	if hit < slap.Speed or clock - boat.Slapped < slap.Gap or not hooks then
		return
	end
	boat.Slapped = clock
	local power = math.clamp(hit / (slap.Speed * 2), 0.4, 1)
	if hooks.Audio then
		hooks.Audio:Play("Vehicle/HullSlap", chassis, power, 0.9 + math.random() * 0.2)
	end
	hooks.Fx:Burst("Spray", chassis.CFrame * boat.Bow, 3, power)
end

function Helm.Step(eye: Vector3, driven: Model?)
	hint(driven)
	local clock, now = os.clock(), workspace:GetServerTimeNow()
	local tier = Pace.Tier()
	local room = budget[tier] or 2
	for model, boat in boats do
		local chassis = model.PrimaryPart
		if not chassis or not model.Parent then
			continue
		end
		if model ~= driven then
			float(model, chassis)
		end
		local gap = (chassis.Position - eye).Magnitude
		local line = chassis.CFrame * boat.Bow
		local wet = math.abs(line.Y - level) < 3
		local speed = math.abs(chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector))
		if gap > wake.Reach or not wet or room <= 0 then
			quiet(boat)
			continue
		end
		room -= 1
		local share = math.clamp(speed / wake.Speed, 0, 1)
		if speed > 6 and clock - boat.Marked >= wake.Every then
			boat.Marked = clock
			Sail.Mark(model, (chassis.CFrame * boat.Stern).Position, share, now)
		end
		local scale = if tier == 1 then 0.5 else 1
		boat.Spray = stream(boat.Spray, chassis, boat.Bow, if speed > 10 then share * 34 * scale else 0)
		boat.Wash = stream(boat.Wash, chassis, boat.Stern, if speed > 3 then (6 + share * 20) * scale else 0)
		knock(boat, chassis, clock)
	end
end

function Helm.Clear()
	for _, boat in boats do
		quiet(boat)
	end
	table.clear(boats)
	helmed = nil
end

return Helm
