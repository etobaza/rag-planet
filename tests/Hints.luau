--!strict

local Hints = require("../src/client/Controllers/SandboxController/Hints")

local base =
	{ Down = false, Holding = false, FreeCam = false, Hands = true, Walking = true, Seat = "" :: Hints.Seat }
assert(Hints.For("Keys", base) ~= "", "empty hands show the grab hint")
assert(
	Hints.For(
		"Pad",
		{ Down = true, Holding = true, FreeCam = false, Hands = true, Walking = true, Seat = "" }
	) == "A to get up",
	"being down wins over holding"
)
assert(
	Hints.For(
		"Touch",
		{ Down = false, Holding = false, FreeCam = false, Hands = true, Walking = false, Seat = "" }
	) == "",
	"flying shows no sandbox hint"
)
assert(
	Hints.For(
		"Keys",
		{ Down = false, Holding = false, FreeCam = false, Hands = false, Walking = true, Seat = "" }
	) == "",
	"a tool shows no hand hint"
)
local tank = table.clone(base)
tank.Seat = "Gunner"
assert(
	string.find(Hints.For("Keys", tank), "fire", 1, true) ~= nil,
	"a tank driver sees the fire key, not the grab hint"
)
local rider = table.clone(base)
rider.Seat = "Passenger"
assert(Hints.For("Pad", rider) == "B exit", "a passenger sees how to get out")
