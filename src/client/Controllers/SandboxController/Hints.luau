--!strict

export type Device = "Keys" | "Pad" | "Touch"
export type Seat = "Driver" | "Gunner" | "Passenger" | ""
export type Situation = {
	Down: boolean,
	Holding: boolean,
	FreeCam: boolean,
	Hands: boolean,
	Walking: boolean,
	Seat: Seat,
}

local Hints = {}

local lines: { [string]: { [Device]: string } } = {
	Down = { Keys = "Space or C to get up", Pad = "A to get up", Touch = "Jump to get up" },
	Holding = {
		Keys = "Right click throw · Wheel distance · Z X turn · Click drop",
		Pad = "L2 throw · D-pad distance and turn · R2 drop",
		Touch = "Throw · Near · Far · Grab to drop",
	},
	FreeCam = {
		Keys = "WASD move · Right drag look · E Q height · L exit · H hide",
		Pad = "Sticks move · R2 L2 height · R1 L1 speed · B exit · Y hide",
		Touch = "Drag to look",
	},
	Hands = {
		Keys = "Click grab · Right click shove",
		Pad = "R2 grab · L2 shove",
		Touch = "Grab · Push",
	},
	Driver = {
		Keys = "WASD drive · Space brake · F view · H horn · E exit",
		Pad = "Stick steer · R2 gas · L2 reverse · A brake · B exit",
		Touch = "",
	},
	Gunner = {
		Keys = "WASD drive · Click fire · Z sight · F view · E exit",
		Pad = "Stick drive · R2 L2 gas · R1 fire · L1 sight · B exit",
		Touch = "",
	},
	Passenger = { Keys = "E exit", Pad = "B exit", Touch = "" },
}

function Hints.For(device: Device, situation: Situation): string
	if not situation.Walking then
		return ""
	end
	local key = if situation.Seat ~= ""
		then situation.Seat
		elseif situation.FreeCam then "FreeCam"
		elseif situation.Down then "Down"
		elseif situation.Holding then "Holding"
		elseif situation.Hands then "Hands"
		else nil
	return if key then lines[key][device] else ""
end

return table.freeze(Hints)
