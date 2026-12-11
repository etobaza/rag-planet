--!strict

local Forms = table.freeze({ Both = 0, Words = 1, Emoji = 2 })

local Colors: { [string]: string } = table.freeze({
	Calm = "#FFFFFF",
	Hurt = "#FFD9A8",
	Alarm = "#FFC94D",
	Sad = "#BFD3EA",
	Angry = "#FF9E5E",
	Cold = "#BDECF8",
	Zombie = "#B2DC8C",
	Party = "#D9BFF5",
})

local keys: { string } = {}
local keyIndexes: { [string]: number } = {}
local say: { [string]: { string } } = {}
local emojis: { [string]: string } = {}
local tones: { [string]: string } = {}
local voices: { [string]: string } = {}
local replies: { [string]: boolean } = {}

local function add(
	key: string,
	tone: string,
	emoji: string,
	voice: string,
	isReply: boolean,
	list: { string }
)
	table.insert(keys, key)
	keyIndexes[key] = #keys
	say[key] = table.freeze(list)
	emojis[key] = emoji
	tones[key] = tone
	voices[key] = voice
	replies[key] = isReply
end

add("Calm", "Calm", "🙂", "Chatter", false, {
	"Lovely day for it.",
	"Hm hm hmm, la la.",
	"Not a single hero in the sky. Suspicious.",
	"I should really water my fern.",
	"Pigeons look smug today.",
	"My knees creak. Is that normal for vinyl?",
	"Day off. Nobody throw me, please.",
	"I love this park. Mostly.",
	"Did I leave the oven on? Do I own an oven?",
	"Fresh air. Good for the seams.",
	"Clouds are just sky pillows, really.",
	"I wonder what heroes eat for breakfast.",
	"Still got all my limbs. Lucky day.",
	"Ah, the smell of cut grass and rocket fuel.",
	"Hudson Reach. Never a dull moment.",
	"One day I'll learn to fly. On purpose.",
	"My warranty expired last Tuesday.",
	"Sun's out. Capes out.",
	"I think that bench is looking at me.",
	"Walk, walk, walk. Very relaxing.",
	"Somebody should build a nicer fountain.",
	"Peaceful. Too peaceful.",
	"I'm rated for thirty bumps a day. Easy.",
	"Is it lunch? It feels like lunch.",
	"Note to self: avoid the pond today.",
	"Life's good when nobody's yelling.",
	"I've been dented in every corner of this park.",
	"Ducks never get thrown. Lucky ducks.",
})

add("Greet", "Calm", "👋", "Chatter", false, {
	"Oh, hi there!",
	"Hey! Lovely cape.",
	"Morning! Or whatever time it is.",
	"Hello, friend.",
	"Fancy seeing you here.",
	"Hi! Please don't throw me.",
	"Afternoon, hero.",
	"Welcome to the park!",
	"Hey there, stranger.",
	"Oh! You startled me. Hi.",
	"Howdy!",
	"Nice to meet you. Probably.",
	"Hello! Mind the pond.",
	"Hey, how's the saving going?",
	"Greetings, citizen of the sky.",
	"Hiya! Great weather for flying.",
	"Yo! Looking heroic today.",
	"Ah, a visitor. Hello!",
	"Hi! I'm harmless. Mostly hollow.",
	"Hey hey! What brings you here?",
	"Hello! Don't mind me, just existing.",
	"Oh hey, I've seen you on the news.",
	"Hi! Your boots are very shiny.",
	"Good day to you!",
	"Well, hi there.",
	"Hi! Nice of you to walk. Most people fly.",
})

add("GreetWarm", "Calm", "❤️", "Chatter", false, {
	"Hey, it's you! My favorite!",
	"There's my buddy!",
	"Oh good, a friendly face.",
	"You came back! I missed you.",
	"Hi, pal! Saved anyone today?",
	"My favorite hero! Hello!",
	"Always nice to see you.",
	"Hey friend! Want to hang out?",
	"Hello again, you legend.",
	"You! Yes! Best day already.",
	"My good friend! Hi hi hi!",
	"There you are! Park's better now.",
	"Look who it is! Come here!",
})

add("GreetWary", "Alarm", "🤨", "Chatter", false, {
	"Oh. It's you.",
	"I remember you. Keep your hands down.",
	"Hi. Please stay over there.",
	"You again. I'm watching you.",
	"Hello... from a safe distance.",
	"Don't even think about it.",
	"I still have the dent, you know.",
	"Hey. No throwing today, deal?",
	"Oh great. The one from the pond incident.",
	"Morning. Hands where I can see them.",
	"I'm not falling for it twice.",
	"Hi. My lawyer says hi too.",
	"Step one more inch and I scream.",
})

add("Curious", "Calm", "🤔", "Chatter", false, {
	"What's that?",
	"Huh. That's new.",
	"Interesting...",
	"Was that there yesterday?",
	"Hmm, what are you up to?",
	"Ooh, what does this do?",
	"Is that a bird? A plane? A hero?",
	"Something smells like ozone.",
	"Huh? Who left that there?",
	"I have so many questions.",
	"Should I touch it? I shouldn't touch it.",
	"Hm. That's a puzzle.",
	"Wait, what's going on over there?",
})

add("Chat", "Calm", "🙂", "Chatter", false, {
	"So, how's the family?",
	"Did you see the news?",
	"Nice weather, huh?",
	"How many times did you get thrown today?",
	"You ever wonder why we're hollow?",
	"Heard the fountain's getting fixed.",
	"Your seams look great today.",
	"Did you catch the hero show yesterday?",
	"Rough week. Got launched twice.",
	"You try the new hot dog cart?",
	"My cousin got a job as a scarecrow.",
	"Any plans for the weekend?",
	"Think the heroes ever get tired?",
	"Saw a cape on the bus today.",
	"So, still working at the test track?",
	"You look taller. New shoes?",
	"I joined a book club. Nobody reads.",
	"What's your insurance like?",
	"Did you hear what happened by the pond?",
	"I'm thinking of taking up yoga.",
	"Ever been to the top of the tower?",
	"Got any gossip?",
	"My doctor says I need less impact.",
	"You still doing the crossword?",
	"Who do you think is the strongest hero?",
	"I had the weirdest dream about gravity.",
})

add("ChatReply", "Calm", "🙂", "Chatter", false, {
	"Oh, you know. Same old.",
	"Ha! Tell me about it.",
	"Really? No way.",
	"Can't complain. Well, I could.",
	"Mm-hm. Mm-hm. Totally.",
	"That's what I said!",
	"Fair point.",
	"Three times before lunch, honestly.",
	"Don't get me started.",
	"Oh, it's been a week.",
	"Sounds about right.",
	"My nephew said the same thing.",
	"I try not to think about it.",
	"You're telling me.",
	"Huh. Never thought of that.",
	"Classic Hudson Reach.",
	"Yeah, my seams are holding up.",
	"Ha, good one.",
	"Wild. Absolutely wild.",
	"I heard it was worse than that.",
	"Can't argue with that.",
	"No idea, but I love it.",
	"Same. Exactly the same.",
	"Oof. Rough.",
	"Well, at least the weather's nice.",
	"Don't let the heroes hear you say that.",
})

add("Gossip", "Calm", "👀", "Chatter", false, {
	"Did you see that hero toss Dave into the pond?",
	"Someone launched Gerald clean over the trees.",
	"I heard a hero lifted a whole bus today.",
	"Somebody's been juggling dummies by the fountain.",
	"Psst. Someone set the hedge on fire again.",
	"They say a hero flew straight through the clock.",
	"Word is, Linda's still stuck in the tree.",
	"A hero ran so fast my hat left without me.",
	"Somebody dropped Mel from the clouds. Twice.",
	"I saw a hero bowling with us. With us!",
	"The new one hits harder than the last one.",
	"Heard a hero fixed the fountain. Then broke it.",
	"Did you hear? Someone hugged a zombie.",
	"Rumor has it that cape is just a towel.",
})

add("GossipGood", "Calm", "🙂", "Chatter", false, {
	"That hero caught me mid-fall. Lovely person.",
	"The one in the cape? Patched up three of us.",
	"Now that is a proper hero.",
	"They helped Gerald up. So polite.",
	"That one put out the fire on Brenda. Legend.",
	"Best hero in the park, if you ask me.",
	"Never threw a single dummy. Very rare.",
	"Carried me home once. Nice view.",
	"That hero waves back. Every time!",
	"Saved my hat from the pond. Hero stuff.",
	"Gentle landing, kind words. Top marks.",
	"I'd write them a fan letter, if I could spell.",
	"That one tips the repair crew. Classy.",
})

add("GossipBad", "Alarm", "👀", "Chatter", false, {
	"Watch out for that one. Pond tosser.",
	"Don't stand near them. Trust me.",
	"That's the one who threw Dave over the tower.",
	"Steer clear. They punch first, wave later.",
	"Hide your limbs. That one's back.",
	"Psst. Menace at twelve o'clock.",
	"They set three of us on fire before lunch.",
	"My insurance won't cover that one.",
	"Keep walking. Don't make eye contact.",
	"That one's why the fountain has a dent.",
	"Every time they show up, someone flies.",
	"Danger. Capital D. Right there.",
	"Rumor is they bowl with dummies. With us!",
})

add("View", "Calm", "😌", "Chatter", false, {
	"What a view.",
	"You can see the whole city from here.",
	"Grass feels nice. Very grassy.",
	"Look at that skyline. Gorgeous.",
	"I could sit here all day.",
	"The towers sparkle at this hour.",
	"Ahh. Sun on the vinyl.",
	"Clouds are moving fast today.",
	"Look, heroes flying in formation.",
	"Best seat in Hudson Reach.",
	"Peaceful. Just me and the ducks.",
	"Sunsets here are something else.",
	"I'll never get tired of this.",
})

add("Bored", "Calm", "😐", "Chatter", false, {
	"Bored. So bored.",
	"Nothing ever happens. Except everything.",
	"I counted every blade of grass. Twice.",
	"Somebody throw something. Not me.",
	"Is it tomorrow yet?",
	"I could really go for some chaos.",
	"Ugh. Watching paint dry would be a treat.",
	"Same bench, same pigeon, same me.",
	"Tap tap tap. Hm.",
	"I've done this walk forty times today.",
	"Maybe I'll learn to whistle.",
	"Wake me when something explodes.",
})

add("Watch", "Party", "😮", "Surprise", false, {
	"Whoa! Look at that!",
	"Ooh, what's it doing?",
	"Do it again!",
	"That's amazing!",
	"Ha! Did you see that?",
	"Oooh. Aaah.",
	"Best show in the park!",
	"Is that safe? Do it anyway!",
	"I can't look away!",
	"Wow, wow, wow!",
	"Encore! Encore!",
	"Somebody get me a snack. This is good.",
})

add("Film", "Party", "📱", "Chatter", false, {
	"Hold on, I'm filming this!",
	"This is going straight online.",
	"Nobody move, I'm recording.",
	"Ooh, this'll get so many likes.",
	"Can you do that again? Battery died.",
	"Wait, was I recording? Was I?",
	"Smile for the camera!",
	"Slow motion. Nice.",
	"My followers are gonna lose it.",
	"Vertical or sideways? Doesn't matter. Film!",
	"Got it! Got it! Oh, thumb over the lens.",
	"Live from the park, this is wild!",
	"Zoom in, zoom in!",
})

add("Stretch", "Calm", "🙂", "Effort", false, {
	"Mmmf. Good stretch.",
	"Ooh, that's the spot.",
	"Crack. Pop. Ahh.",
	"Gotta keep the joints limber.",
	"Is it that time already?",
	"Touch the toes... almost.",
	"Arms up. Arms down. Exercise!",
	"My back makes a sound like a door.",
	"Running late. Probably.",
	"Hmm, where did the day go?",
	"One more stretch. And one more.",
})

add("Yawn", "Calm", "🥱", "None", false, {
	"Hwaaaah...",
	"Mmmh. Long day.",
	"Excuse me. Yaaawn.",
	"Ahh. Need a nap.",
	"Yawning is contagious. Sorry.",
	"Hoooaaam.",
	"So... comfy... grass...",
	"Nap time soon.",
})

add("Relief", "Calm", "😌", "Chatter", false, {
	"Phew. That was close.",
	"Is it over? Oh, thank goodness.",
	"Okay. Okay. Breathing.",
	"Still in one piece!",
	"That's enough excitement for a week.",
	"I'm fine! Totally fine!",
	"My heart's still racing. Do I have a heart?",
	"Safe. Finally.",
	"Note to self: never do that again.",
	"Ha. Ha. I knew we'd be okay.",
	"Calm down, seams. We made it.",
	"Danger's gone. Back to the bench.",
})

add("Thanks", "Calm", "😊", "Chatter", false, {
	"Thank you!",
	"Much better.",
	"You're a lifesaver.",
	"Thanks a million!",
	"I owe you big.",
	"Oh, how kind!",
	"Bless your cape.",
	"Thanks, friend!",
	"That was really nice of you.",
	"Cheers!",
	"You didn't have to, but thanks!",
	"Brilliant, thank you!",
	"My hero. Well, my helper.",
	"I'll tell everyone how nice you are.",
	"Ah, much appreciated.",
	"Thank you kindly.",
	"You made my day!",
	"Gratitude level: maximum.",
	"That's the nicest thing all week.",
	"I'll name my next fern after you.",
	"Thanks! I won't forget this.",
	"Wow. Thank you. Really.",
	"Big thanks from a small dummy.",
})

add("Hero", "Party", "🤩", "Laugh", false, {
	"My hero!",
	"You caught me! You actually caught me!",
	"Saved! I'm saved!",
	"Nobody's ever caught me before!",
	"You're amazing! Can I hug you?",
	"I owe you my whole life! All of it!",
	"So heroic! Do it again! No, don't.",
	"Best rescue ever!",
	"I'm telling everyone about you!",
	"Ha ha! Alive! Thanks to you!",
	"A real hero! Right here!",
	"Wait till my mom hears about this!",
	"You flew in like a legend!",
	"Ten out of ten rescue. Would fall again.",
	"Hero! Hero! Hero!",
})

add("Revived", "Calm", "😌", "Surprise", false, {
	"What just happened?",
	"I saw a light... it was a lamp post.",
	"Back again!",
	"Did I miss anything?",
	"Whoa. Am I rebooted?",
	"Huh? Where's my hat?",
	"I had the strangest dream.",
	"Factory reset complete. I think.",
	"I'm alive! Probably!",
	"Five more minutes...",
	"Was I gone long?",
	"Who turned the world back on?",
	"I feel brand new. Smell new too.",
	"What day is it? What year?",
})

add("Sleepy", "Calm", "🥱", "Groan", false, {
	"So... sleepy...",
	"Zzz... huh? I'm up.",
	"Can't... keep... eyes open.",
	"Just resting my eyelids.",
	"Mmmh. Bed. Need bed.",
	"Somebody carry me home.",
	"Is it bedtime yet?",
	"I could sleep on this bench.",
	"Eyes heavy. Very heavy.",
	"Nap. Now. Please.",
})

add("Sit", "Calm", "😌", "None", false, {
	"Ahh, that's better.",
	"Sitting is underrated.",
	"Oof. My legs thank me.",
	"Nice spot. Mine now.",
	"Taking five.",
	"Grass is surprisingly comfy.",
	"A little sit never hurt anyone.",
	"Don't mind me. Just sitting.",
	"I'll stand up later. Maybe.",
	"Mmm. Good bench.",
})

add("Grave", "Sad", "💀", "None", false, {
	"Rest easy, old friend.",
	"Miss you, buddy.",
	"Brought you some flowers.",
	"You'd have loved today's chaos.",
	"Still haven't fixed the fountain. You'd laugh.",
	"Gone but not forgotten.",
	"Save me a spot. Not too soon, though.",
	"Sorry I'm late. Got thrown on the way.",
	"The park's quieter without you.",
	"I told them you'd want a bigger stone.",
})

add("Tour", "Party", "🚩", "Chatter", false, {
	"Ooh, is that the famous fountain?",
	"Take my picture with the statue!",
	"Are the heroes real? They look real!",
	"Wait for me! I'm with the flag!",
	"Is this the part where we get thrown?",
	"So many capes! So many!",
	"Can we see a rescue? Please?",
	"Where's the gift shop?",
	"I came all this way for this park!",
	"Can we feed the ducks?",
	"Following the flag! Following the flag!",
	"My feet hurt but I'm having fun!",
	"Is it safe here? The brochure said safe.",
})

add("Guide", "Calm", "🚩", "Chatter", false, {
	"Stay close to the flag, folks!",
	"On your left, the famous dented fountain.",
	"This park has survived nine hero battles.",
	"Please do not feed the heroes.",
	"If you are thrown, please rejoin the group.",
	"The pond is shallow but very wet.",
	"Hudson Reach has more heroes than mailboxes.",
	"Note the scorch marks. Very historic.",
	"That tower has been rebuilt four times.",
	"Keep your limbs inside the tour at all times.",
	"Photos are fine. Flash may attract heroes.",
	"Our graveyard is small but well kept.",
	"Lunch in ten. Unless something explodes.",
	"Up ahead, the bench where Gerald was launched.",
	"Questions? Save them for after the landing.",
})

add("FanLove", "Party", "🤩", "Laugh", false, {
	"Oh my gosh, it's you!",
	"I'm your biggest fan! Huge!",
	"I have your poster on my wall!",
	"Can I touch the cape? Just once?",
	"You're even cooler in person!",
	"I knew you'd come to this park!",
	"Do the pose! Do the pose!",
	"I named my goldfish after you!",
	"I can't breathe! I'm so happy!",
	"My friends will never believe this!",
	"You're my favorite! Don't tell the others!",
	"Eee! A real hero! Eeee!",
	"I've watched every rescue you did!",
	"Fly over me! Please! Just once!",
})

add("Autograph", "Party", "🤩", "Chatter", false, {
	"Could you sign my arm? It's vinyl, it's fine.",
	"Autograph, please! Right here!",
	"Sign my hat! No, my other hat!",
	"Make it out to me! Your biggest fan!",
	"Can I get a signature? I brought a pen!",
	"Sign it 'to my best friend'! Please?",
	"I'll frame it! I'll never wash it!",
	"Just your initials! Anything!",
	"Sign my forehead! I'm serious!",
	"One autograph and I'll leave. Probably.",
	"Wait, wait, let me find paper!",
})

add("Sidekick", "Party", "😎", "Laugh", false, {
	"Sidekick here. Basically a hero.",
	"I carry the bag. The important bag.",
	"Did you see me? I helped. A lot.",
	"Hero's busy. I'll take this one.",
	"Don't worry, citizens! Backup is here!",
	"I'm practically the brains of the team.",
	"One day they'll call me the main hero.",
	"I've got a cape too. It's a scarf.",
	"Watch and learn, rookie.",
	"Stand back! I'm semi-trained!",
	"My hero couldn't do it without me.",
	"Sidekick on duty! Fear not! Ish.",
})

add("Adjuster", "Calm", "🧾", "Chatter", false, {
	"That'll be one dented fountain. Sign here.",
	"Was that a hero act or a hobby?",
	"I'm going to need a statement.",
	"Collateral damage. Itemized. Enjoy.",
	"Your premium just went up.",
	"Bench, tree, dummy. Three claims.",
	"Was the dummy thrown or did it fall?",
	"Policy says no coverage for 'whoosh'.",
	"Please initial each scorch mark.",
	"Invoice incoming. It's a long one.",
	"I've seen worse. Not much worse.",
	"We'll need photos of the crater.",
	"Act of hero. Not covered.",
})

add("Repair", "Calm", "😐", "Chatter", false, {
	"Third time this week.",
	"Yep. That's broken.",
	"I'll just fix it again. Sure.",
	"Who keeps doing that?",
	"Lovely. Another crater.",
	"Hand me the big wrench.",
	"Fixed it. Give it an hour.",
	"Overtime again. Great.",
	"Somebody's having fun. Not me.",
	"Patch, paint, pray.",
	"Same bench. Same dent. Same me.",
	"Ten minutes, then it's someone else's problem.",
})

add("Queue", "Calm", "😐", "Chatter", false, {
	"Is this the line?",
	"Long wait today.",
	"Any minute now.",
	"Moving fast. Ha. Not really.",
	"I've been here since Tuesday.",
	"What are we queuing for again?",
	"Patience is a virtue. I'm virtuous.",
	"Nice line. Very orderly.",
	"Excuse me, is this the end?",
	"I'll just wait. As always.",
	"Wonder what's at the front.",
})

add("QueueAngry", "Angry", "😠", "Chatter", false, {
	"Hey! There's a line!",
	"Back of the queue, buddy!",
	"Excuse me? I was here first!",
	"No cutting! Rules are rules!",
	"Wow. Just wow.",
	"Capes don't skip lines!",
	"We've all been waiting!",
	"Rude! Utterly rude!",
	"Do you see the rest of us?",
	"I'm telling the line manager!",
})

add("Sleepwalk", "Calm", "😴", "None", false, {
	"Mmm... five more launches...",
	"No, Mother, the ducks did it...",
	"Zzz... caped... pancakes...",
	"Must... water... the fern...",
	"Mmh... not the pond...",
	"Zzzz... seventeen...",
	"I can fly... I can fly...",
	"Mmm... insurance... claims...",
	"Who moved the moon...",
	"Zzz... hero... autograph... zzz...",
})

add("Prank", "Party", "😏", "Laugh", false, {
	"Hee hee. Got you!",
	"Ha! Your face!",
	"Pranked by a dummy! Ha!",
	"Oops. That was me. Sorry not sorry.",
	"Heh heh heh.",
	"Classic. Absolute classic.",
	"Did you fall for it? You did!",
	"Snort! I'm hilarious.",
	"Don't be mad! It was funny!",
	"Can't catch me! Probably can.",
})

add("WalkHome", "Angry", "😠", "Effort", false, {
	"Thrown out of the park. Again.",
	"Long walk back. Thanks a lot.",
	"Ugh. Which way is the park?",
	"My feet. My poor feet.",
	"Next time, throw me toward home.",
	"Walking. Limping. Mostly limping.",
	"I was having a nice day, you know.",
	"Who throws someone that far?",
	"Ow. Step. Ow. Step.",
	"I'm going to complain to someone.",
})

add("Scared", "Alarm", "😨", "Scared", false, {
	"Whoa, steady!",
	"Put that down!",
	"Not this again!",
	"Keep back!",
	"Please, no!",
	"Eek!",
	"What are you doing?!",
	"I don't like this!",
	"Somebody help!",
	"Okay, okay, calm down!",
	"I'm just a dummy!",
	"Not today, please!",
	"Don't hurt me!",
	"My insurance is terrible!",
	"I have a family! Of ferns!",
	"Mommy!",
	"Easy, easy, easy!",
	"This is not in my contract!",
	"Yikes!",
	"I'm too young to be recycled!",
	"Whoa! Hey! Whoa!",
	"Stay away from me!",
	"Why's it always me?",
})

add("Panic", "Alarm", "😰", "Panic", false, {
	"Run!",
	"Run, everybody!",
	"Aaaah!",
	"Run for your lives!",
	"Outta my way!",
	"Nope! Nope! Nope!",
	"Go go go!",
	"Not like this!",
	"Every dummy for themselves!",
	"Where's the exit?!",
	"Go! Go!",
	"I'm out of here!",
	"Aaaaah! Still running!",
	"Legs, don't fail me now!",
	"Help! Somebody! Anybody!",
	"Wrong way! Other way!",
	"Abandon park!",
	"This is it! This is the end!",
	"Faster! Faster!",
	"Aaaah! Why is it chasing me?!",
	"Run first, ask later!",
	"Small dummies first!",
	"Mayday! Mayday!",
})

add("Beg", "Sad", "😭", "Cry", false, {
	"Please! I'll do anything!",
	"Don't! I'm begging you!",
	"Have mercy!",
	"I just got repaired!",
	"Please, I have a fern to water!",
	"I surrender! Completely!",
	"Hands up! See? Hands!",
	"Take my hat! Just spare me!",
	"I'm not worth it! Really!",
	"Pretty please? With sprinkles?",
	"Not the face! Anything but the face!",
	"I'll be good! I promise!",
	"Please, I'm on my lunch break!",
})

add("Startle", "Alarm", "❗", "Surprise", false, {
	"Whoa!",
	"What was that?!",
	"Gah!",
	"Yikes!",
	"Holy moly!",
	"Ack!",
	"Jeepers!",
	"Where did that come from?!",
	"Ow, my ears!",
	"That was loud!",
	"Huh?! What?!",
	"Did something explode?",
	"I nearly jumped out of my seams!",
})

add("Weapon", "Alarm", "😨", "Scared", false, {
	"Whoa! Point that somewhere else!",
	"Is that real?!",
	"Put it down! Please!",
	"Careful where you point that!",
	"Not at me! Not at me!",
	"That's dangerous, you know!",
	"I'm unarmed! Look!",
	"Hey, hey, let's talk about this.",
	"I don't want any trouble!",
	"Where did you even get that?",
	"That's not a toy! Is it?",
	"Careful! I'm fragile!",
	"Okay, you win! Whatever it is!",
	"Lower it! Slowly!",
})

add("Warn", "Alarm", "⚠️", "Scared", false, {
	"Watch out!",
	"Look out, everybody!",
	"Danger! Over there!",
	"Heads up!",
	"Everyone get back!",
	"Careful! It's not safe!",
	"Don't go that way!",
	"Incoming!",
	"Stay away from there!",
	"Get down! Now!",
	"It's coming this way!",
	"Run, folks! I'm not kidding!",
})

add("BackOff", "Alarm", "😬", "Scared", false, {
	"Easy... easy...",
	"I'm just gonna... back away.",
	"Nice and slow. Nice and slow.",
	"Nope. Not getting closer.",
	"That's sharp. I'm leaving.",
	"Hot! Hot! Backing up!",
	"Okay, personal space, please.",
	"I'll give you some room.",
	"Step back. Step back. Step back.",
	"I'll admire it from over here.",
	"Too close. Way too close.",
})

add("Investigate", "Calm", "🤔", "Chatter", false, {
	"What was that sound?",
	"Hello? Anyone there?",
	"I'm sure it's nothing.",
	"That came from over there.",
	"Hmm. Let me check.",
	"Who's making that racket?",
	"If it's a hero, I'm going home.",
	"Probably just the wind. Or a meteor.",
	"Better have a look.",
	"Curious. Very curious.",
	"Something went bang. Big bang.",
})

add("Spectacle", "Party", "😳", "Surprise", false, {
	"Holy smokes! Look at the size of that!",
	"That's enormous!",
	"Is that a building or a person?",
	"I'm going to need a bigger neck.",
	"Wow. Just... wow.",
	"Nobody's going to believe this!",
	"That's the biggest thing I've ever seen!",
	"Look up! Way up!",
	"Is this real life?",
	"My jaw just hit the floor.",
	"This park is getting weird.",
})

add("Wow", "Party", "😮", "Surprise", false, {
	"Wow!",
	"Whoa! Cool!",
	"No way!",
	"Did they just teleport?",
	"That's incredible!",
	"Ooooh, pretty!",
	"How did they do that?",
	"Magic! Actual magic!",
	"Again! Do it again!",
	"I want one!",
	"Neat!",
	"Science is amazing!",
})

add("OhNo", "Alarm", "😨", "Surprise", false, {
	"Oh no!",
	"Ouch! That looked bad!",
	"Are you okay?!",
	"Oh dear, oh dear.",
	"That's gonna leave a mark!",
	"Somebody help them!",
	"Yikes, poor thing!",
	"I felt that from here!",
	"Oof! Right in the everything.",
	"Oh no, not again!",
	"Did you see that? Awful!",
	"Stay down, buddy! Help's coming!",
})

add("Witness", "Alarm", "😨", "Scared", false, {
	"No! Not them!",
	"They're not moving!",
	"Someone do something!",
	"Oh no. No no no no.",
	"I saw that! I saw everything!",
	"Call the medics!",
	"That could've been me!",
	"They were just standing there!",
	"I gotta sit down.",
	"Monster! You monster!",
	"Wake up! Please wake up!",
})

add("Fear", "Alarm", "😨", "Scared", false, {
	"Not going near that spot.",
	"That's where Dave went down.",
	"I'll take the long way round.",
	"Nope. Bad vibes over there.",
	"Stay away from that place.",
	"Something bad happens there. Always.",
	"Detour! Big detour!",
	"I've seen what's over there.",
	"Too dangerous. Way too dangerous.",
	"My legs refuse to go that way.",
})

add("Hide", "Alarm", "😨", "Scared", false, {
	"Shh! They'll find me!",
	"I'm a bush. I'm a bush.",
	"Nobody's here. Just a tree.",
	"Please don't look this way.",
	"Hiding. Very well. Hopefully.",
	"Is it gone? Is it gone?",
	"Quiet. Super quiet.",
	"I'll come out next week.",
	"Can't see me. I'm invisible.",
	"Stay still. Be the bench.",
})

add("Small", "Alarm", "😨", "Scared", false, {
	"You're huge! Don't step on me!",
	"Hey! Down here! Watch your feet!",
	"Everything's so big!",
	"Please don't squish me!",
	"I'm too tiny for this!",
	"Giant! Giant! Run!",
	"Your shoe is the size of my house!",
	"Don't sneeze! Please don't sneeze!",
	"I'm not a snack!",
	"Tiny dummy coming through! Help!",
})

add("Landing", "Party", "😮", "Surprise", false, {
	"Show-off.",
	"Nice landing! Ten out of ten!",
	"You cracked the pavement!",
	"Did you really need the hero pose?",
	"Whoa! Big entrance!",
	"Somebody's gotta fix that crater.",
	"Was the slow motion necessary?",
	"Okay, that was pretty cool.",
	"Ever heard of stairs?",
	"My coffee! It's everywhere!",
	"Ooh! Hero landing!",
	"That's one way to say hello.",
})

add("Wake", "Alarm", "😱", "Scared", false, {
	"My hat!",
	"Whoa! Slow down!",
	"Wind! So much wind!",
	"Hey! My hair! I had hair!",
	"Aaah! It's pulling me!",
	"Speed limit, please!",
	"There goes my newspaper!",
	"I'm being sucked along!",
	"Wheee! No! Not wheee!",
	"Ever heard of a turn signal?",
	"My scarf! Come back!",
})

add("Duck", "Alarm", "😨", "Scared", false, {
	"Duck!",
	"Whoa! Close one!",
	"Heads down!",
	"Missed me! Ha! Barely!",
	"Incoming!",
	"That nearly took my head off!",
	"Duck, everyone!",
	"Watch yourself!",
	"Whoosh! Nope!",
	"Not my face!",
})

add("Trip", "Alarm", "😨", "Surprise", false, {
	"Whoa! Sorry!",
	"Who left a dummy there?!",
	"Oops! Pardon me!",
	"Watch where you're lying!",
	"Ack! Tripped!",
	"Is that Gerald? Sorry, Gerald!",
	"Whoopsie!",
	"Somebody tidy up the dummies!",
	"That's a tripping hazard!",
	"Oof! Are you okay down there?",
})

add("Hurt", "Hurt", "😣", "Hurt", false, {
	"Ouch!",
	"Ow ow ow!",
	"That stings!",
	"Not my face!",
	"Oof!",
	"Argh!",
	"That stung!",
	"Ow! Why?!",
	"Hey! Ow!",
	"Ack!",
	"Owie!",
	"I felt that!",
	"Yeowch!",
	"Right in the seams!",
	"My poor vinyl!",
	"Gah! Rude!",
	"Uff!",
	"That'll dent!",
	"Ugh, that's gonna bruise.",
	"Ow! My everything!",
	"Hnngh!",
	"Agh! Okay! I get it!",
	"Oww, my warranty!",
	"Ow! Not cool!",
	"That one went deep. Emotionally.",
})

add("HurtHead", "Hurt", "😣", "Hurt", false, {
	"Ow, my head!",
	"Ow, my noggin!",
	"I see stars!",
	"Right on the skull!",
	"That rattled my brain. If I have one.",
	"Ow! Instant headache!",
	"My head's ringing!",
	"Not the head! I use that!",
	"Ow, my thinking part!",
	"Who turned on the birds?",
	"Dented. My head is dented.",
	"Ugh, that knocked my thoughts loose.",
})

add("HurtChest", "Hurt", "😣", "Cough", false, {
	"Oof! My chest!",
	"Hkk! Can't breathe!",
	"Right in the ribs!",
	"Ugh! Knocked the wind out!",
	"Cough! Cough! Ow!",
	"My chest plate!",
	"That rattled everything inside.",
	"Huff... huff... ow.",
	"Ribs! My ribs!",
	"Ack! Like a truck!",
})

add("HurtGut", "Hurt", "😣", "Groan", false, {
	"Oof! My stomach!",
	"Ugh, right in the gut.",
	"Hrrk! My belly!",
	"I think I'm gonna be sick.",
	"My lunch! Not my lunch!",
	"Oooh. That's deep.",
	"Doubled over. Literally.",
	"Ugh. Tummy says no.",
	"Gut punch. Classic. Ow.",
	"Hnnngh. Need to sit.",
})

add("HurtArm", "Hurt", "😬", "Hurt", false, {
	"Ow, my arm!",
	"Ow! Not the arm!",
	"Can't lift it!",
	"Arm's gone numb!",
	"Ow, my waving arm!",
	"That's my good arm!",
	"Elbow! Ow, elbow!",
	"Shoulder! My shoulder!",
	"Ow, I need that for hugs!",
	"Arm feels like spaghetti.",
})

add("HurtHand", "Hurt", "😬", "Hurt", false, {
	"Ow, my hand!",
	"Ow! My fingers!",
	"Can't make a fist!",
	"Ow, I need that for waving!",
	"My knuckles!",
	"Fingers! Count them! Ow!",
	"Hand's all tingly!",
	"Ow! That's my writing hand!",
	"Thumb! My thumb!",
	"Ouch, right on the palm!",
})

add("HurtLeg", "Hurt", "😬", "Hurt", false, {
	"Ow, my leg!",
	"Ow! My knee!",
	"Can't walk right!",
	"My leg won't listen!",
	"Ow, my running leg!",
	"Knee! Knee! Knee!",
	"That's gonna be a limp.",
	"Shin! Why the shin?!",
	"Ow, my thigh!",
	"Leg feels like jelly.",
})

add("HurtFoot", "Hurt", "😬", "Hurt", false, {
	"Ow, my foot!",
	"Ow! My toes!",
	"Hopping! Hopping!",
	"Right on the pinky toe!",
	"Ow ow ow, my ankle!",
	"Can't put weight on it!",
	"My best foot! Ruined!",
	"Toes! All of them!",
	"Ow! New shoes too!",
	"Ankle went sideways!",
})

add("Broken", "Hurt", "😣", "Hurt", false, {
	"I heard a crack!",
	"That's broken! Definitely broken!",
	"It bends the wrong way!",
	"Snapped! Something snapped!",
	"Bones aren't supposed to do that!",
	"Ow! It's broken! It's broken!",
	"Do dummies have bones? Ow, apparently!",
	"That's not a joint! Why does it bend?",
	"I need a splint! Now!",
	"Don't touch it! Don't touch it!",
	"Crunch. Never a good sound.",
	"It's fine. It just points the wrong way.",
})

add("LimbLost", "Hurt", "😱", "Hurt", false, {
	"My arm came off!",
	"Where's my leg?!",
	"That was attached!",
	"Hey! Give that back!",
	"I had two of those!",
	"Somebody grab my arm!",
	"It popped right off!",
	"Not detachable! Not detachable!",
	"That's my favorite limb!",
	"Pieces! I'm in pieces!",
	"Is that mine? That's mine!",
	"Warranty! Is this covered?!",
})

add("Stump", "Hurt", "😣", "Groan", false, {
	"This is gonna take getting used to.",
	"I keep reaching with the missing one.",
	"Lighter, at least.",
	"Anyone seen my other half?",
	"One-armed hugs only now.",
	"Ugh. Balance is all off.",
	"Still got the important bits.",
	"I'll get a new one. Someday.",
	"Hopping is my life now.",
	"Lost a limb, kept my dignity. Mostly.",
})

add("Bleeding", "Hurt", "😣", "Groan", false, {
	"I'm leaking goo...",
	"Purple everywhere. Not great.",
	"Feeling... a bit drained.",
	"Somebody plug me up.",
	"That's a lot of goo.",
	"Getting woozy...",
	"My goo should be on the inside.",
	"Need a patch. Quick.",
	"Leaking. Definitely leaking.",
	"Hmm. Running low on goo.",
})

add("Agony", "Hurt", "😣", "Hurt", false, {
	"AAARGH!",
	"Make it stop!",
	"It hurts so much!",
	"Everything hurts!",
	"Aaah! Aaah! Aaah!",
	"Worst! Day! Ever!",
	"I can't take it!",
	"Somebody help! It hurts!",
	"Ow! Ow! OW!",
	"Pain! Just pain!",
})

add("Dizzy", "Hurt", "😵", "Groan", false, {
	"Steady...",
	"I'm fine. I'm fine.",
	"Where am I now?",
	"Room's spinning.",
	"Which way's up?",
	"Three of you. Too many of you.",
	"Whoa... wobbly...",
	"Tweet tweet. Birdies.",
	"Ground, stop moving.",
	"Did someone flip the world?",
	"Hold on. Gotta find my feet.",
	"Everything's swimming.",
})

add("Ears", "Hurt", "😵", "Groan", false, {
	"WHAT?",
	"My ears are ringing!",
	"Eeeeeeee...",
	"Can't hear a thing!",
	"Say again? LOUDER!",
	"Pardon? PARDON?",
	"Is there a bell in here?",
	"Everything sounds like soup.",
	"SPEAK UP!",
	"Huh? Ringing. All ringing.",
})

add("Winded", "Hurt", "😮‍💨", "Cough", false, {
	"Huff... huff...",
	"Can't... catch... breath.",
	"Give me... a second.",
	"Wheeze...",
	"Out of... air...",
	"Hoo... that knocked it out of me.",
	"Gasp. Gasp. Okay.",
	"Need... a minute.",
	"Lungs... where are you...",
	"Hah... hah... I'm okay.",
})

add("Sick", "Hurt", "🤢", "Gag", false, {
	"Urp...",
	"I'm gonna be sick.",
	"Hurk!",
	"Ugh, my stomach.",
	"Don't look at me.",
	"Bleh...",
	"Everything's churning.",
	"Need a bucket. Quick.",
	"Hoo, motion sickness.",
	"Nope. Nope. Bleaugh.",
})

add("Choke", "Hurt", "🤢", "Gag", false, {
	"Cough! Can't breathe!",
	"Gas! Gas!",
	"Hkk! Air!",
	"What is that smell?!",
	"Choking! Help!",
	"Cough! Cough! Hack!",
	"My eyes are watering!",
	"Fresh air! Need fresh air!",
	"Ugh, I can taste it!",
	"Get me out of this cloud!",
})

add("Poisoned", "Hurt", "🤢", "Gag", false, {
	"I don't feel so good...",
	"Something's wrong. Very wrong.",
	"Did I eat something bad?",
	"My insides are fizzing.",
	"Everything's turning green.",
	"Ugh. Need an antidote.",
	"My tongue feels fuzzy.",
	"That wasn't lemonade, was it?",
	"Hurk. Bad. So bad.",
	"Toxic. I feel toxic.",
})

add("Crawl", "Hurt", "😤", "Effort", false, {
	"Crawling... still crawling...",
	"Inch by inch...",
	"Can't stop now.",
	"Who needs legs anyway?",
	"Almost there. Not really.",
	"Hnngh. Pull. Pull.",
	"This is my life now.",
	"Elbows, don't quit on me.",
	"Somebody give me a lift?",
	"Slow and steady. Very slow.",
})

add("Help", "Sad", "😢", "Groan", false, {
	"Help...",
	"Somebody help me...",
	"Medic! Anyone?",
	"Hello? Help, please...",
	"Is anyone out there?",
	"I'm down here...",
	"A little help? Please?",
	"I can't get up...",
	"Don't leave me here...",
	"Need a doctor...",
	"Is anyone there?",
	"Help me... I'm hurt...",
	"Over here... please...",
	"Anybody... help...",
	"Please... I need a hand.",
	"Call someone... anyone...",
	"Ugh... somebody...",
	"I'm not okay...",
	"Hello? Hero? Little help?",
	"Down here! Please!",
	"Can't... move...",
	"Send help. And snacks.",
	"Is this how it ends? Help...",
})

add("Dying", "Sad", "😢", "Groan", false, {
	"I see... a light...",
	"Tell my fern... I loved it...",
	"Getting... so cold...",
	"Is this... the end?",
	"So... drowsy...",
	"Mom... is that you?",
	"Don't... forget me...",
	"Everything's... going dark...",
	"I had a good run...",
	"Recycle me... nicely...",
	"Tell them... I was brave...",
	"Goodbye... cruel park...",
})

add("Fire", "Alarm", "🔥", "Panic", false, {
	"Hot hot hot!",
	"Fire! FIRE!",
	"Water! Anyone?",
	"I'm on fire!",
	"Somebody put me out!",
	"Aaah! It burns!",
	"Stop, drop and... what was it?!",
	"Not flame retardant! Not flame retardant!",
	"Somebody get a bucket!",
	"Why am I on fire?!",
	"Too hot! Way too hot!",
	"My vinyl's melting!",
	"Pond! Where's the pond?!",
	"Extinguisher! Now!",
	"Hoo hoo hah! Hot!",
	"I smell toast! It's me!",
	"Help! I'm crispy!",
	"Roll! I'm rolling!",
	"Aaaah! Flaming dummy!",
	"Spicy! Spicy! Spicy!",
	"Not my good shirt!",
	"Water! Water! Water!",
})

add("Burned", "Hurt", "😣", "Hurt", false, {
	"Ow... still smoking.",
	"I'm toasted.",
	"Crispy around the edges.",
	"Smells like burnt plastic. That's me.",
	"Ouch. Everything's tender.",
	"Need some burn cream.",
	"My eyebrows! Gone!",
	"Well done. Not a compliment.",
	"Ow, it still stings.",
	"Hiss... ow... hiss.",
})

add("Cold", "Cold", "🥶", "Cough", false, {
	"S-s-so cold...",
	"Brrr!",
	"C-can't feel my toes.",
	"Who turned off the sun?",
	"Teeth chattering. Loudly.",
	"Need a blanket. Or ten.",
	"I'm a popsicle.",
	"F-f-freezing!",
	"My goo is turning to slush.",
	"Hot cocoa. Please. Anyone.",
})

add("Frozen", "Cold", "🥶", "None", false, {
	"Th-th-thawing...",
	"Can... move... a little.",
	"Ice. So much ice.",
	"Did I miss winter?",
	"Drip... drip...",
	"Unfreezing. Slowly.",
	"My face is stuck like this.",
	"Brr... b-better now.",
})

add("Shock", "Alarm", "😱", "Hurt", false, {
	"Bzzzt!",
	"Zap! Ow!",
	"Electric! Electric!",
	"My hair's standing up!",
	"Bzzt! Hngh! Bzzt!",
	"So many volts!",
	"I can taste colors!",
	"Ow! Tingly! Ow!",
	"Who plugged me in?!",
	"Shocking! Literally!",
})

add("Drown", "Alarm", "😰", "Gag", false, {
	"Blub! Help!",
	"Can't swim! Can't swim!",
	"Glub glub!",
	"Water! Too much water!",
	"Help! I'm sinking!",
	"Gurgle! Somebody!",
	"Dummies don't float!",
	"Toss me something!",
	"Blub! Hrk! Blub!",
	"Lifeguard! Anyone!",
})

add("Swim", "Alarm", "😰", "Effort", false, {
	"Paddle! Paddle!",
	"Keep kicking...",
	"Which way is shore?",
	"Doggy paddle! Doggy paddle!",
	"Pfft! Water up my nose!",
	"Almost... there...",
	"I hate water!",
	"Stay afloat, stay afloat.",
	"Why is it so deep?!",
	"Never swimming again.",
})

add("Infected", "Zombie", "🤒", "Cough", false, {
	"I don't feel right...",
	"Why am I craving brains?",
	"Cough! I'm fine. I'm fine.",
	"Skin's going green...",
	"Mmm... brai- I mean, hi.",
	"Fever. Big fever.",
	"Somebody find a cure. Fast.",
	"Hungry... weird hungry...",
	"Tell everyone to stay back.",
	"Is groaning contagious? Hrrgh.",
})

add("Bitten", "Alarm", "😱", "Hurt", false, {
	"It bit me!",
	"Ow! Teeth! Teeth!",
	"Get this off me!",
	"I've been bitten!",
	"Oh no. No no no no.",
	"Not good! Not good!",
	"Bad zombie! Bad!",
	"Does this mean what I think?",
	"Somebody find a cure!",
	"Ow! Rude! And gross!",
})

add("Flying", "Alarm", "😨", "Scared", false, {
	"Aaaaah!",
	"Wheee!",
	"Set me down!",
	"Too high!",
	"I'm flyiiiing!",
	"This is not normal!",
	"Gravity! Help!",
	"Not this again!",
	"Mommyyyy!",
	"Brace for impact!",
	"Whoaaaa!",
	"I think I can fly! I can't!",
	"Incoming dummy!",
	"Look out below!",
	"Wheeeeeee! No! Not wheee!",
	"I'm a bird! A scared bird!",
	"Air miles! So many!",
	"Where am I gonna land?!",
	"Clouds! Hello, clouds!",
	"Someone catch me!",
	"Not the pond! Not the pond!",
	"Aaah! Make it stop!",
	"Wings! Need wings!",
})

add("Thrown", "Angry", "😠", "Effort", false, {
	"Who threw me?!",
	"Not cool! Not cool at all!",
	"Do I look like a frisbee?!",
	"I'm not a ball!",
	"Hey! I had plans today!",
	"Is this how you treat a citizen?!",
	"Watch it, butterfingers!",
	"Rude! So rude!",
	"I'm filing a complaint!",
	"Again?! Seriously?!",
	"My hat! Where's my hat?!",
	"Next time, ask first!",
})

add("Held", "Alarm", "😨", "Scared", false, {
	"Set me down!",
	"Let go of me!",
	"Hey! Hands off me!",
	"Where are we going?!",
	"I'm not a doll!",
	"This is not a ride!",
	"Unhand me!",
	"Please don't throw me!",
	"I can walk, you know!",
	"Easy! Easy! I'm delicate!",
	"Too tight! Too tight!",
	"What are you gonna do with me?",
	"I didn't agree to this!",
	"Help! I've been grabbed!",
	"Gentle! I'm vinyl!",
	"My feet aren't touching the ground!",
	"Okay, nice grip. Now let go.",
	"Not the pond! Promise me not the pond!",
	"Hey! Personal space!",
	"Somebody call security!",
	"I'm just going to dangle here, then.",
})

add("Carried", "Alarm", "😨", "Scared", false, {
	"Too high! Way too high!",
	"Don't drop me! Don't drop me!",
	"I can see my house!",
	"Is this the scenic route?",
	"Hold on tight! Please!",
	"Clouds! We're in the clouds!",
	"My stomach is still down there!",
	"Lower! Lower!",
	"Whatever you do, don't let go!",
	"Okay, this view is pretty nice.",
	"Are we there yet?!",
	"I'm afraid of heights! And you!",
})

add("Effort", "Hurt", "😤", "Effort", false, {
	"Hnngh! Stuck!",
	"Let... me... go!",
	"Pull! Pull!",
	"Come on... come on!",
	"Grr! Almost!",
	"Can't... move...",
	"Get off of me!",
	"Hnnnngh!",
	"One more push!",
	"Why won't it budge?!",
})

add("PullOut", "Hurt", "😤", "Effort", false, {
	"Okay. On three. Three!",
	"Hnngh! Out you come!",
	"Yank! Ow! Yank!",
	"Gotta get this thing out.",
	"Pull it out. Pull it out.",
	"Ow ow ow, almost!",
	"Who shoots at people?",
	"Out! Ha! Got it!",
	"That's not supposed to be in there.",
	"Ugh. Squelch. Gross.",
})

add("Stuck", "Alarm", "😰", "Panic", false, {
	"Help! I'm stuck!",
	"I'm sinking! Get me out!",
	"Can't move my legs!",
	"Somebody pull me out!",
	"It's hot! It's so hot!",
	"Grab my hand! Quick!",
	"Quicksand! It's real!",
	"Get me outta here!",
	"Rope! Anyone got a rope?",
	"I'm going under!",
	"Don't just watch! Help!",
	"This is the worst spa ever!",
})

add("Crash", "Hurt", "😣", "Hurt", false, {
	"Oof!",
	"Ow! Hard landing!",
	"Ground! Hello! Ow!",
	"I landed on my everything.",
	"Splat.",
	"That's a ten on the impact scale.",
	"Crash test complete. Results: ow.",
	"Who put the ground there?",
	"Bounced! Ow! Twice!",
	"Face first. Classic.",
	"Ouch. Gravity always wins.",
	"Landing: failed. Dummy: alive.",
})

add("PlayDead", "Sad", "😶", "None", false, {
	"Shh... I'm dead...",
	"Not moving. Not moving.",
	"Don't breathe... don't breathe...",
	"I'm a log. A very still log.",
	"Psst. Are they gone?",
	"Play dead. Play dead.",
	"Totally dead. Ignore me.",
	"Nothing to see. Just a lump.",
	"My nose itches. Don't scratch.",
	"Is it safe to get up yet?",
})

add("Shrunk", "Alarm", "😨", "Surprise", false, {
	"Why is everything so big?!",
	"I'm tiny! I'm tiny!",
	"My voice is so squeaky!",
	"That ant is huge!",
	"Hey! Who shrunk me?!",
	"I'm the size of a mouse!",
	"Watch your feet! Down here!",
	"This is not my size!",
	"Fun size! I'm fun size!",
	"Grass is a jungle now!",
})

add("Grown", "Party", "😳", "Surprise", false, {
	"Whoa! I'm huge!",
	"Look at me! I'm a giant!",
	"Everything's so small!",
	"I can see over the trees!",
	"Mind the birds! Ha!",
	"Big dummy energy!",
	"My head's in the clouds!",
	"I need bigger pants.",
	"Tiny city! Ha ha!",
	"Who's tall now? Me!",
})

add("Angry", "Angry", "😠", "Effort", false, {
	"Hey! Rude!",
	"Cut it out!",
	"I'm telling!",
	"Watch yourself!",
	"Do you mind?!",
	"Knock it off!",
	"Seriously?!",
	"That's it! I've had it!",
	"Hey! I was standing here!",
	"You wanna go?!",
	"Unbelievable!",
	"Ugh! Not cool!",
	"Who raised you?!",
	"Back off!",
	"One more time and I swear!",
	"Hands to yourself!",
	"I'm calling a hero! A nicer one!",
	"Hmph! Rude!",
	"That's my personal space!",
	"Stop it! Right now!",
	"Excuse you!",
	"Grr! Some manners, please!",
	"You bumped me. On purpose.",
})

add("Fight", "Angry", "😠", "Effort", false, {
	"Put 'em up!",
	"Come on! Hit me! No, wait.",
	"I've been training for this! On a dummy!",
	"Is that all you got?",
	"Fists of vinyl! Hyah!",
	"Wrong dummy, pal!",
	"I know karate! Sort of!",
	"Dodge! Weave! Wobble!",
	"Hyah! Hah! Huh!",
	"My grandma hits harder!",
	"Bring it, hotshot!",
	"Hold still so I can punch you!",
	"I'm a lean, mean, crash-test machine!",
})

add("Brawl", "Angry", "😠", "Effort", false, {
	"That's for cutting the line!",
	"Take that, Gerald!",
	"You started all this!",
	"No, you started it!",
	"Get off my bench!",
	"Hyah! Dummy fight!",
	"You owe me five bucks!",
	"Hold my hat!",
	"Take it back!",
	"Grr! Take this!",
	"This is for my fern!",
})

add("Grudge", "Angry", "😠", "Chatter", false, {
	"I haven't forgotten.",
	"I'm keeping a list. You're on it.",
	"Remember the pond? I do.",
	"Still mad. Very mad.",
	"Hmph. I don't talk to you.",
	"You know what you did.",
	"Not forgiven. Not even close.",
	"I'll get you back. Someday.",
	"My lawyer will hear about this.",
	"I'm watching you. Always.",
})

add("Victory", "Party", "😁", "Laugh", false, {
	"Ha! I won!",
	"Who's the dummy now?",
	"Undefeated! Today!",
	"Yes! Champion!",
	"Ha ha! Did you see that?!",
	"Victory dance! Woo!",
	"That's what I'm talking about!",
	"Easy. Too easy.",
	"Bow before the bench champ!",
	"I'd like to thank my legs.",
})

add("Defeat", "Sad", "😢", "Groan", false, {
	"I lost...",
	"Ugh. Not my day.",
	"You win. This time.",
	"I need a rematch. After a nap.",
	"Defeated. Deflated.",
	"Ow. My pride.",
	"I let my fern down.",
	"Okay, okay, you're stronger.",
	"Oof. Humbling.",
	"I'll train harder. Tomorrow.",
})

add("Cheer", "Party", "😁", "Laugh", false, {
	"Woo-hoo!",
	"Yeah! Go go go!",
	"Hooray!",
	"That's the spirit!",
	"Yay! Best day ever!",
	"Whoo! Let's go!",
	"Bravo! Bravo!",
	"Hip hip hooray!",
	"Ha ha! Yes!",
	"Again! Again!",
	"You did it!",
	"Party in the park!",
})

add("Dance", "Party", "😁", "Laugh", false, {
	"Feel the rhythm!",
	"Busting moves!",
	"Left, right, wiggle!",
	"Can't stop, won't stop!",
	"Check out my moves!",
	"Robot dance! I'm a natural.",
	"Boogie time!",
	"Shake those seams!",
	"Spin! Spin! Whoa, dizzy.",
	"Dance like nobody's throwing you!",
	"Groovy!",
	"My joints weren't built for this!",
})

add("Giant", "Angry", "😤", "Effort", false, {
	"SMASH!",
	"Who's laughing now?!",
	"Tiny city! Tiny problems!",
	"Stomp! Stomp!",
	"Out of my way, small fry!",
	"Ha! Everything's so breakable!",
	"Feel the thunder!",
	"Big dummy coming through!",
	"No more getting thrown! I throw now!",
	"Rawr! Revenge!",
	"Bow to the big one!",
})

add("Comfort", "Calm", "🙂", "Chatter", false, {
	"You'll be okay.",
	"Hang in there.",
	"Help is here. Relax.",
	"Deep breaths. I've got you.",
	"Don't look at it. Look at me.",
	"You're doing great.",
	"Almost done, I promise.",
	"Stay with me, okay?",
	"Squeeze my hand.",
	"It looks worse than it is.",
	"I've seen dummies bounce back from worse.",
	"Shh. Easy now.",
})

add("Medic", "Alarm", "❗", "Scared", false, {
	"Medic! We need a medic!",
	"Somebody help! They're hurt!",
	"Dummy down! Dummy down!",
	"Is there a doctor in the park?",
	"Over here! Quick!",
	"Call an ambulance!",
	"Help! They're not moving!",
	"Hero! We need you!",
	"Somebody bring bandages!",
	"Hurry! Hurry!",
})

add("Rescue", "Alarm", "😤", "Effort", false, {
	"I've got you! Hold on!",
	"Come on, let's move!",
	"Hnngh! You're heavy!",
	"Almost to safety!",
	"Nobody gets left behind!",
	"Stay with me!",
	"Out of the way! Coming through!",
	"Grab my arm!",
	"Let's get you out of here!",
	"Don't worry, I've got you!",
})

add("Treat", "Calm", "🙂", "Chatter", false, {
	"Hold still, this might sting.",
	"Bandage going on. Nice and snug.",
	"There we go. Good as new. Ish.",
	"Let me take a look.",
	"Just a little wrap here.",
	"You're being very brave.",
	"Nothing a bit of tape can't fix.",
	"Okay, don't wiggle.",
	"First aid course paying off!",
	"Almost done. Almost.",
})

add("Cpr", "Alarm", "😤", "Effort", false, {
	"Breathe, come on!",
	"Press, two, three, four...",
	"Don't you quit on me!",
	"Stay with me, buddy!",
	"Come back! Come back!",
	"Push, push, push...",
	"You're not going anywhere!",
	"Wake up! Wake up!",
	"Five, six, seven, eight...",
	"Breathe! Please breathe!",
})

add("CprFailed", "Sad", "😢", "Cry", false, {
	"No... no...",
	"I tried. I tried so hard.",
	"Come back... please...",
	"I'm so sorry.",
	"Why won't you wake up?",
	"Too late. I was too late.",
	"Rest now, friend.",
	"Not fair. Not fair at all.",
})

add("Defib", "Alarm", "⚡", "Effort", false, {
	"Clear!",
	"Charging! Stand back!",
	"Everybody clear!",
	"Again! Clear!",
	"Come on! Clear!",
	"Paddles ready! Clear!",
	"Hands off! Shocking!",
	"One more! Clear!",
})

add("Saved", "Party", "😁", "Laugh", false, {
	"They're back! Yes!",
	"We did it!",
	"Welcome back, buddy!",
	"Ha! Still got it!",
	"Alive! Alive!",
	"Best medic in the park!",
	"Don't scare me like that!",
	"Woo! Saved one!",
	"High five! Gently!",
	"Another dummy rescued!",
})

add("Mourn", "Sad", "😔", "Cry", false, {
	"Gone too soon...",
	"They were a good dummy.",
	"I can't believe it.",
	"Why them?",
	"We'll miss you, buddy.",
	"Rest in pieces. Peace! I meant peace.",
	"Sniff... sniff...",
	"They still owed me five bucks...",
	"The park won't be the same.",
	"Farewell, old friend.",
})

add("Bury", "Sad", "😔", "Groan", false, {
	"Dig, dig...",
	"This one's for you, pal.",
	"Heavy work. Heavy heart.",
	"Rest easy down there.",
	"Hnngh. Almost deep enough.",
	"Someone fetch a nicer stone.",
	"Sleep tight, friend.",
	"Another one for the graveyard.",
})

add("GaveUp", "Sad", "😔", "Cry", false, {
	"I can't save them.",
	"It's no use...",
	"I'm sorry. I did everything.",
	"Nothing more I can do.",
	"We lost them.",
	"I need a minute.",
	"It's over. Let them rest.",
	"I failed them.",
})

add("SeekMedic", "Hurt", "😣", "Groan", false, {
	"Excuse me, are you a medic?",
	"Doc! Please! Help me!",
	"Got any bandages?",
	"I need patching up.",
	"Could you take a look at this?",
	"It hurts here. And here.",
	"You look like you know first aid.",
	"Please fix me. I'll pay in compliments.",
	"Medic? Over here! Me!",
	"I think something's broken.",
})

add("Treated", "Calm", "😌", "Chatter", false, {
	"Much better, thank you.",
	"Ahh, that's the stuff.",
	"I feel like a new dummy.",
	"You've got gentle hands.",
	"Good as new! Almost!",
	"Thanks, doc!",
	"Pain's going away.",
	"I'll recommend you to my friends.",
	"Wow, that actually worked.",
	"Patched and ready!",
})

add("Misuse", "Alarm", "😨", "Surprise", false, {
	"That's not where that goes!",
	"Are you even a doctor?",
	"Wrong thing! Wrong thing!",
	"Why are you bandaging my hat?",
	"I don't think that's how it works!",
	"Did you read the instructions?",
	"Hey! That's for something else!",
	"Uh, I needed the other one.",
	"Is this a prank? It feels like a prank.",
	"Please stop helping!",
})

add("Needle", "Hurt", "😬", "Hurt", false, {
	"Ow! Needle!",
	"Pinch! Ouch!",
	"I hate needles!",
	"Little warning next time?",
	"Eek! Sharp!",
	"Didn't even feel it. Ow. I felt it.",
	"Do I get a sticker?",
	"Ouchie!",
})

add("Bandaged", "Calm", "😌", "Chatter", false, {
	"Snug as a bug.",
	"Look at me, all wrapped up.",
	"Bandages! Fashion statement!",
	"Feels much better.",
	"I'm a mummy now.",
	"Nice wrapping job!",
	"All fixed up.",
	"Holding together. Nicely, even.",
})

add("Splinted", "Hurt", "😬", "Effort", false, {
	"Stiff, but straight.",
	"Ow. Okay. Better.",
	"Can't bend it. Good.",
	"I'll walk funny for a bit.",
	"Is that a stick? Fine.",
	"Straight as a ruler now.",
	"Hngh. Holding steady.",
	"At least it points the right way.",
})

add("Stitched", "Hurt", "😬", "Hurt", false, {
	"Ow! Ow! Needle!",
	"Sew me up, doc.",
	"Neat stitches! Ow.",
	"I'm a quilt now.",
	"Ow. Is that thread?",
	"Stitched and sealed.",
	"My seams! New seams!",
	"Ouch. But a tidy ouch.",
})

add("Prosthetic", "Party", "🤩", "Laugh", false, {
	"Whoa! I'm a robot now!",
	"Look at this shiny new limb!",
	"Beep boop! Ha ha!",
	"Better than the old one!",
	"Does it come with lasers?",
	"Upgrade complete!",
	"I'm part machine! Cool!",
	"Watch this! Whirr!",
	"Waterproof? Please be waterproof.",
	"Fancy! It even clicks!",
})

add("Defibbed", "Alarm", "😱", "Surprise", false, {
	"GAH! I'm awake!",
	"Whoa! What hit me?!",
	"Zap! I'm back! Ow!",
	"Did someone plug me in?",
	"My hair! It's all frizzy!",
	"Alive! Very alive! Ow!",
	"That woke me right up!",
	"Electric! I feel electric!",
})

add("Adrenaline", "Party", "😳", "Surprise", false, {
	"WHOA! I feel AMAZING!",
	"I can see sounds!",
	"Let's go! Let's go! Let's go!",
	"I could run a marathon!",
	"Heart's going so fast!",
	"Is it hot or is it me?!",
	"I'm unstoppable!",
	"Energy! So much energy!",
})

add("Overdose", "Hurt", "😵", "Groan", false, {
	"Too... much...",
	"Everything's wobbly...",
	"Ugh... my heart's racing...",
	"I feel weird. Very weird.",
	"Room... spinning...",
	"Too much medicine. Way too much.",
	"Hoo... need to lie down.",
	"Not... good...",
})

add("HelpPlayer", "Calm", "🙂", "Chatter", false, {
	"Hey, you alright down there?",
	"Even heroes need a hand.",
	"Up you get, champ.",
	"Don't worry, I've got you.",
	"Our turn to save you!",
	"Rough landing, huh?",
	"Let's get you on your feet.",
	"Hang on, hero!",
	"Who saves the heroes? We do!",
	"Easy now. Take your time.",
})

add("HandUp", "Calm", "🙂", "Effort", false, {
	"Here, grab my hand.",
	"Up we go!",
	"Hup! There you go.",
	"Need a hand?",
	"On three. One, two, three!",
	"Hngh! Got you!",
	"Up on your feet.",
	"Nice and easy.",
})

add("Zombie", "Zombie", "🧟", "Groan", false, {
	"Grrraaah...",
	"Hnnngh...",
	"Mmmrrgh!",
	"Uuurrrgh...",
	"Braaaains...",
	"Hrrrrr...",
	"Gaaaah...",
	"Mrrrrh... park...",
	"Uhhhhh...",
	"Grrrr... hungry...",
	"Aaaargh...",
	"Hnnngh... hello...",
	"Rrrraaah!",
	"Mmmmh... hat...",
	"Blaaargh...",
	"Urrgh... insurance...",
	"Grrrr... snack...",
	"Hrrrnngh...",
	"Uuuuhh... Monday...",
	"Mrrrrgh... warranty...",
	"Gnnnaaah...",
})

add("Rise", "Zombie", "🧟", "Groan", false, {
	"Rrrrise...",
	"Hnngh... I'm up...",
	"Uuuurgh... hungry...",
	"Grrr... back...",
	"Brrrains... I mean, morning...",
	"Mrrrgh... where... snacks...",
	"Aaaargh... alive-ish...",
	"Hrrr... new me...",
})

add("ZombieSpot", "Alarm", "😱", "Scared", false, {
	"Zombie! Zombie!",
	"It's one of them!",
	"Run! It's coming!",
	"Don't let it bite you!",
	"That's Gerald! But wrong!",
	"Undead! In the park!",
	"Aim for... wait, I have nothing!",
	"Ew, it's shambling!",
	"Everyone stay away from it!",
	"Is it friendly? It's not friendly!",
})

add("Obey", "Calm", "👍", "Chatter", true, {
	"Okay!",
	"Sure thing!",
	"You got it.",
	"On it!",
	"Right away.",
	"If you say so.",
	"Fine, fine.",
	"As you wish.",
	"Aye aye!",
	"Doing it now.",
	"Whatever you say, boss.",
	"Sure. Why not.",
	"Okay, okay, I'm going.",
	"Yes, hero!",
	"Consider it done.",
	"Ugh. Fine.",
	"Happy to help!",
	"Hm. Alright.",
	"Okay, but only because you asked nicely.",
	"Okey dokey!",
	"I-I guess so. Okay.",
	"Roger that.",
	"Easy. I'll do it.",
})

add("Refuse", "Angry", "🙄", "Chatter", true, {
	"Nope.",
	"Not a chance.",
	"No chance.",
	"Do it yourself.",
	"Hard pass.",
	"I'd rather not.",
	"Absolutely not.",
	"Ha! No.",
	"In your dreams.",
	"Nope. Not today.",
	"Who do you think you are?",
	"Make me. Actually, don't.",
	"I'm on my break.",
	"Ask someone else.",
	"Nah.",
	"That's above my pay grade. I'm unpaid.",
	"Not in a million years.",
	"I don't take orders from capes.",
	"Sorry, I'm busy doing nothing.",
	"Hmm... no.",
	"My answer is no. My final answer.",
	"Nope. Not happening. Never.",
	"I'll pass, thanks.",
})

add("RefuseScared", "Alarm", "😨", "Scared", true, {
	"N-no! I'm scared!",
	"I can't! It's too dangerous!",
	"Please don't make me!",
	"No way! Last time I got thrown!",
	"I-I'd rather not, sorry!",
	"Too scary! Nope!",
	"My legs won't let me!",
	"Not over there! Never!",
	"You go first. Then I'll still say no.",
	"I'm shaking just thinking about it!",
})

add("Busy", "Alarm", "😤", "Effort", true, {
	"Kind of busy right now!",
	"Not now! I'm on fire!",
	"Can it wait?! I'm drowning!",
	"Little busy being grabbed here!",
	"Ask me later! Much later!",
	"Bit occupied! Help first!",
	"Not a great time!",
	"Can't talk! Emergency!",
	"Busy! Very busy! Help!",
	"Does this look like a good time?!",
})

add("Cant", "Sad", "😕", "Chatter", true, {
	"I can't do that.",
	"What legs?",
	"I'd love to, but I'm missing parts.",
	"Not physically possible. Sorry.",
	"I'm not built for that.",
	"Sorry, that's beyond me.",
	"Can't. Arms are on back order.",
	"I wish I could.",
	"That's not something I can do.",
	"No can do. Literally.",
})

add("Confused", "Calm", "🤔", "Chatter", true, {
	"Huh?",
	"What?",
	"Come again?",
	"I don't follow.",
	"Sorry, what was that?",
	"Was that a word?",
	"Uh... sure? What?",
	"I'm lost.",
	"Could you say that slower?",
	"Is that a hero thing?",
	"My head is hollow. Try again.",
	"Pardon?",
	"Beg your pardon?",
	"That went right over my head.",
	"Hmm? Didn't catch that.",
	"Words. Many words. No idea.",
	"Is this a riddle?",
	"Huh? Me?",
	"Speak dummy, please.",
	"I nodded, but I didn't understand.",
	"Run that by me again?",
	"Hold on, what?",
})

add("Yes", "Calm", "👍", "Chatter", true, {
	"Yes!",
	"Yep.",
	"Absolutely.",
	"Sure.",
	"Of course!",
	"Uh-huh.",
	"Yeah, why not.",
	"Definitely.",
	"Mm-hm.",
	"You bet!",
	"Y-yes, I think so.",
	"Obviously.",
	"Yes. Duh.",
})

add("No", "Calm", "🙂", "Chatter", true, {
	"No.",
	"Nope.",
	"Nah.",
	"Not exactly.",
	"I don't think so.",
	"Negative.",
	"Hmm, no.",
	"Definitely not.",
	"Nuh-uh.",
	"N-no. Sorry.",
	"Not at all.",
	"No, but thanks for asking.",
})

add("Name", "Calm", "🙂", "Chatter", true, {
	"I'm {name}.",
	"Name's {name}. Nice to meet you.",
	"{name}. Like the famous {name}.",
	"They call me {name}.",
	"{name}. Just {name}.",
	"It's {name}! You?",
	"{name}, at your service.",
	"I-I'm {name}. Hi.",
	"{name}. Don't wear it out.",
	"It says {name} on my tag.",
	"{name}. Model number classified.",
	"Call me {name}. Everyone does.",
})

add("Feeling", "Calm", "🙂", "Chatter", true, {
	"Great, thanks!",
	"Not bad. Still in one piece.",
	"Can't complain.",
	"Pretty good! You?",
	"All limbs attached. So, good!",
	"Fine. Fine. Totally fine.",
	"Better than yesterday.",
	"Fantastic, actually!",
	"Okay, I guess.",
	"Same as always.",
	"Peachy!",
	"Good, until someone throws me.",
})

add("FeelingBad", "Sad", "😣", "Groan", true, {
	"Not great, honestly.",
	"I've been better.",
	"Everything aches.",
	"Do I look okay? Because I'm not.",
	"Terrible. Thanks for asking.",
	"Pretty rough.",
	"In pieces. Literally.",
	"Ugh. Don't ask.",
	"Bad. Really bad.",
	"Could use a medic.",
	"Hanging in there. Barely.",
	"Worse than I look. And I look bad.",
})

add("WhatHappened", "Alarm", "😨", "Chatter", true, {
	"Someone threw me. Far.",
	"I was on fire. It was bad.",
	"Got launched into the pond.",
	"A hero landed on me!",
	"Things exploded. I flew.",
	"I don't even know. It was fast.",
	"One minute I'm walking, next I'm flying.",
	"Somebody grabbed me and... yeah.",
	"There was a zap. Then the ground.",
	"Long story. Mostly screaming.",
	"Big flash, big bang, big ouch.",
	"Got bitten. Don't ask.",
})

add("Lie", "Calm", "😇", "Chatter", true, {
	"I saw nothing.",
	"What fire? No fire here.",
	"Never seen you before in my life.",
	"Nobody threw anyone. Nope.",
	"It was like that when I got here.",
	"The dummy tripped. On its own.",
	"I was looking at a cloud.",
	"Your secret's safe with me.",
	"Hm? Me? I was asleep.",
	"Nothing happened. Move along.",
	"That crater? Always been there.",
})

add("Joke", "Party", "😁", "Laugh", true, {
	"Why did the dummy cross the road? It was thrown.",
	"I'd tell a gravity joke, but it'd fall flat.",
	"What's a hero in a puddle? A drip.",
	"I'm not hollow. I'm roomy.",
	"Why do dummies lose races? No guts.",
	"My insurance covers everything except me.",
	"I tried flying once. The landing needs work.",
	"I'd lend you a hand, but I lost it.",
	"Why's the pond grumpy? Too many dummies.",
	"What do capes and dummies share? Air time.",
	"I'm stuffed with jokes. And foam.",
	"Knock knock. Who's there? My head, on the ground.",
	"Why was the fountain sad? Everyone kept splashing it.",
	"What do you call a calm dummy? Unthrown.",
})

add("Laugh", "Party", "😆", "Laugh", true, {
	"Ha ha ha!",
	"Hee hee!",
	"Bwahaha!",
	"Ha! Good one!",
	"Hahaha! Stop! My seams!",
	"Snrk! Heh heh!",
	"Oh, that's hilarious!",
	"Ha! I can't breathe!",
	"Hoo hoo! Classic!",
	"Ahahaha! Again!",
})

add("Cry", "Sad", "😢", "Cry", true, {
	"Waaah!",
	"Sniff... sniff...",
	"Boo hoo hoo...",
	"Why does this always happen to me?",
	"I just want a nice day!",
	"Nobody loves dummies!",
	"Sob... I'm fine... sob...",
	"Hic... hic... waaah!",
	"Don't look at me!",
	"Everything is terrible!",
})

add("Sing", "Party", "🎵", "Chatter", true, {
	"La la la, I'm a dummy, la!",
	"Bounce me high, bounce me low!",
	"Doo be doo, flying through the blue!",
	"Oh, the park is green and the pond is wet!",
	"Hum hum, vinyl and foam!",
	"Fa la la, nobody throw me!",
	"Doo doo doo, crash test crew!",
	"Sing it loud, sing it proud, mostly hollow!",
	"Tra la la, my seams are fine!",
	"Hero, hero, wave at me-e-e!",
	"Bom bom bom, the fountain's broke!",
	"Whoop de doo, I lost a shoe!",
})

add("Scream", "Alarm", "😱", "Panic", true, {
	"AAAAAAAH!",
	"EEEEEEEK!",
	"WAAAAAH!",
	"AAAH! Like that?",
	"HELP! Oh, practice? AAAH!",
	"YAAAAAAH!",
	"Aaa-aaa-AAAAH!",
	"NOOOOOO!",
})

add("Insulted", "Angry", "😠", "Chatter", true, {
	"Excuse me?!",
	"How rude!",
	"Well, I never!",
	"Takes one to know one!",
	"Hey! I have feelings! Somewhere!",
	"Say that to my face! Wait, you did.",
	"Rude. So rude.",
	"I'll have you know I'm handcrafted!",
	"Hmph. My mother likes me.",
	"Ouch. Right in the self-esteem.",
})

add("Flattered", "Calm", "😊", "Chatter", true, {
	"Aw, shucks!",
	"Oh, stop it! Don't stop.",
	"You're too kind!",
	"Really? Me?",
	"I'm blushing! In vinyl!",
	"That's the nicest thing!",
	"Thanks! I polish daily.",
	"Hehe. I know.",
	"Flattery will get you everywhere.",
	"You just made my week!",
})

add("Forgive", "Calm", "🙂", "Chatter", true, {
	"It's okay. Water under the bridge.",
	"Apology accepted.",
	"Alright, I forgive you.",
	"Just don't do it again.",
	"We're good.",
	"No hard feelings. Some soft ones.",
	"Fine. Friends again.",
	"Okay. Hug it out?",
	"I forgive you. Mostly.",
	"Forgiven. Not forgotten, but forgiven.",
})

add("Unforgiving", "Angry", "😠", "Chatter", true, {
	"Sorry doesn't fix my arm.",
	"Nope. Not good enough.",
	"Talk is cheap.",
	"I'll think about it. No.",
	"Too late for sorry.",
	"Apology rejected.",
	"You threw me in a pond. Twice.",
	"Hmph. Try again next year.",
	"Not forgiven. Not forgotten.",
	"Sorry? Tell that to my seams.",
})

add("Bye", "Calm", "👋", "Chatter", true, {
	"Bye!",
	"See you around!",
	"Take care!",
	"Later!",
	"Bye bye!",
	"Fly safe!",
	"Don't be a stranger!",
	"Catch you later. Gently, please.",
	"Goodbye, hero!",
	"So long!",
})

add("Ask", "Calm", "🤔", "Chatter", true, {
	"Can you really fly?",
	"What's your favorite food?",
	"Do capes get in the way?",
	"Is being a hero hard?",
	"Seen any good rescues lately?",
	"Why do heroes always land like that?",
	"Do you know where my hat went?",
	"What's it like up there?",
	"Don't you ever get tired?",
	"Are you friends with the other heroes?",
	"Could you teach me to fly?",
	"How strong are you, exactly?",
	"Do you think I'd make a good hero?",
	"Ever been thrown? It's awful.",
	"Do heroes pay taxes?",
	"What brings you to the park?",
	"Who fixes your suit?",
	"Do you sleep in the cape?",
	"Is it true you can lift a bus?",
	"What's your secret identity? Kidding!",
	"Got any tips for not getting thrown?",
	"Do you like ducks? I like ducks.",
})

add("Hush", "Calm", "🤫", "None", true, {
	"Shh. Okay.",
	"Zipping my lips.",
	"Quiet as a mouse.",
	"Not a peep.",
	"Mm-hm. Silent.",
	"My lips are sealed.",
	"...",
})

add("Follow", "Calm", "👍", "Chatter", true, {
	"Lead the way!",
	"Right on your tail.",
	"Following!",
	"Okay, coming!",
	"You first.",
	"Wherever you go, I go.",
	"Slow down a bit, will you?",
	"Onward!",
	"Fine, I'll tag along.",
	"Not too fast! Little legs!",
})

add("Stay", "Calm", "👍", "Chatter", true, {
	"Okay, I'll wait here.",
	"I'll stay right here.",
	"Not moving an inch.",
	"I'll be right here.",
	"Sure. I'll guard this spot.",
	"Waiting. Patiently.",
	"Alright, stay it is.",
	"Rooted like a tree.",
})

add("Nod", "Calm", "👍", "None", true, {
	"Mm.",
	"Yep.",
	"Uh-huh.",
	"Sure.",
	"Mm-hm.",
	"Okay.",
})

add("Shrug", "Calm", "🤷", "Chatter", true, {
	"Beats me.",
	"No idea.",
	"Who knows?",
	"Eh. Whatever.",
	"Your guess is as good as mine.",
	"Don't ask me.",
	"Dunno.",
	"I'm just a dummy.",
})

add("Brave", "Angry", "😤", "Effort", true, {
	"Bring it on!",
	"Let's do this!",
	"I'm not scared! Much!",
	"Okay! Fight me!",
	"You're on!",
	"Fine! Square up!",
	"I was born for this! In a factory!",
	"Let's dance! The punchy kind!",
	"Ready when you are!",
	"Alright! No holding back!",
})

add("Friends", "Party", "❤️", "Chatter", true, {
	"Friends? Friends!",
	"Best buddies!",
	"Aww, of course we're friends!",
	"I've always liked you!",
	"Friends forever!",
	"Yes! Finally, a hero friend!",
	"Friend! Can I tell my mom?",
	"Pals! Let's get matching hats!",
	"Deal. Friends it is.",
	"Sure. Just don't throw me.",
})

add("NotFriends", "Alarm", "🤨", "Chatter", true, {
	"Friends? After what you did?",
	"We are not friends.",
	"Hmm. No.",
	"You threw me. Friends don't do that.",
	"Maybe someday. Not today.",
	"Friends? Ha. Funny.",
	"I'll have to check my list. Nope.",
	"Acquaintances. Distant ones.",
	"Prove it first.",
	"Good try.",
})

add("Threatened", "Alarm", "😨", "Scared", true, {
	"W-whoa! Okay! Okay!",
	"No need for that!",
	"Is that a threat?",
	"I'll do whatever you want!",
	"Please don't! I'm fragile!",
	"You wouldn't dare. Would you?",
	"I'm telling the heroes! The other ones!",
	"Okay, I'm leaving. Bye.",
	"Easy! Let's all calm down!",
	"You don't scare me! Much!",
})

add("Love", "Party", "😳", "Chatter", true, {
	"Oh! Uh! Wow! Me?",
	"I... I don't know what to say!",
	"You love me? Nobody loves me!",
	"Aww! I'm blushing!",
	"That's so sweet!",
	"Love you too! As a friend!",
	"Is this a prank?",
	"Wow. That's a lot. Thanks!",
	"Hehe. Stop it.",
	"Even with the dents?",
})

add("Hello", "Calm", "👋", "Chatter", true, {
	"Hello!",
	"Hi there!",
	"Hey!",
	"Oh, hi!",
	"Hello yourself!",
	"Hiya!",
	"Well, hello!",
	"H-hi.",
	"Yo.",
	"Hi. What do you want?",
})

add("Again", "Calm", "👍", "Chatter", true, {
	"Again? Okay!",
	"One more time, coming up.",
	"Encore! Here we go.",
	"Sure, again.",
	"Alright. Once more.",
	"Round two!",
	"Same thing? Same thing.",
	"Again?! Okay, okay.",
})

add("Warned", "Alarm", "⚠️", "Scared", true, {
	"Everybody! Watch out!",
	"Heads up, folks!",
	"Spread the word! Danger!",
	"You heard it! Get back!",
	"Listen up! Trouble's coming!",
	"Psst! Pass it on! Danger!",
	"Everyone! Be careful!",
	"Warning! Warning!",
})

add("Dancing", "Party", "😁", "Laugh", true, {
	"Ooh, a dance? Yes!",
	"Let's boogie!",
	"I thought you'd never ask!",
	"My moves are legendary!",
	"Dance-off! You're on!",
	"Watch these hips go!",
	"Music? Who needs music!",
	"Okay, but I lead.",
})

add("Calming", "Calm", "😌", "Chatter", true, {
	"Okay. Okay. Breathing.",
	"You're right. Calm.",
	"Deep breath in... and out.",
	"I'm calm. I'm so calm.",
	"Alright, I'm okay.",
	"Phew. Thanks.",
	"Calm. Very calm. Twitchy, but calm.",
	"Okay. Sorry. I'm good.",
})

add("DoingNothing", "Calm", "🙂", "Chatter", true, {
	"Just hanging out.",
	"Nothing much.",
	"Standing. I'm good at it.",
	"Waiting for something to happen.",
	"Enjoying the park.",
	"Trying not to get thrown.",
	"Thinking about lunch.",
	"Avoiding the pond.",
	"Counting clouds. Lost count.",
	"Dummy stuff. You wouldn't get it.",
})

add("Where", "Calm", "🙂", "Chatter", true, {
	"Just wandering.",
	"To the fountain, I think.",
	"Home. Eventually.",
	"Anywhere you aren't. Kidding!",
	"Wherever my legs go.",
	"Off to see the ducks.",
	"Grabbing lunch.",
	"Nowhere special.",
	"Away from the pond.",
	"To the bench. My bench.",
})

add("Age", "Calm", "🙂", "Chatter", true, {
	"Old enough to know better.",
	"Fresh out of the factory!",
	"Thirty, in dummy years.",
	"My warranty says three.",
	"Rude to ask a dummy that.",
	"Older than that bench. Younger than that tree.",
	"Ask my serial number.",
	"Mid-life. Mid-launch.",
	"Molded last spring!",
	"Not sure. Lost my birth tag.",
})

add("Like", "Calm", "🙂", "Chatter", true, {
	"Love it!",
	"Yeah, it's alright.",
	"Not my thing.",
	"Hmm, it's growing on me.",
	"It's the best!",
	"Eh. Could be worse.",
	"I like it more than ponds.",
	"Absolutely, yes!",
	"Not really, sorry.",
	"Ask me after lunch.",
})

add("Why", "Calm", "🤔", "Chatter", true, {
	"Sure, why not?",
	"Because.",
	"Great question.",
	"Long story.",
	"No idea, honestly.",
	"It seemed like a good idea.",
	"Why does anyone do anything?",
	"Because I'm a dummy.",
	"I was told to.",
	"That's classified.",
})

add("CopSpot", "Angry", "🚨", "Chatter", false, {
	"Police! Stop right there!",
	"Freeze! Hands where I can see them!",
	"Suspect in sight!",
	"That's the one! Move in!",
	"Don't make this worse!",
	"You there! Do not run!",
	"Dispatch, I have eyes on the suspect.",
	"Stay where you are!",
})

add("CopFire", "Angry", "🚨", "Effort", false, {
	"Drop it! Now!",
	"Taking the shot!",
	"Suspect is hostile!",
	"You were warned!",
	"Shots fired, shots fired!",
	"Last chance!",
})

add("CopLost", "Calm", "🤔", "Chatter", false, {
	"Lost visual. Fan out!",
	"Where did they go?",
	"Check the alley.",
	"They can't have gone far.",
	"Dispatch, suspect is gone.",
	"Keep looking. Somebody saw something.",
})

add("CopCuff", "Angry", "🚨", "Chatter", false, {
	"You're under arrest!",
	"Don't move. Cuffs are coming.",
	"Got you. Nice and easy.",
	"It's over. Hold still.",
	"You're coming with me.",
})

add("AgentSpot", "Angry", "🕶️", "Chatter", false, {
	"Federal agents! Don't move!",
	"Target acquired.",
	"We've been watching you.",
	"This is the Bureau. Stand down!",
	"Subject located. Closing in.",
	"You're on our list now.",
})

add("ArmySpot", "Angry", "🪖", "Effort", false, {
	"Contact front!",
	"Hostile spotted! Engage!",
	"Target in the open!",
	"Move, move, move!",
	"Weapons free!",
	"Eyes on the target!",
})

add("ThugSpot", "Angry", "😠", "Chatter", false, {
	"Wrong street, pal!",
	"Get 'em!",
	"This is our block!",
	"You picked a bad day!",
	"Nobody messes with us!",
	"Hand it over!",
})

add("CrewSpot", "Angry", "💰", "Chatter", false, {
	"Grab the bags! Go, go!",
	"Nobody be a hero!",
	"Clock's ticking!",
	"Keep them back!",
	"We're leaving rich today!",
	"Cops! Hurry it up!",
})

add("HunterSpot", "Angry", "🎯", "Chatter", false, {
	"There's our payday!",
	"Bounty's right there!",
	"Easy money. Take 'em down!",
	"Nothing personal. It's a contract.",
	"Target confirmed!",
	"Don't let the bounty get away!",
})

add("ThugFlee", "Alarm", "😰", "Scared", false, {
	"I'm out of here!",
	"Forget this!",
	"Not worth it!",
	"You didn't see me!",
	"Run for it!",
})

add("Mugged", "Alarm", "😨", "Scared", false, {
	"Help! I'm being robbed!",
	"Take it! Just take it!",
	"Somebody help me!",
	"Please, not my wallet!",
	"Thief! Thief!",
	"Leave me alone!",
})

add("Phone", "Alarm", "📱", "Chatter", false, {
	"Hello, police? You need to see this!",
	"I'm calling the cops!",
	"Yes, officer, right here! Hurry!",
	"Police? There's a maniac on my street!",
	"I'm reporting this!",
	"Operator! Send everyone!",
})

add("GreetName", "Calm", "❤️", "Chatter", false, {
	"{you}! Hey, {you}!",
	"Look who it is! Hi, {you}!",
	"{you}! My hero!",
	"Hey {you}, thanks again for before!",
	"Everyone, it's {you}!",
	"Good to see you, {you}!",
})

add("Regular", "Calm", "👋", "Chatter", false, {
	"Back again, {you}?",
	"Hey, regular!",
	"Oh, it's you again. Hi!",
	"You come here a lot, huh?",
	"Afternoon, {you}. The usual?",
	"I'm starting to recognise you.",
})

add("Stranger", "Calm", "🤔", "Chatter", true, {
	"Sorry, have we met?",
	"I don't think I know you.",
	"Nope. New face to me.",
	"Should I know you?",
	"Never seen you before, sorry.",
})

add("Faint", "Calm", "🤔", "Chatter", true, {
	"You look a bit familiar...",
	"Maybe? I see a lot of capes.",
	"Rings a bell. A small one.",
	"I think we waved once?",
})

add("RecallBad", "Angry", "😠", "Hiss", true, {
	"You're the one who hit me!",
	"You shot me! Of course I remember!",
	"You came at me with a blade!",
	"You blew me up! Not cool!",
	"You set me on fire!",
	"You threw me across the park!",
	"You dunked me in that muck!",
	"You ran me over! In a car!",
	"You knocked me out cold!",
	"You robbed me!",
	"You pointed a weapon at me!",
	"You were really rude to me.",
})

add("RecallGood", "Calm", "🥰", "Chatter", true, {
	"You patched me up! Thank you!",
	"You fixed my arm! Good as new!",
	"You brought me back! I owe you!",
	"You got me out of there!",
	"You helped me out. I remember.",
	"You set me free! My hero!",
	"You were so nice to me.",
	"You said sorry. That meant a lot.",
})

add("RecallSaw", "Alarm", "👀", "Chatter", true, {
	"I saw you hit someone!",
	"I saw you shoot someone!",
	"I saw you swing a blade around!",
	"I saw you blow someone up!",
	"I saw you set someone on fire!",
	"I saw you throw someone!",
	"I saw you dunk someone!",
	"I saw you run someone over!",
	"I saw you knock someone out!",
	"I saw you rob someone!",
	"I saw you threaten someone!",
	"I saw you being rude!",
	"I saw you patch someone up!",
	"I saw you fix someone's arm!",
	"I saw you bring someone back!",
	"I saw you rescue someone!",
	"I saw you help someone out!",
	"I saw you free someone!",
	"I saw you being kind!",
	"I saw you apologise. Classy.",
})

add("SawNothing", "Calm", "🤷", "Chatter", true, {
	"I didn't see a thing.",
	"Nothing. It's been quiet.",
	"Saw a pigeon. That's it.",
	"All calm around here.",
})

add("Accuse", "Angry", "😠", "Hiss", true, {
	"It was YOU! I saw you!",
	"Don't play dumb. You did it!",
	"You know exactly who did it!",
	"Ask yourself that question!",
})

add("Tattle", "Alarm", "👉", "Chatter", true, {
	"It was {you}! I saw it!",
	"{you} did it! Over there!",
	"Ask {you}. They know.",
	"I'd keep an eye on {you}.",
})

add("Resent", "Angry", "😠", "Hiss", false, {
	"Stay away from me, {you}!",
	"Oh great. It's you.",
	"Don't come any closer!",
	"I haven't forgotten, {you}.",
	"Not you again!",
})

add("Stammer", "Alarm", "😰", "Scared", true, {
	"W-whatever you say!",
	"O-okay! Okay! Don't shoot!",
	"I-I'll do it! Just lower that!",
	"Easy! Easy with that thing!",
	"Y-yes! Anything!",
	"P-please point that elsewhere!",
})

add("TrustTool", "Calm", "😌", "Chatter", true, {
	"Oh, a medic! Thank goodness.",
	"You're a doctor? I feel safer.",
	"Medic! Can you check this bump?",
	"Ah, the friendly kind of tool.",
})

add("WaryTool", "Cold", "😬", "Chatter", true, {
	"Could you put that down first?",
	"Why are you holding that?",
	"Talk, sure. Swing, no.",
	"I'll answer from right here.",
})

add("FearTool", "Alarm", "😱", "Scared", false, {
	"Not that thing again!",
	"Get that away from me!",
	"I remember that! Stay back!",
	"No no no, not again!",
})

add("CopHalt", "Angry", "🚨", "Chatter", false, {
	"Police! Drop it and get on the ground!",
	"Hands where I can see them!",
	"Stop right there! Hands up!",
	"Last warning. Put it down!",
	"Easy now. Nobody needs to get hurt.",
})

add("CopScene", "Calm", "🚧", "Chatter", false, {
	"Stay back, folks. Nothing to see.",
	"Keep moving, please. Give us room.",
	"Road's closed. Go around.",
	"Behind the line, everyone.",
})

add("CopClear", "Calm", "🚓", "Chatter", false, {
	"Scene's clear. Let's roll.",
	"Dispatch, we're wrapping up here.",
	"All done. Back to patrol.",
})

add("Surrender", "Alarm", "🙌", "Scared", false, {
	"Okay, okay! Don't shoot!",
	"I give up! I give up!",
	"It wasn't me! Fine, it was me!",
	"Hands up, see? Hands up!",
})

add("CopThanks", "Calm", "👮", "Chatter", false, {
	"Thanks for the help, citizen.",
	"Good work. We'll take it from here.",
	"Appreciate it. Stay safe out there.",
})

add("ArmsReload", "Alarm", "🔁", "Effort", false, {
	"Reloading!",
	"Cover me, I'm empty!",
	"Click. Uh oh. Reloading!",
	"Hang on, new mag!",
	"Out! Gimme a sec!",
})

add("ArmsWarn", "Alarm", "💣", "Panic", false, {
	"Fire in the hole!",
	"Everybody back!",
	"It's gonna blow!",
	"Clear the area!",
	"Heads down!",
})

add("ArmsAim", "Angry", "🎯", "Effort", false, {
	"Don't move.",
	"I've got you in my sights.",
	"Steady... steady...",
	"Hold still, pal.",
	"One wrong move...",
})

add("ArmsFumble", "Alarm", "😬", "Surprise", false, {
	"Whoops! Butterfingers!",
	"Hey! That was mine!",
	"How does this thing work?",
	"Wrong end! Wrong end!",
	"My hands! They slipped!",
})

add("ArmsTake", "Calm", "👍", "Chatter", true, {
	"Ooh, for me?",
	"Got it! Now what?",
	"I'll take good care of it.",
	"Heavier than it looks.",
	"Finders keepers!",
})

add("ArmsDrop", "Calm", "🤲", "Chatter", true, {
	"Fine, take it.",
	"It's all yours.",
	"Here you go.",
	"Didn't want it anyway.",
	"Okay, okay, dropping it.",
})

add("ArmsGuard", "Angry", "🛡️", "Effort", true, {
	"Nobody touches the boss.",
	"I've got your back.",
	"Stay behind me.",
	"Bodyguard mode: on.",
	"Back off! They're with me!",
})

add("ArmsHunt", "Angry", "🧟", "Effort", false, {
	"Zombie! I've got this!",
	"Back to the grave, you!",
	"Not today, walker!",
	"Stay down this time!",
	"Aim for the head!",
})

add("ArmsShow", "Party", "😎", "Chatter", false, {
	"Check this out!",
	"Pretty slick, huh?",
	"Watch and learn.",
	"Who wants a demo?",
	"Ta-da!",
})

add("ArmsShout", "Angry", "📢", "Effort", false, {
	"ATTENTION, PARK!",
	"EVERYBODY, CALM DOWN!",
	"THIS IS NOT A DRILL!",
	"CAN YOU HEAR ME NOW?",
	"MOVE ALONG, PEOPLE!",
})

add("Ambulance", "Alarm", "📞", "Chatter", false, {
	"Hello? We need an ambulance!",
	"Someone's down, send help!",
	"Yes, they're breathing... I think!",
	"Please hurry, it's bad!",
	"Corner of the park, come quick!",
})

add("Lifesaver", "Party", "🙌", "Chatter", false, {
	"You saved my life!",
	"I owe you one, hero!",
	"You're a lifesaver!",
	"I'm okay! Thanks to you!",
	"Best stranger ever!",
})

add("WrongAid", "Alarm", "😬", "Surprise", false, {
	"That's not what they need!",
	"Uh, wrong kit!",
	"Is that really going to help?",
	"Try something else!",
	"Hey, careful with that!",
})

add("MakeWay", "Calm", "✋", "Chatter", false, {
	"Step back, please!",
	"Give us some room!",
	"Paramedics, coming through!",
	"We've got it from here.",
	"Clear the area, folks!",
})

add("Assess", "Calm", "🩺", "Chatter", false, {
	"Can you hear me?",
	"Stay with me, okay?",
	"Let's see what we've got.",
	"Checking vitals.",
	"Easy now, we're here.",
})

add("Lift", "Calm", "💪", "Effort", false, {
	"On three! One, two...",
	"Lift together!",
	"Careful with them!",
	"Steady... steady...",
	"Onto the stretcher!",
})

add("Handover", "Calm", "👍", "Chatter", false, {
	"Nice work, we'll take it.",
	"You did great, thanks!",
	"Good job keeping them stable!",
	"Thanks for stepping in!",
	"We've got them now.",
})

add("TakeCover", "Alarm", "🛡️", "Scared", false, {
	"Get down!",
	"Take cover!",
	"Not safe, back off!",
	"We can't work like this!",
	"Wait for it to clear!",
})

add("Discharged", "Party", "🎉", "Chatter", false, {
	"Good as new!",
	"Never felt better!",
	"Thanks, doc!",
	"Back on my feet!",
	"Time to go home!",
})

add("Oops", "Party", "😅", "Surprise", false, {
	"Whoa, whoa, whoa!",
	"Oops!",
	"That bench is cursed!",
	"I'm fine! Totally fine!",
	"Nobody saw that, right?",
})

add("Overwhelmed", "Alarm", "😰", "Panic", false, {
	"I can't breathe...",
	"Everything's spinning!",
	"I need to sit down...",
	"It's too much!",
	"Somebody, please...",
})

add("Unwell", "Hurt", "🤢", "Groan", false, {
	"I don't feel so good...",
	"My chest feels tight...",
	"Something's wrong...",
	"I need a minute...",
	"Ugh, my head...",
})

add("Stung", "Hurt", "🐝", "Hurt", false, {
	"Ow! Something stung me!",
	"A bee! Get it off!",
	"My arm's swelling up!",
	"Ouch! That burns!",
	"I'm allergic! I'm allergic!",
})

local iconList = {
	{ "Gun", "🔫" },
	{ "Knife", "🔪" },
	{ "Blade", "🗡️" },
	{ "Axe", "🪓" },
	{ "Bomb", "💣" },
	{ "Bow", "🏹" },
	{ "Rocket", "🚀" },
	{ "Heart", "❤️" },
	{ "Eyebrow", "🤨" },
	{ "Skull", "💀" },
	{ "ThumbsUp", "👍" },
	{ "Sweat", "😰" },
	{ "Fear", "😨" },
	{ "Scream", "😱" },
	{ "Fire", "🔥" },
	{ "Zap", "⚡" },
	{ "Sick", "🤢" },
	{ "Cold", "🥶" },
	{ "Phone", "📱" },
	{ "Camera", "📸" },
	{ "Flag", "🚩" },
	{ "Bill", "🧾" },
	{ "Star", "🤩" },
	{ "Wave", "👋" },
	{ "Eyes", "👀" },
	{ "Party", "🥳" },
	{ "Sleep", "😴" },
	{ "Music", "🎵" },
	{ "Question", "❓" },
	{ "Exclaim", "❗" },
}

local icons: { string } = {}
local iconIndexes: { [string]: number } = {}
for _, pair in iconList do
	table.insert(icons, pair[2])
	iconIndexes[pair[1]] = #icons
end

local emojiByKey = table.freeze(emojis)

local Lines = {
	Keys = table.freeze(keys),
	Say = table.freeze(say),
	Emoji = emojiByKey,
	Moods = emojiByKey,
	Tone = table.freeze(tones),
	Colors = Colors,
	Voice = table.freeze(voices),
	Reply = table.freeze(replies),
	Icons = table.freeze(icons),
	Icon = table.freeze(iconIndexes),
	Forms = Forms,
	Names = table.freeze({
		"Dave",
		"Gerald",
		"Mel",
		"Barry",
		"Clive",
		"Dale",
		"Doug",
		"Earl",
		"Frank",
		"Gordon",
		"Hank",
		"Irving",
		"Jerry",
		"Keith",
		"Lenny",
		"Marty",
		"Norm",
		"Ollie",
		"Phil",
		"Ray",
		"Stan",
		"Ted",
		"Vern",
		"Walt",
		"Arnie",
		"Bert",
		"Carl",
		"Dennis",
		"Eddie",
		"Floyd",
		"Gus",
		"Herb",
		"Ivan",
		"Jasper",
		"Kevin",
		"Lloyd",
		"Murray",
		"Neville",
		"Otis",
		"Percy",
		"Quentin",
		"Rudy",
		"Sid",
		"Terry",
		"Ulf",
		"Vince",
		"Wally",
		"Xavier",
		"Yuri",
		"Zeke",
		"Alfie",
		"Benny",
		"Chester",
		"Derek",
		"Ernie",
		"Fergus",
		"Glen",
		"Howard",
		"Iggy",
		"Jonah",
		"Kurt",
		"Lou",
		"Monty",
		"Nigel",
		"Oscar",
		"Pete",
		"Reggie",
		"Sammy",
		"Toby",
		"Vic",
		"Wendell",
		"Barney",
		"Cliff",
		"Duncan",
		"Elmer",
		"Felix",
		"Grant",
		"Hugo",
		"Ike",
		"Jeff",
		"Kip",
		"Leroy",
		"Milo",
		"Ned",
		"Otto",
		"Rex",
		"Simon",
		"Trevor",
		"Wilbur",
		"Ziggy",
		"Bob",
		"Morris",
		"Clem",
		"Rodney",
		"Stu",
	}),
	FemaleNames = table.freeze({
		"Linda",
		"Brenda",
		"Agnes",
		"Barbara",
		"Carol",
		"Doris",
		"Edna",
		"Fiona",
		"Gloria",
		"Hazel",
		"Irene",
		"Joan",
		"Lorraine",
		"Madge",
		"Nancy",
		"Olive",
		"Peggy",
		"Rita",
		"Sally",
		"Tina",
		"Una",
		"Vera",
		"Myrtle",
		"Yvonne",
		"Alma",
		"Bev",
		"Cindy",
		"Debbie",
		"Ellie",
		"Fay",
		"Gwen",
		"Holly",
		"Ida",
		"Judy",
		"Kay",
		"Lucy",
		"Mabel",
		"Nora",
		"Opal",
		"Pam",
		"Rosa",
		"Sue",
		"Trudy",
		"Val",
		"Wendy",
		"Abby",
		"Bonnie",
		"Connie",
		"Dot",
		"Ethel",
		"Flo",
		"Greta",
		"Hilda",
		"Iris",
		"Jill",
		"Kitty",
		"Lola",
		"Maxine",
		"Nell",
		"Pearl",
		"Ruth",
		"Shirley",
		"Tess",
		"Viv",
		"Winnie",
		"Ada",
		"Bridget",
		"Cora",
		"Daisy",
		"Elaine",
		"Frances",
		"Gail",
		"Harriet",
		"Inez",
		"Janet",
		"Kim",
		"Lena",
		"Marlene",
		"Norma",
		"Patty",
		"Rhonda",
		"Stella",
		"Tammy",
		"Polly",
		"Maggie",
		"Joy",
		"June",
		"Mildred",
		"Bea",
		"Glenda",
	}),
}

function Lines.Count(key: string): number
	local list = say[key]
	return if list then #list else 0
end

function Lines.Code(key: string, index: number, form: number?, icon: number?, serial: number?): number
	local keyIndex = keyIndexes[key]
	if not keyIndex then
		return 0
	end
	local line = (math.floor(index) - 1) % #say[key] + 1
	local iconIndex = math.clamp(math.floor(icon or 0), 0, 63)
	local formIndex = math.clamp(math.floor(form or Forms.Both), 0, 3)
	local serialIndex = math.floor(serial or 0) % 8
	return line + keyIndex * 256 + iconIndex * 65536 + formIndex * 4194304 + serialIndex * 16777216
end

function Lines.Key(code: number): string?
	if code <= 0 or code % 1 ~= 0 or code % 256 == 0 then
		return nil
	end
	return keys[code // 256 % 256]
end

function Lines.Read(code: number): (string, string, string, string, number)
	local key = Lines.Key(code)
	if not key then
		return "", "", Colors.Calm, "None", 0
	end
	local list = say[key]
	local text = list[(code % 256 - 1) % #list + 1]
	local form = code // 4194304 % 4
	local override = icons[code // 65536 % 64]
	local emoji = if form == Forms.Words then "" else override or emojis[key]
	local colour = Colors[tones[key]]
	if form == Forms.Emoji then
		return emoji, "", colour, voices[key], 2
	end
	local seconds = if replies[key] then math.clamp(#text / 12 + 1.5, 3, 7) else 4
	return emoji, text, colour, voices[key], seconds
end

return table.freeze(Lines)
