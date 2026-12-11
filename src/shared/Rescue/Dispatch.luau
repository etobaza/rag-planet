--!strict

export type State = "Drive" | "Hold" | "Work" | "Cover" | "Leave" | "Unload" | "Foot" | "Done"
export type Facts = {
	Arrived: boolean,
	Hot: boolean,
	Waiting: number,
	Aboard: number,
	Docked: boolean,
	Gone: boolean,
	Stolen: boolean,
	Expired: boolean,
}

local Dispatch = {}

function Dispatch.Facts(): Facts
	return {
		Arrived = false,
		Hot = false,
		Waiting = 0,
		Aboard = 0,
		Docked = false,
		Gone = false,
		Stolen = false,
		Expired = false,
	}
end

local function drive(facts: Facts): State
	if facts.Hot then
		return "Hold"
	elseif facts.Waiting == 0 then
		return "Leave"
	end
	return if facts.Arrived then "Work" else "Drive"
end

local function work(facts: Facts): State
	if facts.Hot then
		return "Cover"
	end
	return if facts.Waiting == 0 then "Leave" else "Work"
end

local function leave(facts: Facts): State
	if facts.Docked and facts.Aboard > 0 then
		return "Unload"
	end
	return if facts.Gone then "Done" else "Leave"
end

local rules: { [State]: (facts: Facts) -> State } = {
	Drive = drive,
	Hold = function(facts)
		return if facts.Hot then "Hold" else drive(facts)
	end,
	Work = work,
	Cover = function(facts)
		return if facts.Hot then "Cover" else work(facts)
	end,
	Leave = leave,
	Unload = function(facts)
		return if facts.Aboard == 0 then "Leave" else "Unload"
	end,
	Foot = function(facts)
		return if facts.Waiting == 0 and not facts.Hot then "Done" else "Foot"
	end,
}

function Dispatch.Next(state: State, facts: Facts): State
	if state == "Done" or facts.Expired then
		return "Done"
	elseif facts.Stolen and state ~= "Foot" then
		return if facts.Waiting > 0 then "Foot" else "Done"
	end
	local rule = rules[state]
	return if rule then rule(facts) else state
end

function Dispatch.Driving(state: State): boolean
	return state == "Drive" or state == "Leave"
end

function Dispatch.Crewing(state: State): boolean
	return state == "Work" or state == "Cover" or state == "Foot" or state == "Unload"
end

return table.freeze(Dispatch)
