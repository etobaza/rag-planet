--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Crumple)
local Crumple = require(ReplicatedStorage.Sandbox.Crumple)
local Wire = require(ReplicatedStorage.Sandbox.Wire)

type Dent = Crumple.Dent

export type Hooks = {
	Fx: any?,
	Audio: any?,
	Shake: (number) -> (),
	Current: () -> Model?,
}

local CrumpleFx = {}

local tune = Config.Fx

local function gain(before: { Dent }, dent: Dent): number
	local depth = dent.Push.Magnitude
	local best, matched = math.huge, 0
	for _, old in before do
		local gap = (old.Point - dent.Point).Magnitude
		if gap < best and gap < math.max(old.Radius, dent.Radius) then
			best, matched = gap, old.Push.Magnitude
		end
	end
	return depth - matched
end

local function play(hooks: Hooks, model: Model, frame: BasePart, dent: Dent, amount: number)
	local world = frame.CFrame * dent.Point
	local out = frame.CFrame:VectorToWorldSpace(-dent.Push.Unit)
	local fx, audio = hooks.Fx, hooks.Audio
	if fx then
		fx:Play(Wire.Spark, world, out, math.clamp(amount * 4, 1, 6))
		fx:Burst(
			"Chips",
			CFrame.lookAlong(world, out),
			math.round(tune.Chips * math.min(amount, 1.5)),
			1,
			frame.Color
		)
		local engine = frame:FindFirstChild("Engine")
		if
			amount >= tune.Steam
			and engine
			and engine:IsA("Attachment")
			and (engine.Position - dent.Point).Magnitude < tune.Engine
		then
			fx:Play(Wire.Steam, engine.WorldPosition, Vector3.yAxis, amount * 2)
		end
	end
	if audio then
		audio:Play(
			"Vehicle/Crunch",
			world,
			math.clamp(amount / 1.5, 0.25, 1),
			1.15 - math.min(amount, 2) * 0.12
		)
	end
	if hooks.Current() == model then
		hooks.Shake(math.clamp(amount * 0.2, 0.05, 0.25))
	end
end

function CrumpleFx.Play(
	hooks: Hooks,
	model: Model,
	frame: BasePart,
	before: { Dent },
	after: { Dent },
	eye: Vector3
)
	if (frame.Position - eye).Magnitude > tune.Range then
		return
	end
	for _, dent in after do
		local amount = gain(before, dent)
		if amount > Config.MinDepth then
			play(hooks, model, frame, dent, amount)
		end
	end
end

return CrumpleFx
