--!strict

export type Curve =
	"Linear"
	| "QuadIn"
	| "QuadOut"
	| "QuadInOut"
	| "SineIn"
	| "SineOut"
	| "SineInOut"
	| "CubicIn"
	| "CubicOut"
	| "Smooth"
	| "Fall"
	| "Ring"
	| "Buzz"
	| "Spin"

export type Segment = {
	Curve: Curve,
	Duration: number,
	From: number,
	To: number,
	A: number,
	B: number,
}

export type Track = {
	Start: number,
	Segments: { Segment },
}

local Glide = {
	Tag = "Glide",
	Attribute = "Glide",
}

local curves: { string } = {
	"Linear",
	"QuadIn",
	"QuadOut",
	"QuadInOut",
	"SineIn",
	"SineOut",
	"SineInOut",
	"CubicIn",
	"CubicOut",
	"Smooth",
	"Fall",
	"Ring",
	"Buzz",
	"Spin",
}
local codes: { [string]: number } = {}
for index, curve in curves do
	codes[curve] = index
end

type Ease = (x: number) -> number

local eases: { [string]: Ease } = {
	Linear = function(x: number): number
		return x
	end,
	QuadIn = function(x: number): number
		return x * x
	end,
	QuadOut = function(x: number): number
		return 1 - (1 - x) * (1 - x)
	end,
	QuadInOut = function(x: number): number
		return if x < 0.5 then 2 * x * x else 1 - (2 - 2 * x) ^ 2 / 2
	end,
	SineIn = function(x: number): number
		return 1 - math.cos(x * math.pi / 2)
	end,
	SineOut = function(x: number): number
		return math.sin(x * math.pi / 2)
	end,
	SineInOut = function(x: number): number
		return (1 - math.cos(x * math.pi)) / 2
	end,
	CubicIn = function(x: number): number
		return x * x * x
	end,
	CubicOut = function(x: number): number
		return 1 - (1 - x) ^ 3
	end,
	Smooth = function(x: number): number
		return x * x * (3 - 2 * x)
	end,
}

local function segment(
	curve: Curve,
	duration: number,
	from: number,
	to: number,
	a: number,
	b: number
): Segment
	return { Curve = curve, Duration = math.max(duration, 0), From = from, To = to, A = a, B = b }
end

function Glide.Ease(curve: Curve, duration: number, from: number, to: number): Segment
	assert(eases[curve], `{curve} is not an easing curve`)
	return segment(curve, duration, from, to, 0, 0)
end

function Glide.Hold(duration: number, value: number): Segment
	return segment("Linear", duration, value, value, 0, 0)
end

function Glide.Fall(duration: number, from: number, to: number, rate: number): Segment
	return segment("Fall", duration, from, to, rate, 0)
end

function Glide.Ring(duration: number, from: number, to: number, frequency: number, decay: number): Segment
	return segment("Ring", duration, from, to, frequency, decay)
end

function Glide.Buzz(
	duration: number,
	amplitude: number,
	to: number,
	frequency: number,
	decay: number
): Segment
	return segment("Buzz", duration, amplitude, to, frequency, decay)
end

function Glide.Spin(from: number, rate: number): Segment
	return segment("Spin", math.huge, from, from, rate, 0)
end

local function evaluate(item: Segment, t: number): number
	local curve = item.Curve
	local ease = eases[curve]
	if ease then
		return item.From + (item.To - item.From) * ease(math.clamp(t / item.Duration, 0, 1))
	elseif curve == "Fall" then
		local d = item.Duration
		return item.From + item.A * t + (item.To - item.From - item.A * d) * (t / d) ^ 2
	elseif curve == "Ring" then
		return item.To + (item.From - item.To) * math.exp(-item.B * t) * math.cos(item.A * t)
	elseif curve == "Buzz" then
		return item.To + item.From * math.exp(-item.B * t) * math.sin(item.A * t)
	end
	return item.From + item.A * t
end

function Glide.Length(track: Track): number
	local total = 0
	for _, item in track.Segments do
		total += item.Duration
	end
	return total
end

function Glide.Sample(track: Track, now: number): (number, boolean)
	local segments = track.Segments
	local t = math.max(now - track.Start, 0)
	for _, item in segments do
		if t < item.Duration then
			return evaluate(item, t), false
		end
		t -= item.Duration
	end
	local last = segments[#segments]
	return if last then last.To else 0, true
end

function Glide.Rate(track: Track, now: number): number
	local step = 1 / 240
	local ahead = Glide.Sample(track, now + step)
	local behind = Glide.Sample(track, math.max(now - step, track.Start))
	return (ahead - behind) / (now + step - math.max(now - step, track.Start))
end

local function number(value: number): string
	return if value == math.huge then "inf" else string.format("%.7g", value)
end

function Glide.Encode(track: Track): string
	local parts = { string.format("%.3f", track.Start) }
	for _, item in track.Segments do
		table.insert(
			parts,
			table.concat({
				tostring(codes[item.Curve]),
				number(item.Duration),
				number(item.From),
				number(item.To),
				number(item.A),
				number(item.B),
			}, ",")
		)
	end
	return table.concat(parts, "|")
end

local function parse(text: string): number?
	return if text == "inf" then math.huge else tonumber(text)
end

function Glide.Decode(text: unknown): Track?
	if type(text) ~= "string" then
		return nil
	end
	local fields = string.split(text, "|")
	local start = tonumber(fields[1])
	if not start or #fields < 2 then
		return nil
	end
	local segments: { Segment } = {}
	for index = 2, #fields do
		local values = string.split(fields[index], ",")
		local code = tonumber(values[1])
		local curve = if code then curves[code] :: any else nil
		local duration, from, to = parse(values[2] or ""), parse(values[3] or ""), parse(values[4] or "")
		local a, b = parse(values[5] or ""), parse(values[6] or "")
		if not curve or not duration or not from or not to or not a or not b then
			return nil
		end
		table.insert(segments, segment(curve, duration, from, to, a, b))
	end
	return { Start = start, Segments = segments }
end

return Glide
