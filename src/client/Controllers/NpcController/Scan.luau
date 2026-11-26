--!strict

local Players = game:GetService("Players")
local Summary = require(script.Parent.Summary)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Scan = {}
local limit = 8
local limbEvents: { [string]: string } = { b = "broke", x = "lost", w = "bleeding" }
local flags: { [string]: { string } } = {
	Burning = { "Caught fire", "Fire went out" },
	Frozen = { "Froze solid", "Thawed out" },
	Shocked = { "Electrocuted", "" },
	Zombie = { "Turned zombie", "Cured" },
	Gibbed = { "Blown apart", "" },
	Awake = { "Came to", "Passed out" },
	Alive = { "Revived", "Died" },
	Poison = { "Poisoned", "Poison cleared" },
	Scald = { "Scalded", "" },
}

local function byName(userId: number?): string?
	if not userId or userId == 0 then
		return nil
	end
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else nil
end

function Scan.Log(npc: Npc, text: string, by: number?)
	if text == "" then
		return
	end
	local events = npc.Events
	if #events >= limit then
		table.remove(events, 1)
	end
	table.insert(events, { Time = os.clock(), Text = text, By = byName(by) })
end

function Scan.Hit(npc: Npc, part: string?, by: number?)
	local limb = part and Summary.PartLimbs[part]
	Scan.Log(npc, if limb then `Hit on the {string.lower(Summary.Labels[limb])}` else "Hit", by)
end

function Scan.Limbs(npc: Npc, before: string, after: string): { string }
	local changed = {}
	for index, limb in Summary.LimbNames do
		local old, new = string.sub(before, index, index), string.sub(after, index, index)
		local verb = limbEvents[new]
		if new ~= old and verb then
			Scan.Log(
				npc,
				if limb == "Head" and new == "x" then "Lost head" else `{Summary.Labels[limb]} {verb}`
			)
			if new == "b" then
				table.insert(changed, limb)
			end
		end
	end
	return changed
end

function Scan.Flag(npc: Npc, name: string, value: boolean)
	local texts = flags[name]
	if texts then
		Scan.Log(npc, if value then texts[1] else texts[2])
	end
end

function Scan.Mode(npc: Npc, before: string, after: string)
	if after == "Down" and before ~= "Down" and before ~= "Held" and before ~= "Dead" then
		Scan.Log(npc, "Knocked down")
	elseif after == "Held" and before ~= "Held" then
		Scan.Log(npc, "Picked up")
	end
end

local inward: { [string]: string } = {}
for _, side in { "Left", "Right" } do
	inward[side .. "Hand"] = side .. "LowerArm"
	inward[side .. "LowerArm"] = side .. "UpperArm"
	inward[side .. "Foot"] = side .. "LowerLeg"
	inward[side .. "LowerLeg"] = side .. "UpperLeg"
end

local function lost(npc: Npc): { [string]: boolean }
	local gone: { [string]: boolean } = {}
	for part in Summary.PartLimbs do
		local current: string? = part
		while current do
			local limb = npc.Parts[current]
			if not limb or limb.Parent ~= npc.Model or limb:GetAttribute("Severed") == true then
				gone[part] = true
				break
			end
			current = inward[current]
		end
	end
	return gone
end

local function number(model: Model, name: string): number?
	local value = model:GetAttribute(name)
	return if type(value) == "number" then value elseif value == true then 50 else nil
end

local function flag(model: Model, name: string): boolean?
	local value = model:GetAttribute(name)
	return if type(value) == "boolean" then value else nil
end

function Scan.Read(npc: Npc): Summary.Summary
	local model = npc.Model
	local limbs = model:GetAttribute("Limbs")
	local anatomy = model:GetAttribute("Anatomy")
	local attributes: Summary.Attributes = {
		Limbs = if type(limbs) == "string" then limbs else nil,
		Blood = number(model, "Blood"),
		Alive = flag(model, "Alive"),
		Awake = flag(model, "Awake"),
		Burning = flag(model, "Burning"),
		Frozen = flag(model, "Frozen"),
		Shocked = flag(model, "Shocked"),
		Zombie = flag(model, "Zombie"),
		Gibbed = flag(model, "Gibbed"),
		Poison = number(model, "Poison"),
		Scald = number(model, "Scald"),
		Pain = number(model, "Pain"),
		Oxygen = number(model, "Oxygen"),
		Char = npc.Status.Char,
		Anatomy = if type(anatomy) == "string" then anatomy else nil,
		Lost = lost(npc),
	}
	return Summary.Build(npc.Name, attributes, table.clone(npc.Events))
end

return Scan
