--!strict

local Accidents = require("../src/shared/Rescue/Accidents")
local Body = require("../src/shared/Sandbox/Body")

local function fail(message: string)
	error(`[defect] Rescue/Accidents.luau: {message}`, 0)
end

local function run(body: Body.State, case: Accidents.Case, seconds: number)
	for _ = 1, math.ceil(seconds / 0.25) do
		Accidents.Step(body, case, 0.25)
		Body.Step(body, 0.25, body.Clock + 0.25)
	end
end

local function stage(name: string, seed: number): (Body.State, Accidents.Case)
	local body = Body.New(seed)
	body.Severing = false
	local case = Accidents.Case(Accidents.ByName[name], "Left")
	Accidents.Stage(body, case, 0)
	return body, case
end

local function treat(body: Body.State, case: Accidents.Case, key: string, part: string?)
	local done = Body.Treat(body, key, part, body.Clock)
	if not done then
		fail(`{case.Kind.Name}: {key} should work`)
	end
	if not Accidents.Cure(case, key) then
		fail(`{case.Kind.Name}: {key} should count as a cure`)
	end
end

if #Accidents.Kinds < 12 then
	fail("at least twelve accident kinds")
end
for _, kind in Accidents.Kinds do
	if not kind.Comedy and not kind.Calm and kind.Spot ~= "Road" and next(kind.Cures) == nil then
		fail(`{kind.Name} needs a cure`)
	end
end
for roll = 0, 0.99, 0.05 do
	local picked = Accidents.Pick(roll, { Walk = true })
	if not picked or (picked.Spot ~= "Walk" and picked.Spot ~= "Any") then
		fail("pick respects the free spots")
	end
	local seated = Accidents.Pick(roll, { Bench = true })
	if not seated or (seated.Spot ~= "Bench" and seated.Spot ~= "Any") then
		fail("bench sitters get bench or anywhere accidents")
	end
end
if Accidents.Pick(0.5, {}) ~= nil then
	fail("no spots means no accident")
end

local trip, tripCase = stage("Trip", 11)
run(trip, tripCase, 3)
if not trip.Limbs.LeftLeg.Broken or Body.Trouble(trip) ~= 1 or Accidents.Fixed(trip, tripCase) then
	fail("a kerb trip breaks the leg")
end
treat(trip, tripCase, "Splint", "LeftLowerLeg")
run(trip, tripCase, 2)
if not Accidents.Fixed(trip, tripCase) then
	fail("a splint fixes the trip")
end

local choke, chokeCase = stage("Choke", 12)
run(choke, chokeCase, 5)
if not choke.Throat or not choke.Conscious or Accidents.Fixed(choke, chokeCase) then
	fail("choking starts conscious with a blocked throat")
end
treat(choke, chokeCase, "Medkit")
run(choke, chokeCase, 8)
if not Accidents.Fixed(choke, chokeCase) then
	fail("a medkit clears the throat")
end
local lost, lostCase = stage("Choke", 13)
run(lost, lostCase, 40)
if lost.Throat or not lost.HeartStopped or lost.Conscious then
	fail("untreated choking turns into an arrest")
end
if Body.CprBlock(lost) ~= nil then
	fail("the arrest after choking takes cpr")
end

local cardiac, cardiacCase = stage("Cardiac", 14)
run(cardiac, cardiacCase, 1)
if cardiac.Conscious or not cardiac.Alive then
	fail("a cardiac arrest drops the casualty")
end
run(cardiac, cardiacCase, 15)
if not cardiac.Alive then
	fail("an arrest gives time to help")
end
treat(cardiac, cardiacCase, "Defibrillator")
run(cardiac, cardiacCase, 30)
if not Accidents.Fixed(cardiac, cardiacCase) then
	fail("the defibrillator restarts the heart")
end
local late, lateCase = stage("Cardiac", 15)
run(late, lateCase, Accidents.HeartSpan + 2)
if late.Alive then
	fail("an untreated arrest dies on the timeline")
end

local faint, faintCase = stage("Faint", 16)
run(faint, faintCase, 1)
if faint.Conscious then
	fail("a faint knocks out")
end
run(faint, faintCase, 26)
if not Accidents.Fixed(faint, faintCase) then
	fail("a faint wears off")
end

local sting, stingCase = stage("Sting", 17)
run(sting, stingCase, 20)
if sting.Poison < 15 or Accidents.Fixed(sting, stingCase) or Accidents.Settled(sting, stingCase) then
	fail("an allergic sting swells")
end
treat(sting, stingCase, "Antidote")
run(sting, stingCase, 25)
if not Accidents.Fixed(sting, stingCase) then
	fail("an antidote settles the sting")
end
local swollen, swollenCase = stage("Sting", 18)
run(swollen, swollenCase, 70)
if swollen.Conscious then
	fail("an untreated allergy knocks out")
end

local tumble, tumbleCase = stage("Tumble", 19)
run(tumble, tumbleCase, 3)
if not tumble.Limbs.LeftArm.Broken then
	fail("a tumble breaks the arm")
end
treat(tumble, tumbleCase, "Splint", "LeftLowerArm")
run(tumble, tumbleCase, 3)
if not Accidents.Fixed(tumble, tumbleCase) then
	fail("a splint fixes the tumble")
end

local cut, cutCase = stage("Cut", 20)
if Body.Bleeding(cut) < 0.5 then
	fail("a cut bleeds")
end
treat(cut, cutCase, "Bandage", "LeftLowerArm")
run(cut, cutCase, 2)
if not Accidents.Fixed(cut, cutCase) then
	fail("a bandage fixes the cut")
end

local slip, slipCase = stage("Slip", 21)
run(slip, slipCase, 0.5)
if slip.Conscious or Body.Bleeding(slip) < 0.5 then
	fail("a slip knocks out and cuts")
end
treat(slip, slipCase, "Bandage", "LeftLowerArm")
run(slip, slipCase, 12)
if not Accidents.Fixed(slip, slipCase) then
	fail("a slip is fixed once bandaged and awake")
end

local scald, scaldCase = stage("Scald", 22)
if scald.Scald <= 0 or Accidents.Fixed(scald, scaldCase) then
	fail("a scald burns")
end
treat(scald, scaldCase, "BurnGel")
run(scald, scaldCase, 2)
if not Accidents.Fixed(scald, scaldCase) then
	fail("burn gel fixes the scald")
end
local cooled, cooledCase = stage("Scald", 23)
run(cooled, cooledCase, 40)
if Accidents.Fixed(cooled, cooledCase) or not Accidents.Settled(cooled, cooledCase) then
	fail("an untreated scald settles on its own without credit")
end

local shock, shockCase = stage("Shock", 24)
run(shock, shockCase, 1)
if not shock.HeartStopped then
	fail("a shock stops the heart")
end

local struck, struckCase = stage("Struck", 25)
run(struck, struckCase, 1)
if struck.Conscious then
	fail("a falling object knocks out")
end
treat(struck, struckCase, "Adrenaline")
run(struck, struckCase, 3)
if not Accidents.Fixed(struck, struckCase) then
	fail("adrenaline wakes the struck casualty")
end

local panic, panicCase = stage("Panic", 26)
run(panic, panicCase, 5)
if panic.Heart < 100 or Accidents.Fixed(panic, panicCase) then
	fail("a panic attack races the heart")
end
panicCase.Calmed = true
run(panic, panicCase, 1)
if not Accidents.Fixed(panic, panicCase) then
	fail("calm talk ends a panic attack")
end
local fainted, faintedCase = stage("Panic", 27)
run(fainted, faintedCase, Accidents.PanicFaint + 1)
if fainted.Conscious or Accidents.Settled(fainted, faintedCase) then
	fail("an unattended panic attack ends in a faint")
end
run(fainted, faintedCase, 12)
if not Accidents.Settled(fainted, faintedCase) then
	fail("the fainted panic casualty comes round")
end

local Triage = require("../src/shared/Rescue/Triage")
local hurtLeg = stage("Trip", 31)
local key, part = Triage.Next(hurtLeg, false)
if key ~= "Splint" or part ~= "LeftLowerLeg" then
	fail("crew splints a broken leg")
end
local bleeder = stage("Cut", 32)
key, part = Triage.Next(bleeder, false)
if key ~= "Bandage" or part ~= "LeftLowerArm" then
	fail("crew bandages a bleeding arm first")
end
local stopped = stage("Cardiac", 33)
key = Triage.Next(stopped, false)
if key ~= "Defibrillator" then
	fail("crew shocks a stopped heart")
end
local out = stage("Faint", 34)
run(out, Accidents.Case(Accidents.ByName.Faint, "Left"), 1)
if Triage.Next(out, false) ~= "Adrenaline" or Triage.Next(out, true) ~= nil then
	fail("crew doses an unconscious casualty once")
end
if Triage.Next(Body.New(35), false) ~= nil then
	fail("nothing to do for a healthy body")
end
