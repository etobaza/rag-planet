--!strict

local Types = require(script.Parent.Types)

type State = Types.State

local Out = {}

function Out.Burst(
	state: State,
	name: string,
	at: Vector3,
	direction: Vector3?,
	count: number,
	scale: number?,
	color: Color3?
)
	local look = if direction and direction.Magnitude > 0.01 then direction else Vector3.yAxis
	state.Controllers.FxController:Burst(name, CFrame.lookAlong(at, look), count, scale, color)
end

function Out.Hold(state: State, name: string, host: Instance, rate: number?): any
	return state.Controllers.FxController:Hold(name, host, nil, rate)
end

function Out.Free(state: State, slot: any)
	if slot then
		state.Controllers.FxController:Free(slot)
	end
end

function Out.Sound(
	state: State,
	category: string,
	key: string,
	at: (BasePart | Attachment | Vector3)?,
	volume: number?,
	pitch: number?
): Sound?
	return state.Controllers.AudioController:Play(category, key, at, { Volume = volume, Pitch = pitch })
end

function Out.Loop(
	state: State,
	category: string,
	key: string,
	at: (BasePart | Attachment | Vector3)?,
	volume: number?,
	pitch: number?
): () -> ()
	return state.Controllers.AudioController:Loop(category .. "/" .. key, at, volume, pitch)
end

function Out.Stop(_state: State, stop: (() -> ())?)
	if stop then
		stop()
	end
end

function Out.Shake(state: State, trauma: number)
	if trauma > 0.01 then
		state.Controllers.SandboxController:Shake(trauma)
	end
end

function Out.Punch(state: State, degrees: number)
	if degrees > 0.05 then
		state.Controllers.SandboxController:GetContext().Feedback.Punch(degrees)
	end
end

function Out.Notice(state: State, text: string)
	state.Controllers.UIController:Toast(text, "Info")
end

function Out.Near(state: State, at: Vector3, range: number): number
	local camera = workspace.CurrentCamera
	if not camera then
		return 0
	end
	local _ = state
	return math.clamp(1 - (camera.CFrame.Position - at).Magnitude / range, 0, 1)
end

return Out
