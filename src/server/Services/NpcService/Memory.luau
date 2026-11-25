--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

local Memory = {}

function Memory.Get(npc: Npc, player: Player): Types.Memory
	local id = player.UserId
	local entry = npc.Memory[id]
	if not entry then
		entry = {
			Score = 0,
			Trust = 0,
			Talks = 0,
			Friend = false,
			Greeted = -1000,
			Thanked = -1000,
			HitAt = -1000,
			Merge = {},
			Order = "",
		}
		npc.Memory[id] = entry
	end
	return entry
end

local function merged(entry: Types.Memory, kind: string, now: number): boolean
	local last = entry.Merge[kind]
	entry.Merge[kind] = now
	return last ~= nil and now - last < NpcConfig.MemoryMerge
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

function Memory.Hurt(world: World, npc: Npc, player: Player, now: number)
	local entry = Memory.Get(npc, player)
	entry.HitAt = now
	if merged(entry, "Hurt", now) then
		return
	end
	entry.Score = math.max(-3, math.min(entry.Score - 1, -1))
	entry.Trust = math.max(-1, entry.Trust - 0.4)
	entry.Friend = entry.Friend and entry.Score > -2
	reputation(world, player, -0.25)
end

function Memory.Helped(world: World, npc: Npc, player: Player, now: number, healed: boolean?)
	local entry = Memory.Get(npc, player)
	if merged(entry, "Help", now) then
		return
	end
	entry.Score = math.min(3, entry.Score + (if entry.Score < 0 then 2 else 1))
	entry.Trust = math.min(1, entry.Trust + 0.3)
	if healed and friends(npc) < NpcConfig.FriendsCap then
		entry.Friend = true
	end
	befriend(npc, entry)
	reputation(world, player, 0.5)
end

function Memory.Saw(npc: Npc, player: Player, good: boolean, now: number)
	local entry = Memory.Get(npc, player)
	if merged(entry, if good then "SawHelp" else "SawHurt", now) then
		return
	end
	entry.Score = math.clamp(entry.Score + (if good then 0.5 else -0.5), -3, 3)
end

function Memory.Talked(npc: Npc, player: Player, trust: number)
	local entry = Memory.Get(npc, player)
	entry.Talks += 1
	entry.Trust = math.clamp(entry.Trust + trust, -1, 1)
	befriend(npc, entry)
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
	for id, entry in speaker.Memory do
		if math.abs(entry.Score) >= 1 then
			local other = listener.Memory[id]
			if not other then
				other = {
					Score = 0,
					Trust = 0,
					Talks = 0,
					Friend = false,
					Greeted = -1000,
					Thanked = -1000,
					HitAt = -1000,
					Merge = {},
					Order = "",
				}
				listener.Memory[id] = other
			end
			other.Score = math.clamp(other.Score + math.sign(entry.Score) * 0.5, -3, 3)
		end
	end
end

function Memory.Reputation(world: World, player: Player): number
	return world.Reputation[player.UserId] or 0
end

return Memory
