--!strict

local Lines = require("../src/shared/Sandbox/Lines")

local tones = { "Calm", "Hurt", "Alarm", "Sad", "Angry", "Cold", "Zombie", "Party" }
local voices = {
	"Hurt",
	"Scared",
	"Panic",
	"Surprise",
	"Chatter",
	"Cough",
	"Gag",
	"Groan",
	"Laugh",
	"Cry",
	"Effort",
	"Hiss",
	"None",
}
local requiredIcons = {
	Gun = "🔫",
	Knife = "🔪",
	Blade = "🗡️",
	Axe = "🪓",
	Bomb = "💣",
	Bow = "🏹",
	Rocket = "🚀",
	Heart = "❤️",
	Eyebrow = "🤨",
	Skull = "💀",
	ThumbsUp = "👍",
	Sweat = "😰",
	Fear = "😨",
	Scream = "😱",
	Fire = "🔥",
	Zap = "⚡",
	Sick = "🤢",
	Cold = "🥶",
	Phone = "📱",
	Camera = "📸",
	Flag = "🚩",
	Bill = "🧾",
	Star = "🤩",
	Wave = "👋",
	Eyes = "👀",
	Party = "🥳",
	Sleep = "😴",
	Music = "🎵",
	Question = "❓",
	Exclaim = "❗",
}

assert(table.isfrozen(Lines) and table.isfrozen(Lines.Say), "the module is frozen")
assert(Lines.Moods == Lines.Emoji, "Moods aliases Emoji")
assert(Lines.Forms.Both == 0 and Lines.Forms.Words == 1 and Lines.Forms.Emoji == 2, "forms keep their codes")
for _, tone in tones do
	assert(Lines.Colors[tone], `tone {tone} has a colour`)
end

local seen: { [string]: boolean } = {}
local total = 0
for _, key in Lines.Keys do
	assert(not seen[key], `key {key} is listed once`)
	seen[key] = true
	local list = Lines.Say[key]
	assert(list and #list >= 1 and #list <= 255, `{key} has 1 to 255 lines`)
	assert(table.isfrozen(list), `{key} lines are frozen`)
	assert(Lines.Count(key) == #list, `{key} counts its lines`)
	assert(Lines.Emoji[key] and Lines.Emoji[key] ~= "", `{key} has an emoji`)
	assert(table.find(tones, Lines.Tone[key]), `{key} has a known tone`)
	assert(table.find(voices, Lines.Voice[key]), `{key} has a known voice`)
	assert(type(Lines.Reply[key]) == "boolean", `{key} says whether it is a reply`)
	local unique: { [string]: boolean } = {}
	for _, line in list do
		assert(#line > 0 and #line <= 60, `{key} line "{line}" is 1 to 60 characters`)
		assert(not unique[line], `{key} line "{line}" is not repeated`)
		assert(
			not string.find((string.gsub(string.gsub(line, "{name}", ""), "{you}", "")), "[{}]"),
			`{key} line "{line}" has no stray braces`
		)
		unique[line] = true
		total += 1
	end
end
for key in Lines.Say do
	assert(seen[key], `{key} is in Keys`)
end
assert(#Lines.Keys >= 140 and #Lines.Keys <= 255, "there are 140 to 255 keys")
assert(total >= 1800, "there are at least 1800 lines")

for name, emoji in requiredIcons do
	local index = Lines.Icon[name]
	assert(index and index >= 1 and index <= 63 and Lines.Icons[index] == emoji, `icon {name} is {emoji}`)
end
assert(#Lines.Icons <= 63, "icons fit in six bits")

local names: { [string]: boolean } = {}
for _, list in { Lines.Names, Lines.FemaleNames } do
	assert(#list >= 80, "each voice has at least 80 names")
	for _, name in list do
		assert(#name > 0 and not names[name], `name {name} is used once`)
		names[name] = true
	end
end

local function expectedSeconds(key: string, text: string): number
	return if Lines.Reply[key] then math.clamp(#text / 12 + 1.5, 3, 7) else 4
end

for keyIndex, key in Lines.Keys do
	local list = Lines.Say[key]
	local count = #list
	local emoji, colour, voice = Lines.Emoji[key], Lines.Colors[Lines.Tone[key]], Lines.Voice[key]

	local code = Lines.Code(key, 1)
	assert(code == 1 + keyIndex * 256, `{key} encodes index and key`)
	assert(Lines.Key(code) == key, `{key} decodes its key`)
	local readEmoji, readText, readColour, readVoice, seconds = Lines.Read(code)
	assert(readEmoji == emoji and readText == list[1], `{key} reads its first line`)
	assert(readColour == colour and readVoice == voice, `{key} reads its colour and voice`)
	assert(seconds == expectedSeconds(key, list[1]), `{key} shows for the expected time`)

	assert(Lines.Code(key, count + 2) == Lines.Code(key, (count + 1) % count + 1), `{key} wraps high indexes`)
	assert(Lines.Code(key, 0) == Lines.Code(key, count), `{key} wraps index zero`)
	for index, line in list do
		local _, text, _, _, lineSeconds = Lines.Read(Lines.Code(key, index))
		assert(text == line and lineSeconds == expectedSeconds(key, line), `{key} reads line {index}`)
	end

	local wordsEmoji, wordsText, _, _, wordsSeconds = Lines.Read(Lines.Code(key, 1, Lines.Forms.Words))
	assert(wordsEmoji == "" and wordsText == list[1], `{key} words form hides the emoji`)
	assert(wordsSeconds == expectedSeconds(key, list[1]), `{key} words form keeps its time`)
	local onlyEmoji, onlyText, _, _, onlySeconds = Lines.Read(Lines.Code(key, 1, Lines.Forms.Emoji))
	assert(onlyEmoji == emoji and onlyText == "" and onlySeconds == 2, `{key} emoji form hides the text`)

	local iconEmoji, iconText = Lines.Read(Lines.Code(key, 1, Lines.Forms.Both, Lines.Icon.Gun))
	assert(iconEmoji == "🔫" and iconText == list[1], `{key} shows an icon override`)
	local hiddenIcon = Lines.Read(Lines.Code(key, 1, Lines.Forms.Words, Lines.Icon.Gun))
	assert(hiddenIcon == "", `{key} words form hides an icon override`)

	local serial = Lines.Code(key, 1, nil, nil, 9)
	assert(serial == Lines.Code(key, 1, nil, nil, 1) and serial ~= code, `{key} wraps its serial`)
	assert(Lines.Key(serial) == key and select(2, Lines.Read(serial)) == list[1], `{key} ignores the serial`)
	local largest = Lines.Code(key, count, 3, 63, 7)
	assert(largest < 2 ^ 27 and Lines.Key(largest) == key, `{key} fits its largest code`)
end

local emptyEmoji, emptyText, emptyColour, emptyVoice, emptySeconds = Lines.Read(0)
assert(emptyEmoji == "" and emptyText == "" and emptyColour == "#FFFFFF", "code zero reads nothing")
assert(emptyVoice == "None" and emptySeconds == 0, "code zero is silent")
assert(Lines.Key(0) == nil and Lines.Key(256) == nil and Lines.Key(-5) == nil, "invalid codes have no key")
assert(Lines.Code("NotAKey", 1) == 0 and Lines.Count("NotAKey") == 0, "unknown keys encode to zero")
