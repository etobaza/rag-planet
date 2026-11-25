--!strict

local Hotbar = {
	Hands = 1,
	PutAwayHold = 0.35,
}

function Hotbar.Filled(loadout: { number }, slot: number): boolean
	return slot == Hotbar.Hands or (loadout[slot] or 0) ~= 0
end

function Hotbar.Cycle(loadout: { number }, slot: number, step: number, slots: number): number
	for offset = 1, slots do
		local candidate = (slot - 1 + step * offset) % slots + 1
		if Hotbar.Filled(loadout, candidate) then
			return candidate
		end
	end
	return Hotbar.Hands
end

function Hotbar.Choose(loadout: { number }, current: number, requested: number, slots: number): number?
	if requested < 1 or requested > slots or requested % 1 ~= 0 then
		return nil
	end
	if requested == current then
		return if current == Hotbar.Hands then nil else Hotbar.Hands
	end
	return if Hotbar.Filled(loadout, requested) then requested else nil
end

function Hotbar.Starter(ids: { number }, slots: number): { number }
	local loadout = table.create(slots, 0)
	for index = 1, math.min(#ids, slots) do
		loadout[index] = ids[index]
	end
	return loadout
end

return table.freeze(Hotbar)
