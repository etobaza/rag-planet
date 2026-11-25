--!strict

local Progress = require("../Config/Progress")
local Stickers = require("../Config/Stickers")

export type Bonus = { Witnesses: number?, Alive: boolean?, Conscious: boolean?, Late: number?, Model: Model? }
export type Vitals = {
	Alive: boolean,
	Conscious: boolean,
	Frozen: number,
	Burning: number,
	Blood: number,
	Pain: number,
	Oxygen: number?,
	Limbs: { [string]: { Bleed: number } },
}

local Book = {
	Alive = 1,
	Conscious = 2,
	Crowd = 4,
	Late = 8,
}

function Book.Insert(list: { number }, value: number, keep: number): { number }?
	if value <= 0 or (#list >= keep and value <= list[#list]) then
		return nil
	end
	local next = table.clone(list)
	table.insert(next, value)
	table.sort(next, function(a, b)
		return a > b
	end)
	while #next > keep do
		table.remove(next)
	end
	return next
end

function Book.Multiplier(bonus: Bonus): (number, number)
	local multiplier, flags = 1, 0
	local witnesses = bonus.Witnesses or 0
	if witnesses > 0 then
		multiplier *= math.min(1 + Progress.CrowdPerWitness * witnesses, Progress.CrowdCap)
		flags += Book.Crowd
	end
	if bonus.Conscious then
		multiplier *= Progress.ConsciousBonus
		flags += Book.Conscious
	elseif bonus.Alive then
		multiplier *= Progress.AliveBonus
		flags += Book.Alive
	end
	local late = bonus.Late
	if late then
		for _, step in Progress.LateBonus do
			if late <= step[1] then
				multiplier *= step[2]
				flags += Book.Late
				break
			end
		end
	end
	return multiplier, flags
end

function Book.Impact(height: number, vertical: number, gravity: number): number
	return (vertical + math.sqrt(vertical * vertical + 2 * gravity * math.max(height, 0))) / gravity
end

function Book.Earned(
	kind: string,
	value: number,
	total: number,
	have: { [string]: boolean }
): { Stickers.Sticker }
	local earned = {}
	local stunt = Progress.StuntByName[kind]
	local list = Stickers.ByStunt[kind]
	if not stunt or not list then
		return earned
	end
	local reached = if stunt.Mode == "Max" then value else total
	for _, sticker in list do
		if not have[sticker.Id] and reached >= sticker.Goal then
			table.insert(earned, sticker)
		end
	end
	return earned
end

function Book.Trouble(vitals: Vitals): number
	if not vitals.Alive then
		return 2
	end
	local trouble = Progress.Trouble
	local bleed = 0
	for _, limb in vitals.Limbs do
		bleed += limb.Bleed
	end
	local hurt = not vitals.Conscious
		or vitals.Frozen > 0
		or vitals.Burning > 0
		or vitals.Blood <= trouble.Blood
		or (vitals.Oxygen or 100) <= trouble.Oxygen
		or bleed >= trouble.Bleed
		or vitals.Pain >= trouble.Pain
	return if hurt then 1 else 0
end

function Book.PageDone(page: number, have: { [string]: boolean }): boolean
	local entry = Stickers.Pages[page]
	if not entry then
		return false
	end
	for _, sticker in entry.Stickers do
		if not have[sticker.Id] then
			return false
		end
	end
	return true
end

return table.freeze(Book)
