--!strict

local Progress = require("../Config/Progress")
local Store = require("../Config/Store")

export type Row = { Kos: number, Tool: string?, Milestone: number? }
export type Set = { [string]: boolean }

local rows: { Row } = {}
for key, kos in Progress.Unlocks do
	if kos > 0 then
		table.insert(rows, table.freeze({ Kos = kos, Tool = key }))
	end
end
for index, milestone in Progress.Milestones do
	table.insert(rows, table.freeze({ Kos = milestone.Kos, Milestone = index }))
end
table.sort(rows, function(a, b)
	if a.Kos ~= b.Kos then
		return a.Kos < b.Kos
	end
	return (a.Tool or "") < (b.Tool or "")
end)

local Ladder = {
	Track = table.freeze(rows),
}

function Ladder.Next(kos: number): (Row?, number)
	local previous = 0
	for _, row in rows do
		if row.Kos > kos then
			return row, previous
		end
		previous = row.Kos
	end
	return nil, previous
end

function Ladder.NextTool(owns: (key: string) -> boolean): string?
	for _, row in rows do
		if row.Tool and not owns(row.Tool) then
			return row.Tool
		end
	end
	return nil
end

function Ladder.Crossed(old: number, new: number): { Row }
	local crossed = {}
	for _, row in rows do
		if row.Kos > new then
			break
		elseif row.Kos > old then
			table.insert(crossed, row)
		end
	end
	return crossed
end

function Ladder.Expand(passes: Set): Set
	local expanded: Set = {}
	local function add(key: string)
		local pass = Store.PassByKey[key]
		if not pass or expanded[key] then
			return
		end
		expanded[key] = true
		for _, included in pass.Includes do
			add(included)
		end
	end
	for key, owned in passes do
		if owned then
			add(key)
		end
	end
	return expanded
end

function Ladder.Perks(passes: Set): Set
	local perks: Set = {}
	for key in passes do
		local pass = Store.PassByKey[key]
		if pass then
			for _, perk in pass.Perks do
				perks[perk] = true
			end
		end
	end
	return perks
end

function Ladder.Unlimited(perks: Set, event: string): boolean
	return perks.Events == true or perks[event] == true
end

function Ladder.PassTool(passes: Set, key: string, family: string): boolean
	local category = Store.Families[family]
	local onLadder = Progress.Unlocks[key] ~= nil
	for passKey in passes do
		local pass = Store.PassByKey[passKey]
		if
			pass
			and (
				table.find(pass.Tools, key)
				or onLadder and category and table.find(pass.Categories, category)
			)
		then
			return true
		end
	end
	return false
end

function Ladder.Owns(owned: Set, passes: Set, key: string, family: string): boolean
	return key == Progress.Always
		or Progress.Unlocks[key] == 0
		or owned[key] == true
		or Ladder.PassTool(passes, key, family)
end

function Ladder.Trial(trials: { [string]: number }, allTrial: number, key: string): boolean
	return allTrial > 0 or (trials[key] or 0) > 0
end

function Ladder.Mask(passes: Set): number
	local mask = 0
	for index, pass in Store.Passes do
		if passes[pass.Key] then
			mask += 2 ^ (index - 1)
		end
	end
	return mask
end

function Ladder.Unmask(mask: number): Set
	local passes: Set = {}
	for index, pass in Store.Passes do
		if math.floor(mask / 2 ^ (index - 1)) % 2 == 1 then
			passes[pass.Key] = true
		end
	end
	return passes
end

function Ladder.Strongest(band: { number }, owns: (key: string) -> boolean): string?
	local best: string? = nil
	local bestKos = -1
	for key, kos in Progress.Unlocks do
		if kos >= band[1] and kos <= band[2] and kos > bestKos and not owns(key) then
			best, bestKos = key, kos
		end
	end
	return best
end

return table.freeze(Ladder)
