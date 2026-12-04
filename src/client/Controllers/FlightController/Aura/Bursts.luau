--!strict

local Aim = require(script.Parent.Aim)
local Recipes = require(script.Parent.Recipes)
local Sounds = require(script.Parent.Sounds)

export type Bank = {
	Root: BasePart,
	Emitters: { [string]: { ParticleEmitter } },
	Nozzles: { [string]: { Attachment } },
	Next: { [string]: number },
	Used: { [ParticleEmitter]: number },
	Voices: { [string]: { Sounds.Voice } },
	Turn: { [string]: number },
	Frame: number,
	Scale: number,
	Eye: Vector3,
}

local Bursts = {}
local reach = 3200
local rubble = Color3.fromRGB(176, 170, 162)
local dust = Color3.fromRGB(212, 202, 186)
local shots: { [string]: { number } } = {
	Boom = { 3, 160, 4200 },
	Ignite = { 2, 40, 900 },
	Slam = { 2, 80, 2200 },
	Smash = { 3, 40, 900 },
}

function Bursts.New(root: BasePart): Bank
	local bank: Bank = {
		Root = root,
		Emitters = {},
		Nozzles = {},
		Next = {},
		Used = {},
		Voices = {},
		Turn = {},
		Frame = 0,
		Scale = 1,
		Eye = Vector3.zero,
	}
	for name, recipe in Recipes.Burst do
		local emitters, nozzles = {}, {}
		for index = 1, recipe.Count or 2 do
			local nozzle = Instance.new("Attachment")
			nozzle.Name = name
			nozzle.Parent = root
			emitters[index], nozzles[index] = Recipes.Forge(recipe, nozzle, name), nozzle
		end
		bank.Emitters[name], bank.Nozzles[name], bank.Next[name] = emitters, nozzles, 1
	end
	for key, spec in shots do
		local voices: { Sounds.Voice } = {}
		for index = 1, spec[1] do
			local holder = Instance.new("Attachment")
			holder.Name = key
			holder.Parent = root
			local voice = Sounds.Make(key, holder, spec[2], spec[3], index)
			if voice then
				table.insert(voices, voice)
			end
		end
		bank.Voices[key], bank.Turn[key] = voices, 1
	end
	return bank
end

function Bursts.Emit(
	bank: Bank,
	kind: string,
	frame: CFrame,
	count: number,
	speed: number?,
	tint: Color3?
): boolean
	local emitters = bank.Emitters[kind]
	local index = bank.Next[kind]
	local emitter = emitters[index]
	if bank.Used[emitter] == bank.Frame then
		return false
	end
	local recipe = Recipes.Burst[kind]
	local carry = recipe.Carry
	bank.Used[emitter] = bank.Frame
	bank.Next[kind] = index % #emitters + 1
	bank.Nozzles[kind][index].WorldCFrame = frame
	if carry and speed then
		emitter.Speed = NumberRange.new(carry[1] * speed, carry[2] * speed)
	end
	if tint then
		emitter.Color = ColorSequence.new(tint)
	end
	emitter:Emit(if recipe.Exact then count else math.max(1, math.round(count * bank.Scale)))
	return true
end

function Bursts.Play(bank: Bank, key: string, at: Vector3, volume: number, pitch: number)
	local voices = bank.Voices[key]
	if #voices == 0 then
		return
	end
	local turn = bank.Turn[key]
	bank.Turn[key] = turn % #voices + 1
	local voice = voices[turn]
	local holder = voice.Sound.Parent :: Attachment
	holder.WorldPosition = at
	Sounds.Fire(voice, volume, pitch)
end

function Bursts.Boom(bank: Bank, at: Vector3, forward: Vector3)
	Bursts.Play(bank, "Boom", at, 1, 1)
	if (at - bank.Eye).Magnitude > reach then
		return
	end
	Bursts.Emit(bank, "Ring", Aim.Facing(at, forward), 1)
	Bursts.Emit(bank, "Ring", Aim.Facing(at - forward * 6, forward), 1)
	Bursts.Emit(bank, "Flash", CFrame.new(at), 1)
	Bursts.Emit(bank, "Cloud", Aim.Around(at - forward * 3, forward), 22)
end

function Bursts.Ignite(bank: Bank, at: Vector3, forward: Vector3, ground: Vector3?)
	Bursts.Play(bank, "Ignite", at, 1, 1)
	if (at - bank.Eye).Magnitude > reach then
		return
	end
	Bursts.Emit(bank, "Ring", Aim.Facing(at - forward * 2, forward), 1)
	Bursts.Emit(bank, "Puff", Aim.Around(at - forward * 2, forward), 12)
	if ground then
		Bursts.Emit(bank, "Spread", Aim.Around(ground + Vector3.yAxis * 2, Vector3.yAxis), 12)
		Bursts.Emit(bank, "Shock", CFrame.new(ground + Vector3.yAxis), 1)
	end
end

function Bursts.Slam(bank: Bank, at: Vector3, strength: number, wet: boolean)
	Bursts.Play(bank, "Slam", at, 0.45 + 0.55 * strength, 1.1 - 0.25 * strength)
	if (at - bank.Eye).Magnitude > reach then
		return
	end
	local floor = Aim.Around(at + Vector3.yAxis * 5, Vector3.yAxis)
	Bursts.Emit(bank, "Shock", CFrame.new(at + Vector3.yAxis), 1)
	Bursts.Emit(bank, "Flash", CFrame.new(at + Vector3.yAxis * 4), 1)
	if wet then
		Bursts.Emit(bank, "Column", floor, math.round(3 + 5 * strength))
		Bursts.Emit(bank, "Splash", floor, math.round(10 + 20 * strength))
		Bursts.Emit(bank, "Cloud", floor, math.round(10 + 14 * strength))
		return
	end
	Bursts.Emit(bank, "Spread", floor, math.round(10 + 24 * strength))
	Bursts.Emit(bank, "Chunks", floor, math.round(6 + 16 * strength))
	Bursts.Emit(bank, "Sparks", floor, math.round(4 + 10 * strength))
	if strength > 0.4 then
		Bursts.Emit(bank, "Billow", floor, if strength > 0.75 then 3 else 2)
	end
end

function Bursts.Smash(bank: Bank, at: Vector3, strength: number)
	Bursts.Play(bank, "Smash", at, 0.5 + 0.5 * strength, 1)
	if (at - bank.Eye).Magnitude > reach then
		return
	end
	local frame = Aim.Around(at, Vector3.yAxis)
	Bursts.Emit(bank, "Flash", CFrame.new(at), 1)
	Bursts.Emit(bank, "Chunks", frame, math.round(8 + 14 * strength))
	Bursts.Emit(bank, "Sparks", frame, math.round(6 + 10 * strength))
	Bursts.Emit(bank, "Spread", frame, math.round(6 + 10 * strength))
end

local function spray(bank: Bank, frame: CFrame, speed: number, amount: number, wall: Color3)
	Bursts.Emit(bank, "Shrapnel", frame, math.round(8 + 16 * amount), speed, rubble:Lerp(wall, 0.5))
	Bursts.Emit(bank, "Splinters", frame, math.round(5 + 8 * amount), speed)
	Bursts.Emit(bank, "Tracers", frame, math.round(3 + 7 * amount), speed)
	Bursts.Emit(bank, "Gust", frame, math.round(3 + 4 * amount), speed, dust:Lerp(wall, 0.35))
end

function Bursts.Breach(
	bank: Bank,
	at: Vector3,
	forward: Vector3,
	speed: number,
	strength: number,
	wall: Color3
)
	Bursts.Play(bank, "Smash", at, 0.5 + 0.5 * strength, 1)
	Bursts.Emit(bank, "Flash", CFrame.new(at - forward * 2), 1)
	Bursts.Emit(bank, "Shock", Aim.Around(at - forward * 2, -forward), 1)
	Bursts.Emit(bank, "Spread", Aim.Around(at - forward * 3, forward), math.round(5 + 9 * strength))
	spray(bank, Aim.Around(at, forward), speed, strength, wall)
end

function Bursts.Burstout(
	bank: Bank,
	at: Vector3,
	forward: Vector3,
	speed: number,
	strength: number,
	wall: Color3
)
	Bursts.Play(bank, "Smash", at, 0.3 + 0.4 * strength, 1.2)
	Bursts.Emit(bank, "Shock", Aim.Around(at + forward * 2, forward), 1)
	Bursts.Emit(bank, "Spread", Aim.Around(at + forward * 3, forward), math.round(5 + 9 * strength))
	spray(bank, Aim.Around(at, forward), speed, strength * 1.2, wall)
end

function Bursts.Plough(bank: Bank, at: Vector3, forward: Vector3, speed: number, wall: Color3)
	Bursts.Emit(bank, "Gust", Aim.Around(at, forward), 1, speed, dust:Lerp(wall, 0.35))
end

return table.freeze(Bursts)
