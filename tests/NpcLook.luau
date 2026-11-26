--!strict

local Names = require("../src/shared/Sandbox/Names")
local Faces = require("../src/client/Controllers/NpcController/Faces")
local Moods = require("../src/client/Controllers/NpcController/Moods")
local Summary = require("../src/client/Controllers/NpcController/Summary")

local seen = {}
for id = 1, Names.Count() do
	local name = Names.Get(id)
	assert(not seen[name], `Names repeat before the list runs out: {name}`)
	seen[name] = true
end
assert(Names.Get(7) == Names.Get(7), "A name is stable per id")
assert(Names.Get(7) == Names.Get(7 + Names.Count()), "Names cycle after the list")
local _, female = Names.Get(1)
assert(type(female) == "boolean", "Names report a voice set")

assert(Moods.Count() >= 25, "Every reference bubble trigger has a mood")
for _, mood in { "Calm", "Hurt", "Scared", "Fire", "Zombie", "Cold", "Angry", "Sad", "Party" } do
	local tone, voice = Moods.Line(mood)
	assert(Moods.Rgb(tone) ~= nil and Moods.Priority(voice) >= 1, `Mood {mood} maps to a tone and voice`)
end
assert(select(1, Moods.Line("Unknown")) == "Calm", "Unknown moods are calm")
assert(
	Moods.Priority("Hurt") == 6 and Moods.Priority("Chatter") == 1,
	"Voice priorities follow the reference"
)
assert(Moods.Cuts("Chatter", true, "Hurt"), "Pain cuts chatter")
assert(not Moods.Cuts("Hurt", true, "Chatter"), "Chatter never cuts pain")
assert(not Moods.Cuts("Scared", true, "Cry"), "Equal priority is dropped")
assert(Moods.Cuts("Hurt", false, "Chatter"), "Anything plays over silence")
assert(Moods.Duration("") == 2, "Emoji-only bubbles last 2 s")
assert(Moods.Duration("Ouch!") == 4, "Short lines last the base 4 s")
assert(Moods.Duration(string.rep("a", 200)) == 7, "Long lines cap at 7 s")
assert(math.abs(Moods.Pitch(1, 0.78, 1.25) - 1) < 1e-6, "Normal size has normal pitch")
assert(Moods.Pitch(4, 0.78, 1.25) == 0.78 and Moods.Pitch(0.1, 0.78, 1.25) == 1.25, "Pitch clamps by size")

local expression: Faces.Info = {
	Alive = true,
	Awake = true,
	Mode = "Idle",
	State = "",
	Pose = "",
	Line = "",
	Pain = 0,
	Blood = 100,
	Oxygen = 100,
	Hit = false,
	RightHit = false,
	Restrained = false,
	Zombie = false,
	Frozen = false,
	Burning = false,
	Shocked = false,
	Poison = false,
}
assert(Faces.Pick(expression) == "Calm", "A healthy idle face rests")
expression.Line = Faces.Line("GreetWarm", "Calm")
assert(Faces.Pick(expression) == "Warm", "Friendly greetings use a warm smile")
expression.Restrained = true
assert(Faces.Pick(expression) == "Wary", "Restraints suppress the social smile")
expression.Restrained, expression.Pose = false, "HandsUp"
assert(Faces.Pick(expression) == "Scared", "A greeting cannot override surrender")
expression.Pose, expression.State = "", "Drowning"
assert(Faces.Pick(expression) == "Gasp", "Drowning takes priority over chatter")
expression.State, expression.Line, expression.Pain = "", "", 15
assert(Faces.Pick(expression) == "Ache", "Mild pain shows at rest")
expression.Hit, expression.RightHit = true, true
local wince = Faces.Presets[Faces.Pick(expression)].Pose
assert(wince.RightEyeClosed > wince.LeftEyeClosed, "Right-side hits close the right eye first")
expression.Alive = false
assert(Faces.Pick(expression) == "Dead", "Death clears a transient wince")

local fine = Summary.Build("Doug", { Limbs = "......", Blood = 100, Alive = true, Awake = true }, {})
assert(fine.State == "Fine" and fine.Tone == "Good" and #fine.Injuries == 0, "A healthy dummy reads fine")
assert(fine.Pulse > 60 and fine.Pulse < 90 and fine.Systolic == 120, "Healthy vitals")
assert(fine.Parts.LeftHand == "Ok" and fine.Bones.LeftLeg == "Ok", "Healthy parts and bones")

local hurt = Summary.Build("Edna", {
	Limbs = ".hbbx.",
	Blood = 70,
	Alive = true,
	Awake = true,
	Burning = true,
}, { { Time = 1, Text = "Hit" } })
assert(hurt.State == "Dying", "A lost limb means dying")
assert(hurt.Limbs.LeftArm == "Broken" and hurt.Limbs.LeftLeg == "Severed", "Limb codes decode")
assert(hurt.Bones.RightArm == "Broken" and hurt.Bones.LeftLeg == "Gone", "Bones follow limbs")
assert(hurt.Parts.LeftFoot == "Gone" and hurt.Parts.UpperTorso == "Hurt", "Parts follow limbs")
assert(hurt.Parts.LeftLeg == "Gone" and hurt.Parts.Torso == "Hurt", "Limb regions are listed too")
assert(hurt.Injuries[1].Level == "Gone", "The worst injury comes first")
local grouped = false
for _, injury in hurt.Injuries do
	if injury.Kind == "Break" then
		grouped = injury.Count == 2 and injury.Text == "2 broken bones"
	end
end
assert(grouped, "Matching injuries are grouped with a count")
assert(table.find(hurt.Statuses, "Burning") ~= nil, "Statuses list burning")
assert(hurt.Shock == "Mild" and #hurt.Events == 1, "Shock level and events")

local dead = Summary.Build("Rex", { Alive = false, Blood = 10 }, {})
assert(dead.State == "Dead" and dead.Pulse == 0 and dead.Systolic == 0, "Dead has no pulse")
local frozen = Summary.Build("Ida", { Frozen = true, Alive = true }, {})
assert(frozen.State == "Frozen" and frozen.Pulse == 20, "Frozen bodies run at 20 bpm")
local zombie = Summary.Build("Gus", { Zombie = true }, {})
assert(zombie.State == "Zombie" and zombie.Tone == "Bad", "Zombies read as bad")
local out = Summary.Build("Lou", { Awake = false, Shocked = true }, {})
assert(out.State == "Out" and out.Shock == "Electric", "Unconscious and electrocuted")
