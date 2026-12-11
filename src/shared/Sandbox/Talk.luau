--!strict

export type Intent = {
	Kind: number,
	Code: number,
	Words: number,
	Polite: boolean,
	Group: boolean,
	Rude: boolean,
}

type Entry = {
	Kind: number,
	Code: number,
	Self: number,
	Weak: boolean,
	Fallback: number,
}

type Node = {
	Next: { [string]: Node },
	Entry: Entry?,
}

type State = {
	Order: number,
	Question: number,
	Social: number,
	ClauseOrder: number,
	ClauseWeak: number,
	ClauseQuestion: number,
	ClauseSocial: number,
	Blocked: boolean,
	AtStart: boolean,
	Negate: Entry?,
	Flags: { boolean },
}

type Handler = (State, Entry, string?) -> ()

local maxLength = 200
local maxPhraseWords = 5
local fuzzyLength = 4

local Kinds = table.freeze({ Social = 1, Question = 2, Order = 3, Unknown = 4 })
local splitKind = 5
local negateKind = 6
local neutralKind = 7

local flagNames = { "Group", "Polite", "Rude", "Plain" }
local groupFlag = 1
local politeFlag = 2
local rudeFlag = 3

local orders = table.freeze({
	"Follow",
	"Come",
	"Go",
	"Run",
	"Hide",
	"StandOn",
	"GetIn",
	"PickUp",
	"Jump",
	"Dance",
	"Kneel",
	"Turn",
	"Sit",
	"Lie",
	"Stand",
	"Fight",
	"FightMe",
	"Help",
	"Bring",
	"HelpMe",
	"PullOut",
	"HandsUp",
	"Wave",
	"Clap",
	"Point",
	"Stretch",
	"Drop",
	"Look",
	"Stay",
	"Stop",
	"Free",
	"Quiet",
	"Scream",
	"Calm",
	"Laugh",
	"Cry",
	"Sing",
	"Nod",
	"Shrug",
	"Again",
	"Warn",
	"GetOut",
	"Cheer",
	"LineUp",
	"Scatter",
	"LookUp",
	"Freeze",
	"PlayDead",
	"Salute",
	"Bow",
	"Flex",
	"Hug",
	"Spin",
	"Crawl",
	"Wait",
	"Sleep",
	"WakeUp",
	"Swim",
	"Pray",
	"ThumbsUp",
	"Guard",
	"Arm",
	"Duel",
})

local socials = table.freeze({
	"Hello",
	"Bye",
	"Thanks",
	"Sorry",
	"Compliment",
	"Insult",
	"Threat",
	"Love",
	"Yes",
	"No",
	"Laugh",
	"Joke",
	"Cheer",
	"Calm",
	"Hug",
})

local questions = table.freeze({
	"Name",
	"HowAreYou",
	"WhatHappened",
	"WhoHurt",
	"AreYouOkay",
	"Friends",
	"Scared",
	"Like",
	"Where",
	"Doing",
	"Age",
	"TellJoke",
	"Why",
	"WhoAreYou",
	"Hungry",
	"Favorite",
	"Remember",
	"Saw",
})

local orderLines = [[
Follow: follow, follow me, come with me, walk with me, stick with me, stay with me, tag along, come along
Follow: after me, this way, keep up, chase me, catch me, join me, let us go, with me, stay close, follow us
Come: come, come here, come on, come back, come to me, come closer, over here, get over here, here, closer
Come: approach, come over, come over here, back here, get back here, here boy, to me
Go: go, go away, get lost, leave me alone, leave, move, move away, shoo, scram, begone, away, go home
Go: back off, back up, go back, get away, beat it, buzz off, go over there, over there, go there, walk
Go: walk away, move it, get going, go forward, out of my way, get out of my way, make way
Run: run, run away, run for your life, run for it, sprint, flee, escape, dash, hurry, hurry up, go fast
Run: faster, zoom, speed up, jog, bolt, run fast, run around
Hide: hide, go hide, duck, take cover, get down, find cover, hide yourself, cover, hide behind
Hide: hide somewhere
StandOn: stand on, stand on it, stand on that, stand on top, get on top, on top, get on, step on
StandOn: step on it, climb on, climb, climb up, jump on, get up there
GetIn: get in, get inside, get in the car, get in there, hop in, jump in, climb in, go in, go inside, enter
GetIn: ride, drive, board, hop on, sit in, take a ride, get on board
PickUp: pick up, pick it up, pick that up, pick me up, pick, grab, grab it, grab that, take, take it
PickUp: take this, lift, lift it, hold, hold this, catch, catch this, collect, get it, carry me
Jump: jump, hop, leap, jump up, jump high, jump around, bounce, do a jump, jump up and down, spring
Jump: hop around
Dance: dance, boogie, groove, bust a move, shake it, dance for me, do a dance, show me your moves
Dance: show me your dance, dance party, party, disco, floss, do the floss, griddy, do the griddy
Dance: moonwalk, let us dance, wiggle, do a little dance, breakdance, dab
Kneel: kneel, kneel down, get on your knees, on your knees, knees, take a knee, bend the knee
Kneel: kneel before me, one knee, down on one knee
Turn: turn, turn around, turn left, turn right, turn back, face me, look behind you, about face, rotate
Turn: face the other way, turn away, face away
Sit: sit, sit down, take a seat, have a seat, seat, be seated, sit still, sit here, sit there, squat
Sit: sit on the ground, sit up
Lie: lie down, lay down, lie, lay, lie flat, lay flat, lie on the ground, lay on the ground, on the ground
Lie: get on the ground, get down on the ground, rest, lie on your back, lay there
Stand: stand, stand up, get up, rise, on your feet, get on your feet, stand tall, straighten up, arise
Fight: fight, attack, punch, beat up, hit, kick, slap, beat, smack, kill, hurt, go get him, get him
Fight: get her, get them, sic them, take him down, take them down, battle, brawl, wrestle, tackle
Fight: shoot, destroy, fight him, fight them, go fight, bonk, whack, knock out, knock him out
Fight: karate chop, chop, headbutt, body slam, smash
FightMe: fight me, come at me, bring it on, 1v1 me, 1v1, duel me, duel, let us fight, try me, square up
FightMe: put them up, fight you, i challenge you, challenge, you want to fight, spar, spar with me
Help: help, help him, help her, help them, help that guy, help him out, help out, go help, assist, aid
Help: rescue, save, heal, save him, save them, protect, protect him, go save, first aid, medic
Bring: bring, bring it, bring it here, bring it to me, bring me, bring that, bring back, bring it back
Bring: fetch, go fetch, carry, give me, give, give it, give it to me, hand me, hand it over, pass me
Bring: pass it, get me, deliver
HelpMe: help me, save me, heal me, rescue me, i need help, need help, i am hurt, help us, protect me
HelpMe: sos, mayday, i need you, i am stuck, come help me, help help
PullOut: pull out, pull it out, pull that out, pull him out, pull me out, pull, pull it, yank, yank it
PullOut: tug, drag, drag it, take it out, extract, get me out, get it out, get him out, unstuck, unstick
HandsUp: hands up, put your hands up, stick them up, reach for the sky, arms up, raise your hands
HandsUp: raise your arms, hands in the air, surrender, give up, hands high, hands above your head
Wave: wave, wave hello, wave goodbye, wave at me, wave to me, wave your hand, say hi, say hello
Wave: say bye, wave bye, wave back
Clap: clap, clap your hands, clap for me, applaud, applause, give a round of applause
Clap: round of applause, slow clap, clap clap, clap along
Point: point, point at, point at it, point at me, point at that, point there, point to, point the way
Point: show me, show me where, show the way
Stretch: stretch, stretch out, warm up, limber up, do a stretch, do some stretch, exercise, work out
Stretch: yoga, touch your toes
Drop: drop, drop it, drop that, let go, let it go, let go of it, put it down, put down, put that down
Drop: release, throw, throw it, toss, toss it, leave it
Look: look, look at me, look here, look at this, look at that, look at it, look around, look over there
Look: look over here, look this way, watch, watch me, watch this, see this, check it out
Look: check this out, eyes on me, observe, stare
Stay: stay, stay here, stay there, stay put, stay back, stay right there, do not move, do not go
Stay: do not leave, remain, hold position, stand still, stay still, keep still, hold still, wait here
Stay: sit tight
Stop: stop, halt, stop it, stop that, quit it, quit, cut it out, enough, that is enough, cease
Stop: knock it off, never mind, cancel, abort, no more, stop stop, give it a rest, forget it
Free: free, go free, be free, set free, set him free, you are free, untie, let him go, let her go
Free: let them go, let me go, free him, free them, free me, release him, release them, unlock
Free: break free, liberate, you can go, let loose
Quiet: be quiet, shut up, quiet, quiet down, shh, sh, hush, shush, silence, zip it, zip your lips
Quiet: stop talk, stop scream, stop yell, stop shout, keep it down, pipe down, be silent, mute
Quiet: not a word
Scream: scream, yell, shout, screech, shriek, holler, scream loud, yell loud, louder, make noise
Scream: be loud, roar, scream for me, aah
Calm: calm down, calm, chill, chill out, relax, take it easy, breathe, deep breath, take a deep breath
Calm: settle down, cool it, cool down, easy, stop panic, slow down, be calm, stay calm, keep calm
Laugh: laugh, giggle, chuckle, laugh out loud, laugh for me, do a laugh, cackle, laugh hard
Laugh: laugh it up
Cry: cry, sob, weep, bawl, cry for me, be sad, tear up, boo hoo, shed a tear, whimper, pout
Sing: sing, sing a song, sing for me, sing me a song, song, hum, serenade, rap, make music, karaoke
Sing: sing along, la la la
Nod: nod, nod your head, nod yes, say yes, agree, nod for me, bob your head, nod along
Nod: nod if you agree
Shrug: shrug, shrug your shoulders, do a shrug, shrug it off, shrug for me, act confused, be confused
Again: again, do it again, do that again, one more time, once more, one more, repeat, repeat that
Again: encore, keep going, continue, do it, go on, do not stop, more, same thing
Warn: watch out, look out, be careful, careful, warn, warn them, warn everyone, heads up, danger
Warn: incoming, beware, alert, it is dangerous, sound the alarm, raise the alarm
GetOut: get out, get out of here, get out of there, get out of the car, out, exit, hop out, jump out
GetOut: step out, climb out, get off, come out, leave the car, out of the car, out you go
Cheer: cheer, cheer for me, cheer up, celebrate, go wild, make some noise, root for me, chant
Cheer: cheer them on, hype me up, get hyped
LineUp: line up, get in line, form a line, make a line, single file, line, fall in line, queue
LineUp: queue up, stand in line, get in a row, in a row
Scatter: scatter, disperse, spread out, split up, break it up, go everywhere, separate, clear the area
Scatter: evacuate, clear out, run in all directions, move apart, fan out, spread
LookUp: look up, look at the sky, look in the sky, look to the sky, look up there, look above
LookUp: look upward, eyes up, up there, gaze up
Freeze: freeze, freeze right there, stop right there, statue, be a statue, hold it, hold it right there
Freeze: stay frozen, frozen, red light, do not move a muscle, stop move
PlayDead: play dead, die, drop dead, fake your death, pretend to be dead, act dead, be dead
PlayDead: fake death, bang, play possum, pretend you are dead
Salute: salute, salute me, give a salute, give me a salute, at attention, stand at attention
Salute: attention, sir yes sir, salute the flag
Bow: bow, bow down, bow down to me, take a bow, bow to me, bow before me, bow for me, give a bow
Bow: curtsy, kowtow
Flex: flex, flex your muscles, show your muscles, show me your muscles, muscles, pose, strike a pose
Flex: show off, be strong, look strong, biceps, flex on them, show me your strength, power pose
Hug: hug, hug me, give me a hug, give a hug, hug him, hug her, hug them, embrace, cuddle, squeeze
Hug: hug it out
Spin: spin, spin around, twirl, do a twirl, do a spin, spin in circles, whirl, pirouette, do a 360
Spin: 360, go around in circles, spin spin, do a barrel roll
Crawl: crawl, crawl around, crawl on the ground, get on all fours, on all fours, creep, slither
Crawl: army crawl, crawl to me, crawl over here, sneak, crouch
Wait: wait, hold on, hang on, wait for me, wait up, hold up, one second, one sec, just a sec
Wait: just a second, one moment, be patient, pause, wait a minute, wait a second, give me a second
Wait: be right back, sec
Sleep: sleep, nap, go to sleep, take a nap, go to bed, bedtime, snooze, night night, fall asleep
Sleep: doze, doze off, zz, time for bed, get some sleep, get some rest
WakeUp: wake up, wake, rise and shine, wakey wakey, open your eyes, awaken, time to wake up
Swim: swim, go swim, dive, paddle, doggy paddle, jump in the water, get in the water, do a swim
Swim: swim around, breaststroke, backstroke, take a swim, go for a swim, swim to me
Pray: pray, pray for me, say a prayer, prayer, worship, meditate, hands together
Pray: put your hands together, praise
ThumbsUp: thumbs up, thumb up, two thumbs up, give me a thumbs up, give a thumbs up, a thumbs up
ThumbsUp: thumbs, give it a thumbs up, approve
Guard: guard, guard me, guard us, stand guard, be my guard, bodyguard, be my bodyguard, cover me
Guard: watch my back, have my back, defend me, escort me, keep me safe
Arm: arm yourself, arm up, gear up, take my weapon, take the weapon, grab a weapon, take my gun, weapon
Arm: use this weapon
Duel: duel him, duel her, duel them, duel each other, have a duel, fight each other, square off
]]

local socialLines = [[
Hello: hello, hi, hey, yo, sup, what is up, howdy, hiya, heyo, greetings, good morning, good afternoon
Hello: good evening, hey there, hi there, hello there, hola, oi, nice to meet you, welcome, ahoy, aloha
Bye: bye, goodbye, bye bye, see you, see you later, see you soon, later, farewell, good night, goodnight
Bye: peace out, got to go, i have to go, i am leaving, take care, catch you later, talk to you later
Bye: adios, ciao
Thanks: thanks, thank you, thank, thanks a lot, thank you so much, thanks so much, thank you very much
Thanks: much appreciated, appreciate it, i appreciate it, cheers, many thanks
Sorry: sorry, my bad, i am sorry, so sorry, apologies, my apologies, i apologize, oops, whoops, oopsie
Sorry: forgive me, pardon, pardon me, excuse me
Compliment: you are cool, cool, nice, good job, great job, nice job, well done, awesome, you are awesome
Compliment: amazing, you are amazing, you rock, you are the best, not bad, good boy, good girl
Compliment: you are smart, you are funny, you are nice, epic, good game, well played, great, good, wow
Compliment: impressive, beautiful, pretty, cute, you are cute, brilliant, perfect, bravo, legend
Compliment: you are a legend, nice one
Insult: stupid, dumb, idiot, noob, loser, ugly, trash, bad, weirdo, clown, dork, nerd, jerk, lame
Insult: bozo, moron, fool, freak, useless, garbage, rubbish, boring, smelly, stinky, stink, suck
Insult: you suck, you stink, crybaby, dunce, weak, i hate you, hate you, hate, you are a baby, big baby
Insult: you are bad, worst, you are the worst, pathetic, annoying, gross, i do not like you
Threat: kill you, i will kill you, hurt you, i will hurt you, i will get you, you are dead
Threat: you are going down, watch your back, destroy you, i will destroy you, beat you up
Threat: i will beat you, punch you, i will punch you, you will die, you are going to die, end you
Threat: i will end you, or else, i will find you, you will pay, smash you
Love: i love you, love you, i like you, love, i love, you are my best friend, my best friend
Love: best friend, i adore you, xoxo, kiss, kisses, mwah, marry me, will you marry me, be mine
Yes: yes, yeah, yep, yup, sure, ok, alright, of course, fine, agreed, deal, correct, right, true, uh huh
Yes: absolutely, definitely, sounds good, why not, i guess, aye, affirmative, no problem, totally
Yes: i know right, exactly, indeed, certainly, yes please
No: no, nope, nah, no way, not really, no thanks, no thank you, wrong, false, negative, not now, no no
No: uh uh
Laugh: lol, haha, ha, that is funny, so funny, funny, hilarious
Joke: knock knock, joke, i have a joke, want to hear a joke, here is a joke, why did the chicken
Joke: guess what, just kidding, i am joking, i am kidding, kidding, gotcha, prank, pranked, april fools
Cheer: yay, woohoo, hooray, hurray, yippee, yahoo, woo, we did it, we won, go team, victory, huzzah
Cheer: wahoo
Calm: do not worry, it is ok, it is fine, it is alright, you are safe, you are ok, it will be ok
Calm: no worries, everything is fine, everything is ok, i got you, do not be scared, do not be afraid
Calm: do not panic, there there, you will be fine, going to be ok, it is safe, do not cry
Calm: do not be sad
Hug: hugs, big hug, group hug, i hug you, hug you, bear hug, sending hugs, virtual hug
]]

local questionLines = [[
Name: what is your name, your name, name, what are you called, what do i call you, what should i call you
Name: tell me your name, do you have a name, what is you name, got a name, say your name
Name: what do they call you
HowAreYou: how are you, how are you doing, how is it going, how do you feel, how are you feeling
HowAreYou: how you doing, how about you, how is your day, how have you been, how is life
HowAreYou: how are things, how do you do, how you feel
WhatHappened: what happened, what happen, what is going on, what went wrong, what was that
WhatHappened: what just happened, what is happening, what is wrong, what happened to you
WhatHappened: what is the matter, what is going on here
WhoHurt: who hurt you, who did this, who did this to you, who did that, who did that to you, who did it
WhoHurt: who attacked you, who hit you, who was it, who beat you, who punched you, who is responsible
WhoHurt: who is the bad guy
AreYouOkay: are you ok, are you alright, are you all right, you all right, you ok, you alright
AreYouOkay: are you hurt, you hurt, are you fine, you good, are you good, are you injured
AreYouOkay: does it hurt, are you safe, are you well, is everything ok, everything ok, are you sick
AreYouOkay: do you feel ok
Friends: are we friends, we friends, be my friend, will you be my friend, can we be friends, be friends
Friends: want to be friends, are you my friend, you my friend, be my buddy, be my pal, friends with me
Friends: let us be friends, be friends with me, we are friends
Scared: are you scared, are you afraid, you scared, you afraid, are you frightened, are you nervous
Scared: are you terrified, do you get scared, are you scared of me, you scared of me, scared, afraid
Scared: do i scare you, is it scary
Like: do you like, you like, do you love, do you enjoy, what do you like, do you like me
Like: what do you love, do you prefer, you like me
Where: where, where are you going, where are you, where do you live, where are we, where you going
Where: where to, where is it, where are you from, where do you come from, which way, where were you
Where: where did you go
Doing: what are you doing, what you doing, what are you up to, what you up to, what doing
Doing: what do you do, what are you doing here, doing what
Age: how old are you, how old, what is your age, your age, age, when were you born
Age: when is your birthday, birthday, how many years old, are you old, are you a kid
TellJoke: tell me a joke, tell a joke, tell joke, tell me joke, say a joke, know a joke, know any joke
TellJoke: make me laugh, say something funny, tell me something funny, be funny, got any joke
TellJoke: another joke
Why: why, how come, what for, for what, why did you do that, reason, what is the reason, explain
WhoAreYou: who are you, what are you, who is this, who is that, who you, introduce yourself
WhoAreYou: tell me about yourself, are you a robot, are you human, are you real, are you alive
WhoAreYou: what is this thing, are you a dummy
Hungry: are you hungry, you hungry, hungry, are you thirsty, thirsty, do you want food, want food
Hungry: want some food, want to eat, want a snack, what do you eat, do you eat, food, snack, lunch
Hungry: lunch time, dinner
Favorite: favorite, what is your favorite, favorite color, favorite food, favorite thing, favorite game
Favorite: what do you like best, what do you like most, best thing, like best, like most
Remember: do you remember me, remember me, do you know me, you know me, have we met, recognize me
Remember: do you recognize me, remember who i am, do you remember, you remember me
Saw: what did you see, did you see that, did you see anything, what did you witness, see anything
Saw: did you see what happened, what have you seen, you see that, did you see it, any witnesses
]]

local flagLines = [[
Group: everyone, everybody, every one, all of you, you all, all you, you guys, guys, people, team, crowd
Group: folks, squad, gang, dummies, all together
Polite: please, kindly, could you, would you, can you
Rude: shut up, die, drop dead
Plain: my bad, not bad, too bad, bad guy, bad guys, bad day, you all right, the trash, the garbage
]]

local markerLines = [[
Split: and, then, also, but, plus
Negate: do not, never
Neutral: too bad, bad guy, bad guys, bad day, do not know, i do not know, right now
]]

local rewriteLines = [[
do not: dont
can not: cant
will not: wont
is not: aint, isnt
are not: arent
was not: wasnt
were not: werent
did not: didnt
does not: doesnt
has not: hasnt
have not: havent
had not: hadnt
should not: shouldnt
could not: couldnt
would not: wouldnt
i am: im, iam
you are: youre, youare
they are: theyre
it is: its
what is: whats, wats, wuts
where is: wheres
that is: thats
who is: whos
how is: hows
he is: hes
she is: shes
there is: theres
here is: heres
let us: lets
i will: ill
you will: youll
they will: theyll
i have: ive
you have: youve
we have: weve
you would: youd
you all: yall, yal
come on: cmon, comeon
come here: cmere, comere, comehere
them: em, dem
going to: gonna, finna
want to: wanna
got to: gotta
let me: lemme
give me: gimme
i do not know: idk, dunno
kind of: kinda
i am going to: imma, ima
trying to: tryna
what are you: whatcha, watcha
you: u, ya, yu, yuo
your: ur, yur, yor, yer
are: r
why: y
and: n
be: b
see: c
ok: k, kk, okay, oki, okie, okey, oke, okai, kay
please: pls, plz, plez, pleez, pleaz, pleas, plis, pliz
thanks: thx, thnx, thanx, tnx, thnks, thks
thank you: ty, tysm, tyvm, thanku, thankyou
never mind: nvm, nevermind
what are you doing: wyd
how about you: hbu, wbu
how are you: hru
what is up: wassup, wasup, wazzup, whatsup, wsp
what: wat, wut, wht, whut, wha
when: wen
where: wer, whr
how: hw
doing: doin
going: goin
nothing: nothin
something: somethin, sumthin
because: cuz, coz, cus, bc
though: tho
right now: rn
of course: ofc
no problem: np
i know right: ikr
just kidding: jk
be right back: brb, afk
got to go: gtg, g2g
see you: cya
talk to you later: ttyl
later: l8r
good night: gn, gnight
night: nite
good morning: gm
great: gr8
good game: gg
well played: wp
lol: lmao, lmfao, rofl, xd, lolz, lul, kek
i love you: ily, ilu, ilysm, iloveyou
love: luv, lov
shut up: stfu, shutup
get out: gtfo, getout
people: ppl, peeps
everyone: every1, evry1, evryone
everybody: evrybody, errbody
follow: folow, flolow, fallow, folo, foll, follw, folloe
follow me: followme
dance: danse, dnace, dacne, danc, dence
jump: jmup, jupm, jum, jumb
help: hlep, halp, hepl, hlp, hep
help me: helpme
fight: figth, fite, fihgt, fought
fight me: fightme
stop: stahp, sotp, stp
sit: sat
sit down: sitdown
stand up: standup
get up: getup
wake up: wakeup
hands up: handsup
thumbs up: thumbsup
calm down: calmdown
lie down: liedown
lay down: laydown
go away: goaway
get in: getin
pick up: pickup
line up: lineup
look up: lookup
play dead: playdead
i am sorry: imsorry
kneel: kneal, nele, neel, knell, knelt
hide: hidde, hied, hid
friend: freind, frend, fren
friends: freinds, frends, frens
sorry: sory, sorri, sorrey, srry, sry, soz, sowwy, sowy
noob: n00b, newb, nub
dumb: dum
stupid: stoopid, stupit, stuped, stupd, stuipd
idiot: idot, idoit
loser: looser
ugly: ugli
punch: punsh
attack: atack, attak, atk
here: hre, heer
come: kom, came
look: luk
good: gud
nice: nise
cool: kool
awesome: awsome, awsum, awesom
funny: funy
scared: scard, skared
hungry: hungy, hungery, hungri
favorite: favrite, favorit, favourite, fav, fave
name: naem
yes: yas, yus, yesh
yeah: yea, yeh, ye, yah, yuh
nah: naw
nope: nop
hi: hai
hello: helo, hallo, hullo, ello
hey: heya, hay
bye: bai
goodbye: goodby
bye bye: byebye
again: agian, agin
freeze: freez
salute: salut
pray: prey
run: ran
swim: swam
sing: sang
sleep: slept
wake: woke
stand: stood
bring: brought
throw: threw
dive: dove
lie: lying
die: dying
panic: panicking
color: colour
hugs: hugz
]]

local fillerText = [[
a an the this that these those it is am are was were be been being do does did done have has had will would
can could should shall may might must i you he she we they me him her us them my your his our their mine yours
myself yourself himself herself ourselves themselves to of in on at by for with from up down out over under into
onto off about again here there where when what who why how which whose not no yes and or but so then also now
just only very really too much many more most some any all every each other another one two three four five ten
first last next oh ah um uh hmm huh well like want need know think go get got make made take took give gave put
let see saw look come say said tell told talk ask call keep try use find feel seem thing things stuff time day
night way place home house car tree ball box rock park water food game guy man woman boy girl kid kids person
dude bro sir buddy pal mom dad brother sister baby dog cat right left back front side top bottom big small little
good great new old same different long short high low fast slow hard easy happy sad mad angry funny scary real
fake sure maybe still yet already always never ever sometimes soon later today tonight tomorrow yesterday because
if than as while until before after since though wow omg bruh hell heck dummy dummies nothing something
everything anything someone anyone light might sight tight bright eight fright fellow hollow sign quite movie
cream ice sheep bunch play fun color music eat drink hand arm arms leg legs foot feet head face eye eyes ground
floor sky air wall door window road street city world planet hero villain power fly flying sword gun stick rope
chair bench table bed cake pizza candy cookie apple milk bread shark bird lake panic grass sand moon star start
couch player winner letter cooker sound
]]

local function setOf(words: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, word in words do
		set[word] = true
	end
	return table.freeze(set)
end

local splitMarks = { ",", ".", "!", "?", ";", ":" }
local whWords = setOf({ "what", "who", "where", "why", "how", "when", "which", "whose" })
local selfWords = setOf({ "me", "myself", "us" })
local weakPhrases = setOf({ "go", "come", "come on" })
local selfOrders: { [string]: string } = { Fight = "FightMe", Help = "HelpMe" }
local laughPatterns = { "^a?h[aeiou]h[aehiou]*$", "^lo[lo]*l$" }
local stemRules = {
	{ "ing", "" },
	{ "ing", "e" },
	{ "ing", "-" },
	{ "in", "" },
	{ "in", "e" },
	{ "in", "-" },
	{ "ied", "y" },
	{ "ies", "y" },
	{ "ed", "" },
	{ "ed", "e" },
	{ "ed", "-" },
	{ "es", "" },
	{ "s", "" },
	{ "ly", "" },
}

local function codesOf(names: { string }): { [string]: number }
	local codes: { [string]: number } = {}
	for code, name in names do
		codes[name] = code
	end
	return table.freeze(codes)
end

local orderCodes = codesOf(orders)
local socialCodes = codesOf(socials)
local questionCodes = codesOf(questions)
local lists: { [number]: { string } } = {
	[Kinds.Social] = socials,
	[Kinds.Question] = questions,
	[Kinds.Order] = orders,
}

local known: { [string]: { string } } = {}
local targets: { string } = {}
local deletions: { [string]: { string } } = {}
local intentRoot: Node = { Next = {} }
local flagRoot: Node = { Next = {} }
local separators: { [string]: string } = {}
local isMark: { [string]: boolean } = {}
local tokens: { string } = {}
local tokenCount = 0

local function readLines(text: string): { [string]: { string } }
	local result: { [string]: { string } } = {}
	for _, line in string.split(text, "\n") do
		local name, items = string.match(line, "^([^:]+): (.+)$")
		if name and items then
			local list = result[name] or {}
			result[name] = list
			for _, item in string.split(items, ", ") do
				table.insert(list, item)
			end
		end
	end
	return result
end

local function learn(word: string)
	local found = known[word]
	if found then
		assert(#found == 1 and found[1] == word, `"{word}" is rewritten before matching`)
		return
	end
	known[word] = table.freeze({ word })
	if #word >= fuzzyLength then
		table.insert(targets, word)
	end
end

local function newEntry(kind: number, code: number, selfCode: number, weak: boolean, fallback: number): Entry
	return table.freeze({ Kind = kind, Code = code, Self = selfCode, Weak = weak, Fallback = fallback })
end

local function insert(root: Node, phrase: string, entry: Entry)
	local words = string.split(phrase, " ")
	assert(#words <= maxPhraseWords, `"{phrase}" is too long`)
	local node = root
	for _, word in words do
		learn(word)
		local child = node.Next[word]
		if child == nil then
			child = { Next = {} }
			node.Next[word] = child
		end
		node = child
	end
	assert(node.Entry == nil, `"{phrase}" is listed twice`)
	node.Entry = entry
end

local function addNames(kind: number, names: { string }, text: string): { [string]: { string } }
	local phrases = readLines(text)
	for name in phrases do
		assert(table.find(names, name), `unknown name "{name}"`)
	end
	for code, name in names do
		local selfCode = if kind == Kinds.Order then table.find(names, selfOrders[name] or "") or 0 else 0
		for _, phrase in assert(phrases[name], name) do
			local weak = kind == Kinds.Order and weakPhrases[phrase] == true
			insert(intentRoot, phrase, newEntry(kind, code, selfCode, weak, 0))
		end
	end
	return phrases
end

local function addEach(root: Node, phrases: { string }, entry: Entry)
	for _, phrase in phrases do
		insert(root, phrase, entry)
	end
end

for target, keys in readLines(rewriteLines) do
	local words = table.freeze(string.split(target, " "))
	for _, key in keys do
		assert(known[key] == nil, `"{key}" is rewritten twice`)
		known[key] = words
	end
end

addNames(Kinds.Order, orders, orderLines)
addNames(Kinds.Question, questions, questionLines)
local socialPhrases = addNames(Kinds.Social, socials, socialLines)

local markers = readLines(markerLines)
addEach(intentRoot, markers.Split, newEntry(splitKind, 0, 0, false, 0))
addEach(intentRoot, splitMarks, newEntry(splitKind, 0, 0, false, 0))
addEach(intentRoot, markers.Negate, newEntry(negateKind, 0, 0, false, socialCodes.No))
addEach(intentRoot, markers.Neutral, newEntry(neutralKind, 0, 0, false, 0))

local flagPhrases = readLines(flagLines)
for flag, name in flagNames do
	addEach(flagRoot, assert(flagPhrases[name], name), newEntry(flag, 0, 0, false, 0))
end
addEach(flagRoot, socialPhrases.Insult, newEntry(rudeFlag, 0, 0, false, 0))
addEach(flagRoot, socialPhrases.Threat, newEntry(rudeFlag, 0, 0, false, 0))

for word in string.gmatch(fillerText, "%S+") do
	learn(word)
end

for _, word in targets do
	for index = 1, #word do
		local trimmed = string.sub(word, 1, index - 1) .. string.sub(word, index + 1)
		local list = deletions[trimmed]
		if list == nil then
			deletions[trimmed] = { word }
		elseif list[#list] ~= word then
			table.insert(list, word)
		end
	end
end

for byte = 0, 255 do
	local char = string.char(byte)
	if not string.find(char, "[%w%s]") then
		separators[char] = " "
	end
end
separators["'"] = ""
separators["&"] = " and "
for _, mark in splitMarks do
	separators[mark] = ` {mark} `
	isMark[mark] = true
end

local stopCode = orderCodes.Stop

local function undouble(base: string): string
	local length = #base
	if length >= 2 and string.byte(base, length) == string.byte(base, length - 1) then
		return string.sub(base, 1, length - 1)
	end
	return base
end

local function stem(word: string): { string }?
	local length = #word
	for _, rule in stemRules do
		local suffix = rule[1]
		local cut = length - #suffix
		if cut >= 2 and string.sub(word, cut + 1) == suffix then
			local base = string.sub(word, 1, cut)
			local found = known[if rule[2] == "-" then undouble(base) else base .. rule[2]]
			if found then
				return found
			end
		end
	end
	return nil
end

local function laugh(word: string): { string }?
	if #word < 4 then
		return nil
	end
	for _, pattern in laughPatterns do
		if string.find(word, pattern) then
			return known.haha
		end
	end
	return nil
end

local function nearlySame(word: string, candidate: string, canSwitch: boolean): boolean
	local length = #word
	if #candidate ~= length then
		return false
	end
	local at = 1
	while at <= length and string.byte(word, at) == string.byte(candidate, at) do
		at += 1
	end
	if canSwitch and string.sub(word, at + 1) == string.sub(candidate, at + 1) then
		return true
	end
	return string.byte(word, at) == string.byte(candidate, at + 1)
		and string.byte(word, at + 1) == string.byte(candidate, at)
		and string.sub(word, at + 2) == string.sub(candidate, at + 2)
end

local function closest(word: string, candidates: { string }?, canSwitch: boolean): { string }?
	if candidates == nil then
		return nil
	end
	for _, candidate in candidates do
		if nearlySame(word, candidate, canSwitch) then
			return known[candidate]
		end
	end
	return nil
end

local function fuzzy(word: string): { string }?
	local length = #word
	if length < fuzzyLength then
		return nil
	end
	local canSwitch = length > fuzzyLength
	local longer = if canSwitch then deletions[word] else nil
	if longer then
		return known[longer[1]]
	end
	local fallback: { string }? = nil
	for index = 1, length do
		local trimmed = string.sub(word, 1, index - 1) .. string.sub(word, index + 1)
		local found = if #trimmed >= fuzzyLength then known[trimmed] else nil
		if found then
			return found
		end
		if fallback == nil then
			fallback = closest(word, deletions[trimmed], canSwitch)
		end
	end
	return fallback
end

local function squeeze(word: string, pattern: string, replacement: string): string
	local result, count = string.gsub(word, pattern, replacement)
	while count > 0 do
		result, count = string.gsub(result, pattern, replacement)
	end
	return result
end

local function resolve(word: string): { string }?
	local found: { string }? = known[word]
	if found then
		return found
	end
	local fewer = squeeze(word, "(%a)%1%1", "%1%1")
	local fewest = squeeze(word, "(%a)%1", "%1")
	return known[fewer] or known[fewest] or laugh(fewest) or stem(fewer) or fuzzy(fewer)
end

local function push(word: string)
	tokenCount += 1
	tokens[tokenCount] = word
end

local function addWord(word: string)
	local resolved = resolve(word)
	if resolved == nil then
		push(word)
		return
	end
	for _, part in resolved do
		push(part)
	end
end

local function tokenize(text: string): number
	table.clear(tokens)
	tokenCount = 0
	local clipped = string.lower(string.sub(text, 1, maxLength))
	local straight = string.gsub(clipped, "\226\128[\152\153]", "")
	local spaced = string.gsub(straight, "[^%w%s]", separators)
	local words = 0
	for raw in string.gmatch(spaced, "%S+") do
		if isMark[raw] then
			push(raw)
		else
			words += 1
			addWord(raw)
		end
	end
	return words
end

local function longest(root: Node, start: number): (Entry?, number)
	local node: Node? = root.Next[tokens[start]]
	local best: Entry? = nil
	local bestLength = 0
	local index = start
	while node do
		if node.Entry then
			best = node.Entry
			bestLength = index - start + 1
		end
		index += 1
		local token = tokens[index]
		node = if token then node.Next[token] else nil
	end
	return best, bestLength
end

local function closeClause(state: State)
	local negate = state.Negate
	local order = if state.ClauseOrder ~= 0 then state.ClauseOrder else state.ClauseWeak
	local social = state.ClauseSocial
	if social == 0 and negate then
		social = negate.Fallback
	end
	if state.Order == 0 then
		state.Order = order
	end
	if state.Question == 0 then
		state.Question = state.ClauseQuestion
	end
	if state.Social == 0 then
		state.Social = social
	end
	state.ClauseOrder, state.ClauseWeak, state.ClauseQuestion, state.ClauseSocial = 0, 0, 0, 0
	state.Blocked, state.AtStart, state.Negate = false, true, nil
end

local function onOrder(state: State, entry: Entry, following: string?)
	if state.Blocked then
		return
	end
	local negated = state.Negate ~= nil
	state.Negate = nil
	local code = entry.Code
	if negated then
		code = stopCode
	elseif entry.Self ~= 0 and following and selfWords[following] then
		code = entry.Self
	end
	if entry.Weak and not negated then
		if state.ClauseWeak == 0 then
			state.ClauseWeak = code
		end
	elseif state.ClauseOrder == 0 then
		state.ClauseOrder = code
	end
end

local function onQuestion(state: State, entry: Entry, _following: string?)
	if state.ClauseQuestion == 0 then
		state.ClauseQuestion = entry.Code
	end
	state.Blocked = true
end

local function onSocial(state: State, entry: Entry, _following: string?)
	if state.ClauseSocial == 0 then
		state.ClauseSocial = entry.Code
	end
end

local function onSplit(state: State, _entry: Entry, _following: string?)
	closeClause(state)
end

local function onNegate(state: State, entry: Entry, _following: string?)
	state.Negate = entry
end

local function onNeutral(_state: State, _entry: Entry, _following: string?) end

local handlers: { [number]: Handler } = {
	[Kinds.Social] = onSocial,
	[Kinds.Question] = onQuestion,
	[Kinds.Order] = onOrder,
	[splitKind] = onSplit,
	[negateKind] = onNegate,
	[neutralKind] = onNeutral,
}

local function scanIntent(state: State)
	local index = 1
	while index <= tokenCount do
		if state.AtStart then
			state.AtStart = false
			state.Blocked = whWords[tokens[index]] == true
		end
		local entry, length = longest(intentRoot, index)
		if entry then
			handlers[entry.Kind](state, entry, tokens[index + length])
			index += length
		else
			index += 1
		end
	end
	closeClause(state)
end

local function scanFlags(flags: { boolean })
	local index = 1
	while index <= tokenCount do
		local entry, length = longest(flagRoot, index)
		if entry then
			flags[entry.Kind] = true
			index += length
		else
			index += 1
		end
	end
end

local function settle(state: State): (number, number)
	if state.Order ~= 0 then
		return Kinds.Order, state.Order
	elseif state.Question ~= 0 then
		return Kinds.Question, state.Question
	elseif state.Social ~= 0 then
		return Kinds.Social, state.Social
	end
	return Kinds.Unknown, 0
end

local function isWhole(value: any, low: number, high: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

local Talk = {
	MaxLength = maxLength,
	Kinds = Kinds,
	Orders = orders,
	Socials = socials,
	Questions = questions,
	Order = orderCodes,
	Social = socialCodes,
	Question = questionCodes,
}

function Talk.Parse(text: string): Intent
	local words = tokenize(if type(text) == "string" then text else "")
	local state: State = {
		Order = 0,
		Question = 0,
		Social = 0,
		ClauseOrder = 0,
		ClauseWeak = 0,
		ClauseQuestion = 0,
		ClauseSocial = 0,
		Blocked = false,
		AtStart = true,
		Flags = { false, false, false, false },
	}
	scanIntent(state)
	scanFlags(state.Flags)
	local kind, code = settle(state)
	return {
		Kind = kind,
		Code = code,
		Words = words,
		Polite = state.Flags[politeFlag],
		Group = state.Flags[groupFlag],
		Rude = state.Flags[rudeFlag],
	}
end

function Talk.Pack(intent: Intent): (number, number, number)
	local flags = math.min(intent.Words, 31)
		+ (if intent.Polite then 32 else 0)
		+ (if intent.Group then 64 else 0)
		+ (if intent.Rude then 128 else 0)
	return intent.Kind, intent.Code, flags
end

function Talk.Unpack(kind: any, code: any, flags: any): Intent?
	if not isWhole(kind, Kinds.Social, Kinds.Unknown) or not isWhole(flags, 0, 255) then
		return nil
	end
	local list = lists[kind]
	local validCode = if list then isWhole(code, 1, #list) else code == 0
	if not validCode then
		return nil
	end
	return {
		Kind = kind,
		Code = code,
		Words = flags % 32,
		Polite = bit32.btest(flags, 32),
		Group = bit32.btest(flags, 64),
		Rude = bit32.btest(flags, 128),
	}
end

function Talk.Name(intent: Intent): string
	local list = lists[intent.Kind]
	local name = if list then list[intent.Code] else nil
	return name or "Unknown"
end

return table.freeze(Talk)
