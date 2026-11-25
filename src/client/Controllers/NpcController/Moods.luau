--!strict

export type Tone = string

local tones: { [Tone]: { number } } = {
	Calm = { 255, 255, 255 },
	Hurt = { 255, 217, 168 },
	Alarm = { 255, 201, 77 },
	Sad = { 191, 211, 234 },
	Angry = { 255, 158, 94 },
	Cold = { 189, 236, 248 },
	Zombie = { 178, 220, 140 },
	Party = { 217, 191, 245 },
}

local priorities: { [string]: number } = {
	Hurt = 6,
	Gag = 5,
	Panic = 5,
	Scared = 4,
	Cry = 4,
	Groan = 3,
	Hiss = 3,
	Effort = 2,
	Surprise = 2,
	Cough = 2,
	Chatter = 1,
	Laugh = 1,
	Chew = 1,
}

local lines: { [string]: { Tone: Tone, Voice: string } } = {
	Calm = { Tone = "Calm", Voice = "Chatter" },
	Greet = { Tone = "Calm", Voice = "Chatter" },
	Warm = { Tone = "Calm", Voice = "Chatter" },
	Thanks = { Tone = "Calm", Voice = "Chatter" },
	Relief = { Tone = "Calm", Voice = "Chatter" },
	Pet = { Tone = "Calm", Voice = "Chatter" },
	Comfort = { Tone = "Calm", Voice = "Effort" },
	Curious = { Tone = "Calm", Voice = "Surprise" },
	Wary = { Tone = "Calm", Voice = "Surprise" },
	Revived = { Tone = "Calm", Voice = "Surprise" },
	Sleepy = { Tone = "Calm", Voice = "Groan" },
	Drowsy = { Tone = "Calm", Voice = "Groan" },
	Hurt = { Tone = "Hurt", Voice = "Hurt" },
	Pain = { Tone = "Hurt", Voice = "Hurt" },
	Dizzy = { Tone = "Hurt", Voice = "Groan" },
	Crawl = { Tone = "Hurt", Voice = "Effort" },
	Effort = { Tone = "Hurt", Voice = "Effort" },
	Gas = { Tone = "Hurt", Voice = "Cough" },
	Sick = { Tone = "Hurt", Voice = "Gag" },
	Scared = { Tone = "Alarm", Voice = "Scared" },
	Flying = { Tone = "Alarm", Voice = "Scared" },
	Held = { Tone = "Alarm", Voice = "Scared" },
	Beg = { Tone = "Sad", Voice = "Scared" },
	Weapon = { Tone = "Alarm", Voice = "Scared" },
	Panic = { Tone = "Alarm", Voice = "Panic" },
	Fire = { Tone = "Alarm", Voice = "Panic" },
	Bees = { Tone = "Alarm", Voice = "Panic" },
	Drown = { Tone = "Alarm", Voice = "Gag" },
	Shock = { Tone = "Alarm", Voice = "Surprise" },
	Explosion = { Tone = "Alarm", Voice = "Surprise" },
	Sad = { Tone = "Sad", Voice = "Cry" },
	Help = { Tone = "Sad", Voice = "Groan" },
	Grief = { Tone = "Sad", Voice = "Cry" },
	Bury = { Tone = "Sad", Voice = "Effort" },
	Angry = { Tone = "Angry", Voice = "Effort" },
	Cold = { Tone = "Cold", Voice = "Groan" },
	Zombie = { Tone = "Zombie", Voice = "Groan" },
	Party = { Tone = "Party", Voice = "Laugh" },
	Dance = { Tone = "Party", Voice = "Laugh" },
	Cheer = { Tone = "Party", Voice = "Surprise" },
	Giant = { Tone = "Party", Voice = "Surprise" },
}

local Moods = {}

function Moods.Line(mood: string): (Tone, string)
	local entry = lines[mood] or lines.Calm
	return entry.Tone, entry.Voice
end

function Moods.Rgb(tone: Tone): (number, number, number)
	local color = tones[tone]
	return color[1], color[2], color[3]
end

function Moods.Priority(voice: string): number
	return priorities[voice] or 1
end

function Moods.Cuts(current: string?, playing: boolean, incoming: string): boolean
	if not current or not playing then
		return true
	end
	return Moods.Priority(incoming) > Moods.Priority(current)
end

function Moods.Duration(text: string): number
	local length = utf8.len(text) or #text
	if length == 0 then
		return 2
	end
	return math.clamp(length / 12 + 1.5, 4, 7)
end

function Moods.Pitch(scale: number, low: number, high: number): number
	return math.clamp(math.max(scale, 0.01) ^ -0.25, low, high)
end

function Moods.Count(): number
	local count = 0
	for _ in lines do
		count += 1
	end
	return count
end

return table.freeze(Moods)
