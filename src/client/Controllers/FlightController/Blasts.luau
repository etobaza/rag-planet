--!strict

local Blasts = { Revision = 0 }
local list: { number } = {}
local limit = 24

function Blasts.Add(x: number, z: number, radius: number, expires: number)
	if #list >= limit * 4 then
		table.move(list, 5, #list, 1)
		for _ = 1, 4 do
			table.remove(list)
		end
	end
	table.move({ x, z, radius * radius, expires }, 1, 4, #list + 1, list)
	Blasts.Revision += 1
end

function Blasts.Hit(x: number, z: number): boolean
	for at = 1, #list, 4 do
		if (x - list[at]) ^ 2 + (z - list[at + 1]) ^ 2 < list[at + 2] then
			return true
		end
	end
	return false
end

function Blasts.Expire(now: number, lapse: (x: number, z: number, radius: number) -> ())
	for at = #list - 3, 1, -4 do
		if list[at + 3] <= now then
			local x, z, radius = list[at], list[at + 1], math.sqrt(list[at + 2])
			for _ = 1, 4 do
				table.remove(list, at)
			end
			Blasts.Revision += 1
			lapse(x, z, radius)
		end
	end
end

function Blasts.Clear()
	table.clear(list)
	Blasts.Revision += 1
end

return Blasts
