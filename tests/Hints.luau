--!strict

local Hints = require("../src/client/Controllers/SandboxController/Hints")

local base = { Down = false, Holding = false, FreeCam = false, Hands = true, Walking = true }
assert(Hints.For("Keys", base) ~= "", "empty hands show the grab hint")
assert(
	Hints.For("Pad", { Down = true, Holding = true, FreeCam = false, Hands = true, Walking = true })
		== "A to get up",
	"being down wins over holding"
)
assert(
	Hints.For("Touch", { Down = false, Holding = false, FreeCam = false, Hands = true, Walking = false })
		== "",
	"flying shows no sandbox hint"
)
assert(
	Hints.For("Keys", { Down = false, Holding = false, FreeCam = false, Hands = false, Walking = true }) == "",
	"a tool shows no hand hint"
)
