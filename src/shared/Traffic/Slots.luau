--!strict

local Slots = {}

local scale = 3.4
local middle = CFrame.new(2.7 / 2 * scale, 0, 5.8 / 2 * scale)
local paints: { [string]: Color3 } = {
	CarWhite = Color3.fromRGB(226, 226, 220),
	CarBlack = Color3.fromRGB(34, 36, 40),
	CarGrey = Color3.fromRGB(128, 132, 138),
	CarRed = Color3.fromRGB(150, 40, 36),
	CarBlue = Color3.fromRGB(40, 70, 128),
	CarCab = Color3.fromRGB(232, 178, 40),
}

Slots.Names = table.freeze({ "CarWhite", "CarBlack", "CarGrey", "CarRed", "CarBlue", "CarCab" })

function Slots.Car(name: string): boolean
	return if paints[name] then true else false
end

function Slots.Paint(name: string): Color3?
	return paints[name]
end

function Slots.Frame(anchor: CFrame): CFrame
	return anchor * middle
end

return Slots
