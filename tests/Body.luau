--!strict

local Body = require("../src/shared/Sandbox/Body")

local function run(state: Body.State, seconds: number)
	local clock = state.Clock
	for _ = 1, math.ceil(seconds / 0.25) do
		clock += 0.25
		Body.Step(state, 0.25, clock)
	end
end

local fresh = Body.New(7)
assert(fresh.Blood == 100 and fresh.Oxygen == 99 and fresh.Heart == 72, "fresh vitals")
assert(Body.Gait(fresh) == "Walk" and Body.Standing(fresh), "fresh body walks")
assert(Body.Headline(fresh) == "Fine" and Body.Note(fresh) == "", "fresh headline")
run(fresh, 30)
assert(fresh.Alive and fresh.Blood == 100, "healthy body stays alive")

local brain = Body.New(1)
local shot = Body.Hit(brain, "Head", Body.Bullet, 30, 0, { X = 0, Y = 0.3, Z = -1, DX = 0, DY = 0, DZ = 1 })
assert(shot.Killed and brain.Cause == "Brain" and brain.Final, "brain shot is a final death")
assert(not Body.Revivable(brain), "brain death is never revivable")
assert(not Body.Revive(brain, 0, true) and not brain.Alive, "full revive respects final death")

local heart = Body.New(2)
Body.Hit(heart, "UpperTorso", Body.Bullet, 30, 0, { X = -0.22, Y = 0.15, Z = -1, DX = 0, DY = 0, DZ = 1 })
assert(heart.HeartStopped and heart.HeartTorn, "heart shot stops and tears the heart")
assert(Body.Headline(heart) ~= "Fine", "heart shot shows a headline")
run(heart, 40)
assert(not heart.Alive and heart.Cause ~= "", "a stopped heart dies within 40 s")
assert(Body.CprBlock(heart) ~= nil, "torn heart blocks cpr")
Body.Treat(heart, "StitchKit", "UpperTorso", heart.Clock)
assert(not heart.HeartTorn, "stitching closed wounds repairs the heart")

local cardiac = Body.New(3)
cardiac.HeartStopped, cardiac.HeartSpan = true, 20
run(cardiac, 25)
assert(not cardiac.Alive and cardiac.Cause == "Cardiac", "stopped heart is cardiac arrest")
assert(Body.Revivable(cardiac), "fresh cardiac corpse is revivable")
assert(Body.Treat(cardiac, "Defibrillator", nil, cardiac.Clock), "defib restarts a revivable corpse")
assert(cardiac.Alive and cardiac.Heart == 72 and cardiac.Oxygen >= 30, "restart vitals")
assert(not cardiac.Conscious and cardiac.Weak == 90, "revived bodies wake later and stay weak")
run(cardiac, 6)
assert(cardiac.Conscious, "revived body wakes after 5 s")

local late = Body.New(4)
Body.Die(late, "Cardiac")
run(late, 61)
assert(not Body.Revivable(late), "revive window is 60 s")
local pumped = Body.New(5)
Body.Die(pumped, "Cardiac")
pumped.Pumping = true
run(pumped, 100)
assert(Body.Revivable(pumped), "cpr slows the death clock to 25%")

local arm = Body.New(6)
local chop = Body.Hit(arm, "LeftUpperArm", Body.Sharp, 40, 0)
assert(chop.Severed and chop.Severs[1] == "LeftUpperArm", "a 40 cut severs an arm")
assert(arm.Limbs.LeftArm.Severed and Body.Gait(arm) == "Hunch", "lost arm hunches")
assert(Body.Bleeding(arm) >= 4, "arm stump bleeds 4-5/s")
assert(Body.Treat(arm, "Prosthetic", "LeftUpperArm", 0), "prosthetic fits a stump")
assert(Body.Use(arm, "LeftArm") == 0.6, "prosthetic arm gives 60% use")
assert(Body.Gait(arm) == "Walk", "prosthetic arm stops the hunch")
local limp = Body.New(6)
Body.Hit(limp, "LeftLowerLeg", Body.Blunt, 60, 0)
assert(limp.Limbs.LeftLeg.Broken, "a heavy blow breaks the shin")
assert(Body.Treat(limp, "Prosthetic", "LeftLowerLeg", 1), "a robot limb mends a broken leg")
assert(not limp.Limbs.LeftLeg.Broken and Body.Use(limp, "LeftLeg") > 0.5, "the mended leg works")
assert(Body.Hit(limp, "LeftLowerLeg", Body.Blunt, 60, 2).Broke, "a mended leg can break again")
assert(not Body.Treat(Body.New(3), "Prosthetic", "LeftLowerLeg", 0), "a sound limb takes no robot limb")
local light = Body.New(8)
local nick = Body.Hit(light, "LeftUpperArm", Body.Sharp, 10, 0)
assert(not nick.Severed and nick.Wounded, "a weak cut wounds without severing")

local whole = Body.New(6)
whole.Severing = false
local blunted = Body.Hit(whole, "LeftUpperArm", Body.Sharp, 40, 0)
assert(
	not blunted.Severed and blunted.Wounded and not whole.Limbs.LeftArm.Severed,
	"no severing keeps the arm"
)
assert(Body.Bleeding(whole) >= 1.5, "a blocked sever leaves a deep cut")
assert(Body.Hit(whole, "Head", Body.Sharp, 40, 0, { Y = -0.6 }).Killed, "a neck cut still kills")
assert(not whole.Limbs.Head.Severed and whole.Cause == "HeadWound", "the head stays on")
local intact = Body.New(4)
intact.Severing = false
Body.Hit(intact, "LowerTorso", Body.Sharp, 900, 0, { Clean = true })
assert(not intact.Limbs.LeftLeg.Severed and intact.Cause ~= "Halved", "no severing never halves")

local function undying(seed: number): Body.State
	local state = Body.New(seed)
	state.Immortal = true
	return state
end
local headshot = undying(27)
local brainShot =
	Body.Hit(headshot, "Head", Body.Bullet, 55, 0, { X = 0, Y = 0.3, Z = -1, DX = 0, DY = 0, DZ = 1 })
assert(
	not brainShot.Killed and not brainShot.Burst and not headshot.Limbs.Head.Severed,
	"can't die keeps the head"
)
assert(headshot.Alive and not headshot.Conscious, "a can't-die brain shot knocks out")
local beheaded = undying(9)
assert(not Body.Hit(beheaded, "Head", Body.Sharp, 40, 0, { Y = -0.6 }).Severed, "can't die blocks beheading")
local halved = undying(4)
Body.Hit(halved, "LowerTorso", Body.Sharp, 900, 0, { Clean = true })
assert(halved.Alive and not halved.Limbs.LeftLeg.Severed, "can't die is never halved")
local bombed = undying(14)
local bomb = Body.Hit(bombed, "UpperTorso", Body.Blast, 120, 0)
assert(bombed.Alive and not bomb.Gibbed and not bombed.Limbs.Head.Severed, "can't die is never gibbed")
assert(not Body.Hit(undying(113), "Head", Body.Blunt, 70, 0).Killed, "can't die survives a skull crush")
assert(not Body.Hit(undying(35), "UpperTorso", Body.Crush, 200, 0).Gibbed, "can't die is never crushed flat")
local iced = undying(20)
for step = 1, 4 do
	Body.Hit(iced, "UpperTorso", Body.Cold, 25, step)
end
run(iced, 0.25)
assert(not Body.Hit(iced, "LeftUpperArm", Body.Blunt, 16, iced.Clock).Shattered, "can't die never shatters")
local lingering = undying(36)
Body.Hit(lingering, "LeftUpperArm", Body.Sharp, 40, 0)
Body.Hit(lingering, "UpperTorso", Body.Fire, 30, 0)
Body.Hit(lingering, "UpperTorso", Body.Acid, 100, 0)
for _ = 1, 60 do
	Body.Hit(lingering, "Head", Body.Drown, 1, lingering.Clock)
	run(lingering, 0.5)
end
assert(
	lingering.Alive and lingering.Limbs.LeftArm.Severed,
	"can't die outlasts bleeding, fire, acid and water"
)
for cause in Body.Finals do
	Body.Die(lingering, cause)
end
assert(lingering.Alive and not lingering.Final, "can't die blocks every final cause")

local neck = Body.New(9)
assert(
	not Body.Hit(neck, "Head", Body.Sharp, 40, 0, { Y = 0.5 }).Severed,
	"head cut above the neck line stays on"
)
assert(Body.Hit(neck, "Head", Body.Sharp, 40, 0, { Y = -0.6 }).Killed, "neck cut beheads")
assert(neck.Cause == "HeadOff" and neck.Final, "beheading is final")
assert(not Body.Revive(neck, 0, true) and neck.Limbs.Head.Severed, "full revive cannot wake a headless body")
Body.StartInfection(neck)
run(neck, 10)
assert(not neck.Alive and not Body.CanRise(neck), "infection cannot wake a headless body")

local recovery = Body.New(42)
Body.Hit(recovery, "LeftFoot", Body.Tear, 1, 0)
Body.Die(recovery, "Fall")
assert(Body.Revive(recovery, 1, true), "full revive restores a recoverable corpse")
assert(
	Body.CanRise(recovery) and not recovery.Limbs.LeftLeg.Severed and #recovery.Wounds == 0,
	"full recovery"
)

local legs = Body.New(10)
Body.Hit(legs, "LeftUpperLeg", Body.Sharp, 40, 0)
Body.Hit(legs, "RightUpperLeg", Body.Sharp, 40, 0)
assert(Body.Gait(legs) == "Crawl" and not Body.Standing(legs), "legless bodies crawl")
Body.Hit(legs, "LeftUpperArm", Body.Sharp, 40, 0)
Body.Hit(legs, "RightUpperArm", Body.Sharp, 40, 0)
assert(Body.Gait(legs) == "Worm", "no limbs worms")

local bone = Body.New(11)
local first = Body.Hit(bone, "LeftLowerLeg", Body.Blunt, 22, 0)
assert(first.Knocked and first.Down >= 2.5, "blunt 20+ knocks down 2.5 s")
local second = Body.Hit(bone, "LeftLowerLeg", Body.Blunt, 22, 0)
assert(second.Broke and bone.Limbs.LeftLeg.Broken, "shin breaks at 34 bone damage")
assert(Body.Use(bone, "LeftLeg") == 0 and Body.Gait(bone) == "Hop", "broken leg is unusable")
assert(Body.Treat(bone, "Splint", "LeftLowerLeg", 0), "splint sets the break")
assert(Body.Use(bone, "LeftLeg") <= 0.45 and Body.Gait(bone) == "Limp", "splinted leg limps at 45%")

local skull = Body.New(12)
Body.Hit(skull, "Head", Body.Blunt, 20, 0)
local ko = Body.Hit(skull, "Head", Body.Blunt, 20, 0)
assert(ko.Knocked and skull.Daze > 6, "head blows over 24 knock out")
run(skull, 0.5)
assert(not skull.Conscious, "knocked out bodies are out cold")
local heavy = Body.Hit(Body.New(13), "Head", Body.Blunt, 55, 0)
assert(not heavy.Burst and not heavy.Killed, "blunt never bursts a head and 55 is under the crush power")
local crushed = Body.New(113)
local crush = Body.Hit(crushed, "Head", Body.Blunt, 70, 0)
assert(crush.Killed and not crush.Burst and crushed.Final, "blunt 70+ crushes the skull for good")
local worn = Body.New(114)
for _ = 1, 4 do
	Body.Hit(worn, "Head", Body.Blunt, 22, 0)
end
assert(worn.Alive, "88 skull damage is survivable")
Body.Hit(worn, "Head", Body.Blunt, 22, 0)
assert(not worn.Alive, "110 accumulated skull damage kills")
local jabbed = Body.New(115)
Body.Hit(jabbed, "Head", Body.Blunt, 9, 0)
assert(not Body.Hit(jabbed, "Head", Body.Blunt, 9, 0).Knocked, "18 head damage does not knock out")
assert(Body.Hit(jabbed, "Head", Body.Blunt, 9, 0).Knocked, "24+ head damage knocks out")
assert(jabbed.HeadBlows == 0, "a knock-out resets the head damage")
assert(Body.Hit(Body.New(116), "Head", Body.Bullet, 55, 0).Burst, "piercing 50+ through the head bursts it")
assert(not Body.Hit(Body.New(117), "Head", Body.Bullet, 45, 0).Burst, "piercing under 50 leaves the head on")

local blast = Body.New(14)
local boom = Body.Hit(blast, "UpperTorso", Body.Blast, 120, 0)
assert(boom.Gibbed and boom.Killed and blast.Final, "blast 110+ gibs")
local small = Body.Hit(Body.New(15), "LeftUpperArm", Body.Blast, 30, 0)
assert(small.Severed and small.Deafened and small.Knocked, "blast tears off a limb whose sever cost it beats")

local fall = Body.New(16)
assert(not Body.Hit(fall, "UpperTorso", Body.Fall, 40, 0).Knocked, "falls under 49 do nothing")
assert(Body.Hit(fall, "UpperTorso", Body.Fall, 55, 0).Knocked, "falls of 49+ knock down")
assert(Body.Hit(Body.New(17), "UpperTorso", Body.Fall, 140, 0).Killed, "falls of 130+ kill")

local burn = Body.New(18)
Body.Hit(burn, "UpperTorso", Body.Fire, 30, 0)
assert(burn.Burning == 14, "fire lasts 14 s")
run(burn, 5)
assert(burn.Burn > 30 and burn.Pain > 20, "fire burns and hurts")
Body.Hit(burn, "UpperTorso", Body.Water, 10, burn.Clock)
assert(burn.Burning == 0, "water puts out fire")
local wet = Body.New(19)
Body.Hit(wet, "UpperTorso", Body.Water, 10, 0)
Body.Hit(wet, "UpperTorso", Body.Fire, 30, 0)
assert(wet.Burning == 0, "wet bodies cannot ignite")

local cold = Body.New(20)
for step = 1, 4 do
	Body.Hit(cold, "UpperTorso", Body.Cold, 25, step)
end
run(cold, 0.25)
assert(cold.Frozen > 0 and not cold.Conscious and cold.Heart == 20, "100 frost freezes solid")
assert(Body.Hit(cold, "LeftUpperArm", Body.Blunt, 16, cold.Clock).Shattered, "frozen bodies shatter")
assert(cold.Cause == "Shattered" and not Body.Revivable(cold), "shattered is final")

local drown = Body.New(21)
for _ = 1, 60 do
	Body.Hit(drown, "Head", Body.Drown, 1, drown.Clock)
	run(drown, 0.5)
	if not drown.Alive then
		break
	end
end
assert(not drown.Alive and drown.Cause == "Drowned", "submerged bodies drown")

local zombie = Body.New(22)
Body.Hit(zombie, "LeftHand", Body.Infect, 1, 0)
assert(zombie.Infection == 6, "infection turns in 6 s")
run(zombie, 6.5)
assert(not zombie.Alive, "infected bodies die first")
run(zombie, 2.5)
assert(zombie.Alive and zombie.Zombie and zombie.Conscious, "and rise as zombies 2 s later")
assert(not Body.Treat(zombie, "Medkit", nil, zombie.Clock), "zombies are immune to treatment")

local medic = Body.New(23)
Body.Hit(medic, "RightUpperLeg", Body.Bullet, 40, 0, { X = -0.45, Y = 0.25, Z = -1, DX = 0, DY = 0, DZ = 1 })
assert(Body.Bleeding(medic) > 5, "femoral hit bleeds fast")
assert(Body.Note(medic) == "BleedingFast", "fast bleed note")
assert(Body.Treat(medic, "Bandage", "RightUpperLeg", 0), "bandage helps")
assert(Body.Bleeding(medic) < 5, "bandage slows vessel bleeding")
assert(Body.Treat(medic, "StitchKit", "RightUpperLeg", 0), "stitch kit closes wounds")
assert(Body.Bleeding(medic) < 0.5, "stitches leave 3%")
medic.Blood = 70
assert(Body.Treat(medic, "BloodBag", nil, 0), "blood bag accepted below 98")
run(medic, 3)
assert(medic.Blood > 90, "blood bag flows at 10/s")
medic.Blood = 99
assert(not Body.Treat(medic, "BloodBag", nil, 0), "blood bag refuses at 98+")

local rush = Body.New(24)
assert(Body.Treat(rush, "Adrenaline", nil, 0), "adrenaline works")
assert(rush.Adrenaline == 20, "rush lasts 20 s")
run(rush, 20.5)
assert(rush.Comedown > 0 and Body.Use(rush, "LeftArm") <= 0.85, "comedown weakens limbs")
local _, line = Body.Treat(rush, "Adrenaline", nil, rush.Clock)
local _, third = Body.Treat(rush, "Adrenaline", nil, rush.Clock)
assert(line == "Overdose" or third == "Overdose", "repeat doses overdose")

local mend = Body.New(25)
Body.Hit(mend, "UpperTorso", Body.Bullet, 30, 0)
mend.Down = 5
assert(Body.Treat(mend, "MedicineDart", nil, 0), "medicine dart mends")
run(mend, 6.5)
assert(Body.Bleeding(mend) == 0 and mend.Down == 0, "dart ends in a full patch-up and gets them up")

local seeded1, seeded2 = Body.New(99), Body.New(99)
Body.Hit(seeded1, "UpperTorso", Body.Bullet, 30, 0)
Body.Hit(seeded2, "UpperTorso", Body.Bullet, 30, 0)
assert(Body.Bleeding(seeded1) == Body.Bleeding(seeded2), "same seed gives the same wounds")

local capped = Body.New(26)
for index = 1, 80 do
	Body.Hit(capped, "LeftLowerArm", Body.Bullet, 5, index)
end
assert(#capped.Wounds <= 48, "at most 48 wounds")

local report = Body.Report(medic)
assert(#report > 0, "injury report lists wounds")
assert(Body.Trouble(Body.New(28)) == 0 and Body.Trouble(cardiac) >= 0, "trouble levels")

local started = os.clock()
local bench = Body.New(30)
for index = 1, 2000 do
	Body.Hit(bench, "UpperTorso", Body.Bullet, 5, index, { X = 0.1, Y = 0.1, Z = -1, DX = 0, DY = 0, DZ = 1 })
	Body.Step(bench, 0.1, index)
	if not bench.Alive then
		bench = Body.New(index)
	end
end
assert(os.clock() - started < 0.5, "2,000 hits and steps run in under 0.5 s")
