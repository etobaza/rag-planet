--!strict

export type Bus = "Master" | "Sfx" | "Voice" | "Ambience" | "Music" | "UI"
export type Tier = { Min: number, Max: number }
export type Entry = {
	Variants: { Sound },
	Idle: { { Sound } },
	Previous: number,
	Bus: Bus,
	Tier: Tier?,
	Limit: number,
	Gap: number,
	Vary: number,
	LastAt: number,
	Count: number,
}

type Category = { Tier: string?, Bus: Bus }

local Mix = {}

local tiers: { [string]: Tier } = {
	Close = table.freeze({ Min = 8, Max = 75 }),
	Mid = table.freeze({ Min = 12, Max = 160 }),
	Far = table.freeze({ Min = 32, Max = 400 }),
	Huge = table.freeze({ Min = 120, Max = 1400 }),
}

local categories: { [string]: Category } = {
	Hit = { Tier = "Mid", Bus = "Sfx" },
	Gun = { Tier = "Mid", Bus = "Sfx" },
	Blast = { Tier = "Huge", Bus = "Sfx" },
	Element = { Tier = "Mid", Bus = "Sfx" },
	Gadget = { Tier = "Close", Bus = "Sfx" },
	Medic = { Tier = "Close", Bus = "Sfx" },
	Goo = { Tier = "Close", Bus = "Sfx" },
	Body = { Tier = "Mid", Bus = "Sfx" },
	World = { Tier = "Far", Bus = "Sfx" },
	Break = { Tier = "Far", Bus = "Sfx" },
	Step = { Tier = "Close", Bus = "Sfx" },
	Toy = { Tier = "Mid", Bus = "Sfx" },
	Animal = { Tier = "Mid", Bus = "Sfx" },
	Vehicle = { Tier = "Far", Bus = "Sfx" },
	Law = { Tier = "Far", Bus = "Sfx" },
	Event = { Tier = "Huge", Bus = "Sfx" },
	Voice = { Tier = "Mid", Bus = "Voice" },
	UI = { Bus = "UI" },
	Music = { Bus = "Music" },
	Ambience = { Bus = "Ambience" },
}
local fallback: Category = { Tier = "Mid", Bus = "Sfx" }

Mix.BusTrim = table.freeze({
	Master = 1,
	Sfx = 1,
	Voice = 1,
	Ambience = 0.35,
	Music = 1,
	UI = 0.9,
} :: { [Bus]: number })

Mix.Scaled = table.freeze({ Sfx = true, Voice = true } :: { [Bus]: boolean })

Mix.Pinned = table.freeze({ "Body", "Goo", "Hit", "UI" })

local function number(holder: Instance, name: string, default: number): number
	local value = holder:GetAttribute(name)
	return if type(value) == "number" then value else default
end

function Mix.Entry(category: string, holder: Instance): Entry?
	local variants: { Sound } = {}
	for _, child in holder:GetChildren() do
		if child:IsA("Sound") then
			table.insert(variants, child)
		end
	end
	if #variants == 0 and holder:IsA("Sound") then
		table.insert(variants, holder)
	end
	if #variants == 0 then
		return nil
	end
	local kind = categories[category] or fallback
	local tierName = holder:GetAttribute("Tier")
	local tier = if type(tierName) == "string" then tiers[tierName] else kind.Tier and tiers[kind.Tier]
	local idle: { { Sound } } = {}
	for index in variants do
		idle[index] = {}
	end
	return {
		Variants = variants,
		Idle = idle,
		Previous = 0,
		Bus = kind.Bus,
		Tier = tier,
		Limit = number(holder, "Limit", 4),
		Gap = number(holder, "Gap", 0.045),
		Vary = number(holder, "Vary", 0.04),
		LastAt = -math.huge,
		Count = 0,
	}
end

function Mix.Shape(sound: Sound, entry: Entry)
	local tier = entry.Tier
	if tier then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = tier.Min
		sound.RollOffMaxDistance = tier.Max
	end
end

function Mix.Pick(entry: Entry, random: Random): number
	local count = #entry.Variants
	if count <= 1 then
		return 1
	end
	local previous = entry.Previous
	local index = random:NextInteger(1, if previous > 0 then count - 1 else count)
	if previous > 0 and index >= previous then
		index += 1
	end
	entry.Previous = index
	return index
end

return table.freeze(Mix)
