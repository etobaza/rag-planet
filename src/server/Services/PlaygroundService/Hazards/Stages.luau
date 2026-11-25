--!strict

local Stages = {}

Stages.Quicksand = table.freeze({
	"Knee deep",
	"Waist deep",
	"Chest deep",
	"Up to the shoulders",
	"Up to the chin",
	"Just a hand left",
	"Swallowed",
})
Stages.Lava = table.freeze({ "Scorched", "On fire", "Charring" })
Stages.Honey = table.freeze({ "Stuck in honey", "Struggling", "Too tired to move" })
Stages.Water = table.freeze({ "Treading water", "In trouble", "Drowning" })

local sandDepths = { 0.25, 0.45, 0.6, 0.75, 0.9, 1.05, 1.2 }

function Stages.Sand(depth: number, height: number): number
	local stage = 0
	for index, fraction in sandDepths do
		if depth >= fraction * height then
			stage = index
		end
	end
	return stage
end

function Stages.SinkRate(depth: number, thrashing: boolean): number
	if depth >= 1.8 then
		return 0.3
	end
	return if thrashing then 0.7 else 0.15
end

function Stages.Burn(burn: number): number
	return if burn >= 60 then 3 elseif burn >= 20 then 2 else 1
end

function Stages.Swim(elapsed: number, conscious: boolean): number
	if not conscious then
		return 3
	end
	return if elapsed >= 34 + 22 then 3 elseif elapsed >= 34 then 2 else 1
end

function Stages.Stick(elapsed: number): number
	return 0.45 + 0.55 * math.clamp(elapsed / 8, 0, 1)
end

function Stages.Tired(elapsed: number): number
	return if elapsed >= 18 then 3 elseif elapsed >= 4 then 2 else 1
end

function Stages.Eaten(elapsed: number, start: number, rate: number): number
	return math.clamp((elapsed - start) * rate, 0, 100)
end

return table.freeze(Stages)
