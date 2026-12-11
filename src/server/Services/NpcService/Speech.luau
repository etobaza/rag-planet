--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

local Speech = {}
local random = Random.new()
local serial = 0
local runs: { [string]: boolean } = {
	Help = true,
	Hurt = true,
	Agony = true,
	Held = true,
	Bleeding = true,
	Dying = true,
	Fire = true,
	Drown = true,
	Stuck = true,
	Crawl = true,
	Choke = true,
	Cold = true,
	Carried = true,
	Panic = true,
}
local negative: { [string]: boolean } = {
	Calm = false,
	Greet = false,
	GreetWarm = false,
	Dance = false,
	Cheer = false,
	Laugh = false,
	Joke = false,
	Sing = false,
	Victory = false,
}

local urgent: { [string]: boolean } = {
	LimbLost = true,
	Scared = true,
	Startle = true,
	Witness = true,
	Beg = true,
	Weapon = true,
	Flying = true,
	Frozen = true,
	Revived = true,
	Trip = true,
	Fear = true,
	Warn = true,
	Zombie = true,
	Rise = true,
	OhNo = true,
	BackOff = true,
	PlayDead = true,
	Landing = true,
	Misuse = true,
}

local function pressing(key: string): boolean
	return runs[key] == true or urgent[key] == true or string.sub(key, 1, 4) == "Hurt"
end

local function heard(world: World, npc: Npc): boolean
	local at = npc.Rig.Root.Position
	for _, viewer in world.Viewers do
		if (viewer.Position - at).Magnitude <= NpcConfig.SpeechRange then
			return true
		end
	end
	return false
end

function Speech.Say(
	world: World,
	npc: Npc,
	key: string,
	now: number,
	force: boolean?,
	form: number?,
	icon: number?,
	index: number?
)
	if npc.Zombie and key ~= "Zombie" and key ~= "Rise" then
		key = "Zombie"
	end
	if now < npc.Hush and not force then
		return
	end
	if not force and now - npc.Said < NpcConfig.SpeechGap then
		return
	end
	if not heard(world, npc) then
		return
	end
	if not pressing(key) then
		local turn = npc.State == "Chat" and (key == "Chat" or key == "ChatReply" or key == "Gossip")
		local gap = if turn then NpcConfig.ChatterGap else NpcConfig.CasualGap
		if now - world.Chatter < NpcConfig.ChatterGap or now - npc.Said < gap then
			return
		end
		world.Chatter = now
	end
	local count = Lines.Count(key)
	if count <= 0 then
		return
	end
	if npc.Rig.Model:GetAttribute("Cuffed") and negative[key] == false then
		key = "Effort"
		count = Lines.Count(key)
	end
	npc.Said = now
	serial += 1
	world.Set(
		npc,
		"Line",
		Lines.Code(
			key,
			if index then math.clamp(index, 1, count) else random:NextInteger(1, count),
			form,
			icon,
			serial
		)
	)
end

function Speech.Emoji(world: World, npc: Npc, key: string, now: number, icon: number?)
	Speech.Say(world, npc, key, now, true, Lines.Forms.Emoji, icon)
end

function Speech.Ambient(npc: Npc, key: string, now: number)
	if npc.Speech == key then
		return
	end
	npc.Speech = key
	npc.Run = 0
	local first = if runs[key]
		then random:NextNumber(0.2, 1.2)
		else random:NextNumber(NpcConfig.FirstLine[1], NpcConfig.FirstLine[2])
	npc.SpeechAt = math.min(npc.SpeechAt, now + first)
	if npc.SpeechAt < now then
		npc.SpeechAt = now + first
	end
end

function Speech.Step(world: World, npc: Npc, now: number)
	local key = npc.Speech
	if key == "" or now < npc.SpeechAt then
		return
	end
	if runs[key] then
		npc.Run += 1
		local length = random:NextInteger(NpcConfig.RunLines[1], NpcConfig.RunLines[2])
		if npc.Run > length then
			npc.Run = 0
			npc.SpeechAt = now + random:NextNumber(NpcConfig.RunQuiet[1], NpcConfig.RunQuiet[2])
			return
		end
		local gap = random:NextNumber(NpcConfig.Lines[1], NpcConfig.Lines[2])
		npc.SpeechAt = now + gap / random:NextNumber(0.6, 0.8) ^ (npc.Run - 1)
	else
		npc.SpeechAt = now + random:NextNumber(NpcConfig.IdleLines[1], NpcConfig.IdleLines[2])
	end
	Speech.Say(world, npc, key, now, true)
end

return Speech
