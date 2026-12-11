--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Recall = require(script.Parent.Recall)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

local tune = NpcConfig.Minds

local deedKinds = {
	[Body.Sharp] = "Cut",
	[Body.Shred] = "Cut",
	[Body.Bullet] = "Shot",
	[Body.Blast] = "Blasted",
	[Body.Fire] = "Burned",
	[Body.Fall] = "Thrown",
}

local Memory = {}

function Memory.Held(player: Player): Tools.Tool?
	local character = player.Character
	local id = character and character:GetAttribute("Tool")
	return if type(id) == "number" then Tools.Get(id) else nil
end

function Memory.Classify(kind: number, by: Player): (string, string?)
	local character = by.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		return "RanOver", nil
	end
	local tool = Memory.Held(by)
	local deed = deedKinds[kind] or (if tool and tool.Family == "Gun" then "Shot" else "Hurt")
	return deed, if tool then tool.Key else nil
end

function Memory.Get(npc: Npc, player: Player): Types.Memory
	return Recall.Slot(npc.Memory, player.UserId, os.clock(), tune)
end

local function friends(npc: Npc): number
	local count = 0
	for _, entry in npc.Memory do
		if entry.Friend then
			count += 1
		end
	end
	return count
end

local function befriend(npc: Npc, entry: Types.Memory)
	if entry.Friend or friends(npc) >= NpcConfig.FriendsCap then
		return
	end
	local talked = entry.Talks >= NpcConfig.FriendTalks and entry.Trust >= NpcConfig.FriendTalkTrust
	if entry.Trust >= NpcConfig.FriendTrust or talked then
		entry.Friend = true
	end
end

local function reputation(world: World, player: Player, delta: number)
	local id = player.UserId
	local cap = NpcConfig.ReputationCap
	world.Reputation[id] = math.clamp((world.Reputation[id] or 0) + delta, -cap, cap)
end

function Memory.Deed(
	world: World,
	npc: Npc,
	player: Player,
	deed: string,
	weight: number,
	now: number,
	tool: string?
): boolean
	local entry = Recall.Slot(npc.Memory, player.UserId, now, tune)
	if not Recall.Deed(entry, deed, weight, now, tune, tool) then
		return false
	end
	local bad = Recall.Index(deed, tune)
	if bad then
		reputation(world, player, -0.25 * weight)
	elseif tune.Deeds[deed].Score >= 1 then
		if (deed == "Healed" or deed == "Saved") and friends(npc) < NpcConfig.FriendsCap then
			entry.Friend = true
		end
		befriend(npc, entry)
		reputation(world, player, 0.5 * weight)
	end
	return true
end

function Memory.Hurt(world: World, npc: Npc, player: Player, now: number)
	Memory.Deed(world, npc, player, "Hurt", 1, now)
end

function Memory.Helped(world: World, npc: Npc, player: Player, now: number, healed: boolean?)
	Memory.Deed(world, npc, player, if healed then "Healed" else "Helped", 1, now)
end

function Memory.Witness(npc: Npc, player: Player, deed: string, weight: number, now: number): boolean
	return Recall.Deed(Recall.Slot(npc.Memory, player.UserId, now, tune), deed, weight, now, tune, nil, true)
end

function Memory.Saw(npc: Npc, player: Player, good: boolean, now: number)
	Memory.Witness(npc, player, if good then "Helped" else "Rude", tune.Witness, now)
end

function Memory.Talked(npc: Npc, player: Player, trust: number)
	local now = os.clock()
	local entry = Memory.Get(npc, player)
	entry.Talks += 1
	entry.Met += 1
	entry.Touched = now
	entry.Trust = math.clamp(entry.Trust + trust, -1, 1)
	befriend(npc, entry)
end

function Memory.Mood(npc: Npc, player: Player, now: number): Recall.Mood
	return Recall.Mood(npc.Memory[player.UserId], now, tune)
end

function Memory.Score(npc: Npc, player: Player): number
	local entry = npc.Memory[player.UserId]
	return if entry then entry.Score else 0
end

function Memory.Wary(npc: Npc, player: Player): boolean
	return Memory.Score(npc, player) <= -1
end

function Memory.Warm(npc: Npc, player: Player): boolean
	local entry = npc.Memory[player.UserId]
	return entry ~= nil and (entry.Score >= 1 or entry.Friend)
end

function Memory.Friend(npc: Npc, player: Player): boolean
	local entry = npc.Memory[player.UserId]
	return entry ~= nil and entry.Friend
end

function Memory.Gossip(speaker: Npc, listener: Npc)
	local now = os.clock()
	for id, entry in speaker.Memory do
		if math.abs(entry.Score) >= 1 then
			Recall.Share(entry, Recall.Slot(listener.Memory, id, now, tune), tune)
		end
	end
end

function Memory.Reputation(world: World, player: Player): number
	return world.Reputation[player.UserId] or 0
end

return Memory
