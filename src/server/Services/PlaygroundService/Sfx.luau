--!strict

local SoundService = game:GetService("SoundService")
local SoundVariant = require(script.Parent.Parent.Parent.Utils.SoundVariant)
local Types = require(script.Parent.Types)

local Sfx = {}

local function template(context: Types.Context, category: string, key: string): Sound?
	local id = category .. "/" .. key
	local cached = context.Sounds[id]
	if cached or context.Silent[id] then
		return cached
	end
	local library = SoundService:FindFirstChild("Sfx")
	local folder = library and library:FindFirstChild(category)
	local found = folder and folder:FindFirstChild(key)
	if found and found:IsA("Sound") then
		context.Sounds[id] = found
		return found
	end
	context.Silent[id] = true
	return nil
end

local function voice(context: Types.Context, parent: Instance, category: string, key: string): Sound?
	local name = "Sfx" .. key
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Sound") then
		return existing
	end
	local source = template(context, category, key)
	if not source then
		return nil
	end
	local sound = SoundVariant.Clone(source)
	sound.Name = name
	sound.Parent = parent
	return sound
end

function Sfx.Play(
	context: Types.Context,
	parent: Instance,
	category: string,
	key: string,
	volume: number?,
	speed: number?
): Sound?
	local sound = voice(context, parent, category, key)
	local source = template(context, category, key)
	if not sound or not source then
		return nil
	end
	local pick = SoundVariant.Pick(source)
	sound.Looped = false
	sound.SoundId = pick.SoundId
	sound.Volume = volume or pick.Volume
	sound.PlaybackSpeed = speed or 1
	sound.TimePosition = 0
	sound:Play()
	return sound
end

function Sfx.Loop(
	context: Types.Context,
	parent: Instance,
	category: string,
	key: string,
	on: boolean,
	speed: number?
): Sound?
	local sound = if on
		then voice(context, parent, category, key)
		else parent:FindFirstChild("Sfx" .. key) :: Sound?
	if not sound then
		return nil
	end
	sound.Looped = true
	sound.PlaybackSpeed = speed or 1
	if on and not sound.IsPlaying then
		sound:Play()
	elseif not on then
		sound:Stop()
	end
	return sound
end

return Sfx
