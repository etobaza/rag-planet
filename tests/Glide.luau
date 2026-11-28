--!strict

local Glide = require("../src/shared/Utils/Glide")

local function near(a: number, b: number, message: string)
	assert(math.abs(a - b) < 1e-3, `{message}: {a} ~= {b}`)
end

local track: Glide.Track = {
	Start = 1000,
	Segments = {
		Glide.Ease("QuadIn", 0.5, 0, 4),
		Glide.Hold(0.25, 4),
		Glide.Ease("SineInOut", 1, 4, 0),
	},
}
near(Glide.Length(track), 1.75, "Length sums the segments")
near(Glide.Sample(track, 999), 0, "Before the start is the first value")
near(Glide.Sample(track, 1000.25), 1, "QuadIn at half time is a quarter")
near(Glide.Sample(track, 1000.6), 4, "Hold keeps its value")
near(Glide.Sample(track, 1001.25), 2, "SineInOut is halfway at half time")
local value, finished = Glide.Sample(track, 1010)
assert(finished and value == 0, "Past the end is the last target")
assert(not select(2, Glide.Sample(track, 1001)), "Inside the track is not finished")

local decoded = Glide.Decode(Glide.Encode(track))
assert(decoded and #decoded.Segments == 3, "Encode and decode keep every segment")
near(decoded.Start, 1000, "Start survives encoding")
for _, t in { 0.1, 0.4, 0.7, 1.2, 1.7 } do
	near(Glide.Sample(decoded, 1000 + t), Glide.Sample(track, 1000 + t), "Decoded track samples the same")
end

local gravity, height, rate = 60, 100, 5
local fall = (rate + math.sqrt(rate * rate + 2 * gravity * height)) / gravity
local drop: Glide.Track = { Start = 0, Segments = { Glide.Fall(fall, height, 0, rate) } }
for _, t in { 0.2, 0.9, fall * 0.99 } do
	near(Glide.Sample(drop, t), height + rate * t - gravity * t * t / 2, "Fall follows gravity")
end
near(Glide.Rate(drop, 0.5), rate - gravity * 0.5, "Rate is the slope")

local ring: Glide.Track = { Start = 0, Segments = { Glide.Ring(1, -6, 0, 18, 4.7) } }
near(Glide.Sample(ring, 0.3), -6 * math.exp(-4.7 * 0.3) * math.cos(18 * 0.3), "Ring is a damped cosine")
local buzz: Glide.Track = { Start = 0, Segments = { Glide.Buzz(1, 10, 0, 24, 4) } }
near(Glide.Sample(buzz, 0.2), 10 * math.exp(-0.8) * math.sin(4.8), "Buzz is a damped sine")

local spin: Glide.Track = { Start = 0, Segments = { Glide.Spin(30, 90) } }
local turned, stopped = Glide.Sample(spin, 2)
near(turned, 210, "Spin turns at its rate")
assert(not stopped, "Spin never finishes")
local spun = Glide.Decode(Glide.Encode(spin))
assert(spun and spun.Segments[1].Duration == math.huge, "Spin keeps its endless duration")

assert(Glide.Decode("") == nil, "Empty text is not a track")
assert(Glide.Decode("12|99,1,0,1,0,0") == nil, "Unknown curves are rejected")
assert(Glide.Decode(5) == nil, "Non-strings are rejected")
