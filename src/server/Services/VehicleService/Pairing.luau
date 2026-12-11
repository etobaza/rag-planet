--!strict

export type Near = { X: number, Z: number, Who: any, Driven: boolean, Older: boolean }

local Pairing = {}

function Pairing.Pick(
	x: number,
	z: number,
	current: any,
	near: { Near },
	count: number,
	reach: number,
	keep: number
): any
	local best, least, driven = nil, math.huge, false
	for index = 1, count do
		local other = near[index]
		if other.Who == nil or not (other.Driven or other.Older) then
			continue
		end
		local gap = math.sqrt((other.X - x) ^ 2 + (other.Z - z) ^ 2)
		if gap > (if other.Who == current then keep else reach) then
			continue
		end
		if (other.Driven and not driven) or (other.Driven == driven and gap < least) then
			best, least, driven = other.Who, gap, other.Driven
		end
	end
	return best
end

return Pairing
