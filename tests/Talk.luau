--!strict

local Talk = require("../src/shared/Sandbox/Talk")

local kindNames = {
	[Talk.Kinds.Social] = "Social",
	[Talk.Kinds.Question] = "Question",
	[Talk.Kinds.Order] = "Order",
	[Talk.Kinds.Unknown] = "Unknown",
}

local cases: { { string } } = {
	{ "follow me", "Order", "Follow" },
	{ "FOLLOW ME!!!", "Order", "Follow" },
	{ "folow me plz", "Order", "Follow" },
	{ "come with me", "Order", "Follow" },
	{ "pleeease follow meee", "Order", "Follow" },
	{ "come here", "Order", "Come" },
	{ "c'mere", "Order", "Come" },
	{ "get over here!", "Order", "Come" },
	{ "go away", "Order", "Go" },
	{ "get lost", "Order", "Go" },
	{ "leave me alone", "Order", "Go" },
	{ "run away!!", "Order", "Run" },
	{ "RUN", "Order", "Run" },
	{ "hide", "Order", "Hide" },
	{ "duck!", "Order", "Hide" },
	{ "stand on it", "Order", "StandOn" },
	{ "climb up there", "Order", "StandOn" },
	{ "get in the car", "Order", "GetIn" },
	{ "hop in", "Order", "GetIn" },
	{ "pick it up", "Order", "PickUp" },
	{ "grab that", "Order", "PickUp" },
	{ "jump", "Order", "Jump" },
	{ "jumpp", "Order", "Jump" },
	{ "hop hop", "Order", "Jump" },
	{ "dance", "Order", "Dance" },
	{ "dnace pls", "Order", "Dance" },
	{ "can you dance?", "Order", "Dance" },
	{ "boogie", "Order", "Dance" },
	{ "keep dancing", "Order", "Dance" },
	{ "go dance", "Order", "Dance" },
	{ "kneel", "Order", "Kneel" },
	{ "kneal", "Order", "Kneel" },
	{ "get on your knees", "Order", "Kneel" },
	{ "turn around", "Order", "Turn" },
	{ "sit down", "Order", "Sit" },
	{ "sitt", "Order", "Sit" },
	{ "lay down", "Order", "Lie" },
	{ "lie down", "Order", "Lie" },
	{ "stand up", "Order", "Stand" },
	{ "get up", "Order", "Stand" },
	{ "fight him", "Order", "Fight" },
	{ "attack!", "Order", "Fight" },
	{ "punch that guy", "Order", "Fight" },
	{ "beat him up", "Order", "Fight" },
	{ "fight me", "Order", "FightMe" },
	{ "punch me", "Order", "FightMe" },
	{ "hit me if you can", "Order", "FightMe" },
	{ "let's fight", "Order", "FightMe" },
	{ "help him", "Order", "Help" },
	{ "help them", "Order", "Help" },
	{ "help!", "Order", "Help" },
	{ "help me", "Order", "HelpMe" },
	{ "hlep me", "Order", "HelpMe" },
	{ "save me!!!", "Order", "HelpMe" },
	{ "heal me", "Order", "HelpMe" },
	{ "bring it here", "Order", "Bring" },
	{ "fetch", "Order", "Bring" },
	{ "gimme that", "Order", "Bring" },
	{ "pull it out", "Order", "PullOut" },
	{ "pull out", "Order", "PullOut" },
	{ "hands up", "Order", "HandsUp" },
	{ "put ur hands up", "Order", "HandsUp" },
	{ "stick em up", "Order", "HandsUp" },
	{ "wave", "Order", "Wave" },
	{ "wave at me", "Order", "Wave" },
	{ "say hi", "Order", "Wave" },
	{ "clap", "Order", "Clap" },
	{ "applaud", "Order", "Clap" },
	{ "point at it", "Order", "Point" },
	{ "stretch", "Order", "Stretch" },
	{ "warm up", "Order", "Stretch" },
	{ "drop it", "Order", "Drop" },
	{ "let go", "Order", "Drop" },
	{ "look at me", "Order", "Look" },
	{ "watch this", "Order", "Look" },
	{ "stay", "Order", "Stay" },
	{ "don't move", "Order", "Stay" },
	{ "do not go", "Order", "Stay" },
	{ "stop", "Order", "Stop" },
	{ "stahp", "Order", "Stop" },
	{ "halt!", "Order", "Stop" },
	{ "don't dance", "Order", "Stop" },
	{ "dont jump", "Order", "Stop" },
	{ "never jump again", "Order", "Stop" },
	{ "stop dancing", "Order", "Stop" },
	{ "do not hit me", "Order", "Stop" },
	{ "nvm", "Order", "Stop" },
	{ "free", "Order", "Free" },
	{ "untie him", "Order", "Free" },
	{ "be quiet", "Order", "Quiet" },
	{ "shut up", "Order", "Quiet" },
	{ "shhhhh", "Order", "Quiet" },
	{ "scream", "Order", "Scream" },
	{ "yell", "Order", "Scream" },
	{ "calm down", "Order", "Calm" },
	{ "chill", "Order", "Calm" },
	{ "relax", "Order", "Calm" },
	{ "laugh", "Order", "Laugh" },
	{ "giggle", "Order", "Laugh" },
	{ "cry", "Order", "Cry" },
	{ "sob", "Order", "Cry" },
	{ "sing", "Order", "Sing" },
	{ "sing a song", "Order", "Sing" },
	{ "nod", "Order", "Nod" },
	{ "shrug", "Order", "Shrug" },
	{ "do it again", "Order", "Again" },
	{ "one more time", "Order", "Again" },
	{ "watch out", "Order", "Warn" },
	{ "look out!", "Order", "Warn" },
	{ "be careful", "Order", "Warn" },
	{ "get out", "Order", "GetOut" },
	{ "get out of the car", "Order", "GetOut" },
	{ "cheer", "Order", "Cheer" },
	{ "line up", "Order", "LineUp" },
	{ "get in line", "Order", "LineUp" },
	{ "scatter", "Order", "Scatter" },
	{ "disperse", "Order", "Scatter" },
	{ "look up", "Order", "LookUp" },
	{ "freeze", "Order", "Freeze" },
	{ "play dead", "Order", "PlayDead" },
	{ "salute", "Order", "Salute" },
	{ "bow", "Order", "Bow" },
	{ "flex", "Order", "Flex" },
	{ "hug me", "Order", "Hug" },
	{ "spin", "Order", "Spin" },
	{ "twirl", "Order", "Spin" },
	{ "crawl", "Order", "Crawl" },
	{ "wait", "Order", "Wait" },
	{ "hold on", "Order", "Wait" },
	{ "sleep", "Order", "Sleep" },
	{ "nap", "Order", "Sleep" },
	{ "wake up", "Order", "WakeUp" },
	{ "swim", "Order", "Swim" },
	{ "go swimming", "Order", "Swim" },
	{ "pray", "Order", "Pray" },
	{ "thumbs up", "Order", "ThumbsUp" },
	{ "be my bodyguard", "Order", "Guard" },
	{ "watch my back", "Order", "Guard" },
	{ "take my weapon", "Order", "Arm" },
	{ "duel him", "Order", "Duel" },
	{ "everyone dance", "Order", "Dance" },
	{ "dance you idiot", "Order", "Dance" },
	{ "lol ok, now dance", "Order", "Dance" },
	{ "hi! follow me", "Order", "Follow" },
	{ "what is your name? also jump", "Order", "Jump" },
	{ "what's your name?", "Question", "Name" },
	{ "whats ur name", "Question", "Name" },
	{ "who are you", "Question", "WhoAreYou" },
	{ "how are you", "Question", "HowAreYou" },
	{ "how r u", "Question", "HowAreYou" },
	{ "hru", "Question", "HowAreYou" },
	{ "are you ok?", "Question", "AreYouOkay" },
	{ "r u okay", "Question", "AreYouOkay" },
	{ "u ok?", "Question", "AreYouOkay" },
	{ "what happened", "Question", "WhatHappened" },
	{ "who did this", "Question", "WhoHurt" },
	{ "who hurt you?", "Question", "WhoHurt" },
	{ "are we friends", "Question", "Friends" },
	{ "be my freind", "Question", "Friends" },
	{ "are you scared?", "Question", "Scared" },
	{ "do you like pizza", "Question", "Like" },
	{ "do you like to dance", "Question", "Like" },
	{ "where are you going", "Question", "Where" },
	{ "wat r u doin", "Question", "Doing" },
	{ "wyd", "Question", "Doing" },
	{ "what are you doing", "Question", "Doing" },
	{ "how old are you", "Question", "Age" },
	{ "tell me a joke", "Question", "TellJoke" },
	{ "why", "Question", "Why" },
	{ "y tho", "Question", "Why" },
	{ "are you hungry", "Question", "Hungry" },
	{ "whats your favorite color", "Question", "Favorite" },
	{ "do you remember me?", "Question", "Remember" },
	{ "hey, do you know me", "Question", "Remember" },
	{ "what did you see", "Question", "Saw" },
	{ "did you see that??", "Question", "Saw" },
	{ "hi, how are you?", "Question", "HowAreYou" },
	{ "hello", "Social", "Hello" },
	{ "hiii", "Social", "Hello" },
	{ "hey", "Social", "Hello" },
	{ "yo", "Social", "Hello" },
	{ "sup", "Social", "Hello" },
	{ "bye", "Social", "Bye" },
	{ "see ya", "Social", "Bye" },
	{ "cya", "Social", "Bye" },
	{ "thanks", "Social", "Thanks" },
	{ "thank you", "Social", "Thanks" },
	{ "thx", "Social", "Thanks" },
	{ "ty", "Social", "Thanks" },
	{ "sorry", "Social", "Sorry" },
	{ "my bad", "Social", "Sorry" },
	{ "soz", "Social", "Sorry" },
	{ "you are cool", "Social", "Compliment" },
	{ "good job", "Social", "Compliment" },
	{ "nice", "Social", "Compliment" },
	{ "ur awesome", "Social", "Compliment" },
	{ "you are stupid", "Social", "Insult" },
	{ "ur dumb", "Social", "Insult" },
	{ "noob", "Social", "Insult" },
	{ "stoopid", "Social", "Insult" },
	{ "i will hurt you", "Social", "Threat" },
	{ "i'm gonna kill you", "Social", "Threat" },
	{ "i love you", "Social", "Love" },
	{ "ily", "Social", "Love" },
	{ "yes", "Social", "Yes" },
	{ "yeah", "Social", "Yes" },
	{ "yep", "Social", "Yes" },
	{ "ok", "Social", "Yes" },
	{ "no", "Social", "No" },
	{ "nope", "Social", "No" },
	{ "never!", "Social", "No" },
	{ "lol", "Social", "Laugh" },
	{ "hahaha", "Social", "Laugh" },
	{ "lmao", "Social", "Laugh" },
	{ "knock knock", "Social", "Joke" },
	{ "yay", "Social", "Cheer" },
	{ "don't worry", "Social", "Calm" },
	{ "it's ok", "Social", "Calm" },
	{ "hugs", "Social", "Hug" },
	{ "", "Unknown", "Unknown" },
	{ "   ", "Unknown", "Unknown" },
	{ "🙂🙂🙂", "Unknown", "Unknown" },
	{ "asdfghjkl", "Unknown", "Unknown" },
	{ "what is that?", "Unknown", "Unknown" },
	{ "are you a banana?", "Unknown", "Unknown" },
	{ "!!!???", "Unknown", "Unknown" },
	{ "idk", "Unknown", "Unknown" },
	{ string.rep("a", 500), "Unknown", "Unknown" },
}

local problems: { string } = {}
local seen: { [string]: boolean } = {}

for _, case in cases do
	local text, kind, name = case[1], case[2], case[3]
	local intent = Talk.Parse(text)
	local gotKind, gotName = kindNames[intent.Kind], Talk.Name(intent)
	if gotKind ~= kind or gotName ~= name then
		table.insert(problems, `"{text}" should be {kind} {name}, got {gotKind} {gotName}`)
	end
	seen[`{kind} {name}`] = true
end

local listsByKind: { [string]: { string } } = {
	Order = Talk.Orders,
	Social = Talk.Socials,
	Question = Talk.Questions,
}
for kind, names in listsByKind do
	for _, name in names do
		if not seen[`{kind} {name}`] then
			table.insert(problems, `no example sentence for {kind} {name}`)
		end
	end
end

local flagCases: { { any } } = {
	{ "everyone dance", "Group", true },
	{ "thank you all", "Group", true },
	{ "yall jump", "Group", true },
	{ "you guys follow me", "Group", true },
	{ "dance", "Group", false },
	{ "are you all right", "Group", false },
	{ "can you please dance", "Polite", true },
	{ "could you sit", "Polite", true },
	{ "pls jump", "Polite", true },
	{ "jump", "Polite", false },
	{ "dance you idiot", "Rude", true },
	{ "shut up", "Rude", true },
	{ "i will kill you", "Rude", true },
	{ "my bad", "Rude", false },
	{ "pick up the trash", "Rude", false },
	{ "be quiet", "Rude", false },
}

for _, case in flagCases do
	local intent = Talk.Parse(case[1])
	local flags = { Group = intent.Group, Polite = intent.Polite, Rude = intent.Rude }
	if flags[case[2]] ~= case[3] then
		table.insert(problems, `"{case[1]}" should have {case[2]} = {case[3]}`)
	end
end

assert(#problems == 0, `{#problems} talk problems:\n{table.concat(problems, "\n")}`)

assert(Talk.Parse("follow me please").Words == 3, "words are counted")
assert(Talk.Parse("don't, move").Words == 2, "punctuation is not a word")
assert(Talk.Parse("").Words == 0, "an empty message has no words")
local long = Talk.Parse(string.rep("dance ", 100))
assert(long.Words <= 100 and Talk.Name(long) == "Dance", "long messages are clamped to the max length")
local _, _, longFlags = Talk.Pack(long)
assert(longFlags % 32 == 31, "packed word counts saturate at 31")

local kinds: { { Kind: number, Names: { string } } } = {
	{ Kind = Talk.Kinds.Order, Names = Talk.Orders },
	{ Kind = Talk.Kinds.Social, Names = Talk.Socials },
	{ Kind = Talk.Kinds.Question, Names = Talk.Questions },
}
for _, list in kinds do
	local kind, names = list.Kind, list.Names
	assert(#names >= 1 and #names <= 255, "every list fits in a byte")
	for code, name in names do
		for flags = 0, 7 do
			local intent = {
				Kind = kind,
				Code = code,
				Words = code % 32,
				Polite = flags % 2 == 1,
				Group = flags % 4 >= 2,
				Rude = flags >= 4,
			}
			local packedKind, packedCode, packedFlags = Talk.Pack(intent)
			local back = Talk.Unpack(packedKind, packedCode, packedFlags)
			assert(back, `{name} unpacks`)
			assert(
				back.Kind == kind and back.Code == code and back.Words == intent.Words,
				`{name} round-trips`
			)
			assert(back.Polite == intent.Polite and back.Group == intent.Group, `{name} keeps its flags`)
			assert(back.Rude == intent.Rude and Talk.Name(back) == name, `{name} keeps its name`)
		end
	end
end

assert(Talk.Order.Follow == 1 and Talk.Orders[60] == "ThumbsUp", "orders keep their codes")
assert(Talk.Social.Hello == 1 and Talk.Socials[15] == "Hug", "socials keep their codes")
assert(Talk.Question.Name == 1 and Talk.Questions[16] == "Favorite", "questions keep their codes")
assert(
	table.isfrozen(Talk) and table.isfrozen(Talk.Kinds) and table.isfrozen(Talk.Orders),
	"tables are frozen"
)
assert(Talk.Unpack(Talk.Kinds.Unknown, 0, 0), "unknown with code zero unpacks")
local unknown =
	{ Kind = Talk.Kinds.Unknown, Code = 0, Words = 0, Polite = false, Group = false, Rude = false }
assert(Talk.Name(unknown) == "Unknown", "unknown intents are named Unknown")
assert(Talk.Name(Talk.Parse("can you dance")) == "Dance", "names come from the matching list")

local rejected: { { any } } = {
	{ "3", 1, 0 },
	{ nil, 1, 0 },
	{ true, 1, 0 },
	{ {}, 1, 0 },
	{ 3, "1", 0 },
	{ 3, 1, "0" },
	{ 1.5, 1, 0 },
	{ 3, 1.5, 0 },
	{ 3, 1, 0.5 },
	{ 0, 1, 0 },
	{ 5, 1, 0 },
	{ -1, 1, 0 },
	{ 3, 0, 0 },
	{ 1, 0, 0 },
	{ 2, 0, 0 },
	{ 3, #Talk.Orders + 1, 0 },
	{ 1, #Talk.Socials + 1, 0 },
	{ 2, #Talk.Questions + 1, 0 },
	{ 4, 1, 0 },
	{ 3, 1, 256 },
	{ 3, 1, -1 },
	{ 0 / 0, 1, 0 },
	{ 3, 0 / 0, 0 },
	{ 3, 1, 0 / 0 },
	{ math.huge, 1, 0 },
	{ 3, math.huge, 0 },
	{ 3, 1, math.huge },
}
for index, values in rejected do
	assert(Talk.Unpack(values[1], values[2], values[3]) == nil, `bad packet {index} is rejected`)
end

local suffixes = { "", " please", " now!!", " lol", ", ok?", " u guys", " pleeease", " xyzzy plugh", " 🙂" }
local messages: { string } = {}
for index = 1, 2000 do
	local base = cases[(index - 1) % #cases + 1][1]
	table.insert(messages, string.sub(base, 1, 150) .. suffixes[index % #suffixes + 1] .. ` {index}`)
end
local started = os.clock()
for _, message in messages do
	Talk.Parse(message)
end
local elapsed = os.clock() - started
assert(elapsed < 0.5, `parsing 2000 messages took {elapsed} s`)
