--!strict

local Restock = { Delay = 8 }
local viewCone = math.cos(math.rad(25))

function Restock.Watched(distance: number, ahead: number, automatic: boolean): boolean
	return distance < 45 and (not automatic or distance < 14 or ahead >= distance * viewCone)
end

function Restock.Eligible(
	automatic: boolean,
	age: number,
	untouched: number,
	speed: number,
	watched: boolean
): boolean
	if not automatic and age > 180 then
		return true
	end
	return age > Restock.Delay and untouched > Restock.Delay and not watched and (not automatic or speed < 6)
end

return table.freeze(Restock)
