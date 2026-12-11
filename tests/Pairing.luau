--!strict

local Pairing = require("../src/server/Services/VehicleService/Pairing")

local function fail(message: string)
	error(`[defect] VehicleService/Pairing.luau: {message}`, 0)
end

local function near(x: number, who: any, driven: boolean, older: boolean): Pairing.Near
	return { X = x, Z = 0, Who = who, Driven = driven, Older = older }
end

local function pick(current: any, list: { Pairing.Near }): any
	return Pairing.Pick(0, 0, current, list, #list, 70, 100)
end

if pick(nil, {}) ~= nil or pick("a", { near(200, "b", true, true) }) ~= nil then
	fail("a vehicle with nothing near is paired")
end
if pick("a", { near(40, "b", false, true) }) ~= "b" then
	fail("a lent vehicle does not join the holder of an older one beside it")
end
if pick("b", { near(40, "a", false, false) }) ~= nil then
	fail("the older of two lent vehicles gives up its holder, so they would swap")
end
if pick("a", { near(20, "b", false, true), near(60, "c", true, false) }) ~= "c" then
	fail("a player's own car does not outrank a lent vehicle")
end
if pick("a", { near(60, "b", true, false), near(30, "c", true, true) }) ~= "c" then
	fail("the nearest driven car is not chosen")
end
if pick("a", { near(85, "b", true, false) }) ~= nil or pick("b", { near(85, "b", true, false) }) ~= "b" then
	fail("a pairing is not kept a little past the range it starts at")
end
if pick("a", { near(10, nil, false, true) }) ~= nil then
	fail("a vehicle nobody simulates is paired with")
end
