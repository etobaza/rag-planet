--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Types = require(script.Parent.Types)

type View = Types.View
type Cue = { Keys: { string }, Volume: number?, Shake: number?, Pitch: number? }

local Cues = {}

local function cue(keys: { string }, volume: number?, shake: number?, pitch: number?): Cue
	return { Keys = keys, Volume = volume, Shake = shake, Pitch = pitch }
end

local chew = cue({ "Animal/Chew", "Voice/ZombieChew", "Goo/Squish" }, 0.9, Animals.ChewShake)
local splash = cue({ "World/Splash" }, 1)

local entries: { [string]: { [string]: Cue } } = {
	Shark = {
		Hunt = cue({ "Animal/SharkLunge", "World/Splash" }, 0.8),
		Ram = cue({ "Animal/SharkBite", "Hit/ThudBig" }, 1, 0.2),
		Bite = cue({ "Animal/SharkBite", "Event/RexChomp" }, 1, 0.2),
		Snap = cue({ "Animal/SharkBite", "Event/RexChomp" }, 0.9, 0.15),
		Surface = cue({ "World/Splash" }, 0.5),
		Thrash = cue({ "Animal/SplashThrash", "World/Splash" }, 1, 0.1),
		Dive = cue({ "World/Splash" }, 0.7),
	},
	Croc = {
		Surface = cue({ "World/Splash" }, 0.4),
		Thrash = cue({ "Animal/SplashThrash", "World/Splash" }, 1, 0.1),
		Dive = cue({ "World/Splash" }, 0.7),
		Lunge = cue({ "Animal/CrocSnap", "Event/RexChomp" }, 1, 0.15),
		Roll = cue({ "World/Splash" }, 1, 0.1),
		PullDown = splash,
		Bask = cue({ "Animal/CrocHiss", "Element/Hiss" }, 0.5),
		Snap = cue({ "Animal/CrocSnap", "Event/RexChomp" }, 0.9, 0.12),
	},
	Bear = {
		Rear = cue({ "Animal/BearRoar" }, 1, 0.12),
		Rake = cue({ "Animal/Swipe", "Hit/Swing", "Animal/BearRoar" }, 0.8),
		Pounce = cue({ "Hit/ThudBig", "Body/ThudHeavy" }, 0.9, 0.12),
		Bite = cue({ "Animal/BearBite", "Event/RexChomp" }, 1, 0.15),
		Snap = cue({ "Animal/BearRoar" }, 0.9, 0.1),
		Stand = cue({ "Animal/BearSniff", "Animal/BearGrunt" }, 0.6),
		Beg = cue({ "Animal/BearGroan", "Animal/BearGrunt" }, 0.7),
		Stalk = cue({ "Animal/BearHuff", "Animal/BearGrunt" }, 0.5),
		Alert = cue({ "Animal/BearHuff", "Animal/BearGrunt" }, 0.5),
		Sniff = cue({ "Animal/BearSniff" }, 0.5),
	},
	Spider = {
		Notice = cue({ "Animal/SpiderHiss" }, 0.9),
		Lunge = cue({ "Animal/SpiderHiss" }, 1),
		Wrap = cue({ "Animal/SilkWrap", "Gadget/LassoCatch" }, 0.8),
		Haul = cue({ "Animal/SilkCreak", "Animal/SpiderHiss" }, 0.5),
		Drink = cue({ "Animal/Slurp", "Voice/ZombieChew" }, 0.5),
		Snap = cue({ "Animal/SpiderHiss" }, 0.9),
		Drum = cue({ "Animal/WebDrum", "Animal/SilkCreak" }, 0.6),
	},
	Snake = {
		Rise = cue({ "Animal/SnakeHiss", "Event/SnakeHiss" }, 1),
		Strike = cue({ "Animal/SnakeStrike", "Event/SnakeHiss" }, 1),
		Burst = cue({ "Blast/Splat", "Goo/Squish" }, 1, 0.3),
		Wrap = cue({ "Animal/SnakeHiss", "Event/SnakeHiss" }, 0.7),
		Sink = cue({ "Animal/SnakeHiss", "Event/SnakeHiss" }, 0.4, 0, 1.2),
	},
	Rex = {
		Roar = cue({ "Event/RexRoar" }, 1, 0.35),
		Spot = cue({ "Animal/RexGrowl", "Event/RexRoar" }, 0.6, 0.05, 1.2),
		Shake = cue({ "Event/RexChomp" }, 1, 0.3),
		Snap = cue({ "Event/RexChomp" }, 1, 0.25),
		Stalk = cue({ "Animal/RexGrowl", "Event/RexRoar" }, 0.5, 0, 1.2),
		Alert = cue({ "Animal/RexGrowl", "Event/RexRoar" }, 0.4, 0, 1.3),
	},
	Gorilla = {
		Beat = cue({ "Animal/GorillaRoar", "Animal/BearRoar" }, 0.8, 0.05, 1.15),
		Grab = cue({ "Animal/GorillaRoar", "Animal/GorillaBeat" }, 0.8),
		Swat = cue({ "Hit/Swing", "Hit/ThudBig" }, 1, 0.2),
		Rip = cue({ "Body/CrackLarge", "Hit/Crack" }, 1, 0.2),
		Throw = cue({ "Animal/GorillaRoar", "Animal/BearRoar" }, 0.9, 0.1),
		Snap = cue({ "Hit/ThudBig" }, 1, 0.2),
		Hurl = cue({ "Animal/GorillaGrunt", "Animal/GorillaRoar" }, 0.9, 0.05),
		Alert = cue({ "Animal/GorillaGrunt", "Animal/GorillaBeat" }, 0.5),
		Retreat = cue({ "Animal/GorillaWhimper", "Animal/GorillaGrunt" }, 0.6),
		Cower = cue({ "Animal/GorillaWhimper", "Animal/GorillaGrunt" }, 0.6),
		Sniff = cue({ "Animal/GorillaHoot", "Animal/GorillaGrunt" }, 0.4),
	},
	Bull = {
		Alert = cue({ "Animal/BullSnort", "Animal/BearRoar" }, 0.5, 0, 1.3),
		Bellow = cue({ "Animal/BullBellow", "Animal/BearRoar" }, 1, 0.08, 0.8),
		Charge = cue({ "Animal/BullSnort", "Animal/BearRoar" }, 0.8, 0.1, 1.3),
		Carry = cue({ "Hit/ThudBig", "Body/ThudHeavy" }, 1, 0.3),
		Skid = cue({ "Animal/Skid", "World/Gravel", "Body/Thud" }, 0.8, 0.08),
		Snap = cue({ "Hit/ThudBig" }, 1, 0.3),
	},
	Dog = {
		Bark = cue({ "Animal/DogBark" }, 1),
		Lunge = cue({ "Animal/DogBite", "Hit/Squish1" }, 0.9),
		Worry = cue({ "Animal/DogGrowl", "Animal/DogBark" }, 0.8, 0, 0.7),
		Snap = cue({ "Animal/DogBite", "Animal/DogBark" }, 0.9),
		Greet = cue({ "Animal/DogBark" }, 0.7),
		Petted = cue({ "Animal/DogWhine", "Animal/DogBark" }, 0.6),
		Happy = cue({ "Animal/DogBark" }, 0.6),
		Alert = cue({ "Animal/DogAlert", "Animal/DogBark" }, 0.4, 0, 1.15),
		Startle = cue({ "Animal/DogYelp", "Animal/DogBark" }, 0.7, 0, 1.3),
		Retreat = cue({ "Animal/DogYelp", "Animal/DogWhine" }, 0.6),
		Whine = cue({ "Animal/DogWhine", "Animal/DogBark" }, 0.6, 0, 1.4),
		Cower = cue({ "Animal/DogWhine", "Animal/DogBark" }, 0.5, 0, 1.4),
		Howl = cue({ "Animal/DogHowl", "Animal/DogWhine" }, 0.9),
		PlayBow = cue({ "Animal/DogBark" }, 0.6, 0, 1.2),
		Nudge = cue({ "Animal/DogWhine", "Animal/DogBark" }, 0.5, 0, 1.3),
		Beg = cue({ "Animal/DogWhine", "Animal/DogBark" }, 0.5, 0, 1.3),
	},
	Cat = {
		Arch = cue({ "Animal/CatHiss", "Element/Hiss" }, 0.8),
		Startle = cue({ "Animal/CatHiss", "Element/Hiss" }, 0.5, 0, 1.2),
		Nudge = cue({ "Animal/CatMeow" }, 0.6),
		Alert = cue({ "Animal/CatMeow" }, 0.35, 0, 1.2),
		Greet = cue({ "Animal/CatMeow" }, 0.7),
		Happy = cue({ "Animal/CatMeow" }, 0.6, 0, 1.1),
		Petted = cue({ "Animal/CatPurr", "Animal/CatMeow" }, 0.7),
		Away = cue({ "Animal/CatHiss", "Element/Hiss" }, 0.6),
	},
}

local function play(services: { [string]: any }, entry: Cue, at: Instance | Vector3, distance: number)
	local audio = services.AudioController
	if audio then
		for _, key in entry.Keys do
			if audio:Play(key, at, entry.Volume or 1, entry.Pitch or 1) then
				break
			end
		end
	end
	local shake = entry.Shake
	local sandbox = services.SandboxController
	if shake and shake > 0 and sandbox and distance < Animals.ShakeReach then
		sandbox:Shake(shake * (1 - distance / Animals.ShakeReach))
	end
end

local function rigKind(view: View): string
	local rig = view.Rig.Kind
	return if rig == "Dog" then "Dog" else rig
end

local function head(view: View): Instance
	local index = view.Rig.Index.Head or 1
	return view.Rig.Parts[index]
end

function Cues.Changed(services: { [string]: any }, view: View, distance: number)
	local list = entries[rigKind(view)]
	local entry = list and list[view.State]
	if entry and distance < 260 then
		play(services, entry, head(view), distance)
	end
end

local overlays: { [string]: { [string]: Cue } } = {
	Bear = { Growl = cue({ "Animal/BearGrowl", "Animal/BearRoar" }, 0.6, 0, 0.8) },
	Bull = { Snort = cue({ "Animal/BullSnort", "Animal/BearRoar" }, 0.6, 0, 1.4) },
	Croc = { Growl = cue({ "Animal/CrocHiss", "Element/Hiss" }, 0.6) },
	Dog = { Growl = cue({ "Animal/DogGrowl", "Animal/DogBark" }, 0.6, 0, 0.7) },
	Cat = { Growl = cue({ "Animal/CatHiss", "Element/Hiss" }, 0.6) },
	Gorilla = { Hop = cue({ "Animal/GorillaHoot", "Animal/GorillaGrunt" }, 0.5) },
	Rex = { Growl = cue({ "Animal/RexGrowl", "Event/RexRoar" }, 0.5, 0.03, 1.2) },
}

function Cues.Overlay(services: { [string]: any }, view: View, name: string, distance: number)
	local list = overlays[view.Rig.Kind]
	local entry = list and list[name]
	if entry and distance < 260 then
		play(services, entry, head(view), distance)
	end
end

function Cues.Sound(
	services: { [string]: any },
	keys: { string },
	at: Instance | Vector3,
	volume: number,
	distance: number,
	shake: number?
)
	if distance < 260 then
		play(services, cue(keys, volume, shake), at, distance)
	end
end

local function crossed(before: number, after: number, every: number, offset: number): boolean
	if after < offset then
		return false
	end
	return math.floor((after - offset) / every)
			~= math.floor((math.max(before, offset - 1e-3) - offset) / every)
		or (before < offset and after >= offset)
end

local function dust(services: { [string]: any }, at: Vector3, amount: number)
	local fx = services.FxController
	if fx then
		fx:Play(Wire.Dust, at, Vector3.yAxis, amount)
	end
end

local function periodic(
	services: { [string]: any },
	view: View,
	before: number,
	after: number,
	distance: number
)
	local kind = rigKind(view)
	local state = view.State
	local meal = view.Spec.Meal
	local at = head(view)
	if meal and (state == "Meal" or (kind == "Shark" and state == "Bite")) then
		if crossed(before, after, meal.Every, meal.Every * 0.5) then
			play(services, chew, at, distance)
		end
	elseif kind == "Croc" and state == "Tug" and crossed(before, after, 0.9, 0.8) then
		play(services, splash, at, distance)
	elseif kind == "Gorilla" and state == "Beat" and crossed(before, after, 0.39, 0.1) then
		Cues.Sound(services, { "Animal/GorillaBeat" }, at, 0.9, distance, 0.05)
	elseif kind == "Gorilla" and state == "Pound" and crossed(before, after, 10, 1.6) then
		Cues.Sound(services, { "Event/GroundPound", "Hit/ThudBig" }, at, 1, distance, 0.35)
		dust(services, view.Root.Position, 10)
	elseif kind == "Gorilla" and state == "Slam" and crossed(before, after, 0.55, 0.3) then
		Cues.Sound(services, { "Hit/ThudBig", "Body/ThudHeavy" }, at, 1, distance, 0.25)
	elseif kind == "Bull" and state == "Paw" and crossed(before, after, 0.45, 0.2) then
		Cues.Sound(services, { "Animal/Hoof", "World/Gravel", "Body/Thud" }, at, 0.6, distance)
	elseif kind == "Snake" and state == "Squeeze" and crossed(before, after, 0.72, 0.72) then
		Cues.Sound(services, { "Body/CrackLarge", "Hit/Crack" }, at, 1, distance, 0.08)
	elseif kind == "Snake" and state == "Swallow" and crossed(before, after, 0.7, 0.2) then
		Cues.Sound(services, { "Animal/Gulp", "Voice/ZombieChew" }, at, 0.8, distance)
	elseif kind == "Dog" and state == "Bark" and crossed(before, after, 0.4, 0.4) then
		Cues.Sound(services, { "Animal/DogBark" }, at, 1, distance)
	elseif
		kind == "Spider"
		and (state == "Run" or state == "Descend")
		and crossed(before, after, 0.22, 0)
	then
		Cues.Sound(services, { "Animal/Skitter", "Gadget/Click" }, at, 0.25, distance)
	end
end

local function steps(services: { [string]: any }, view: View, before: number, distance: number)
	local kind = rigKind(view)
	if view.Speed < 2 then
		return
	end
	local after = view.Phase
	local half = (before < 0.5 and after >= 0.5) or after < before
	if not half then
		return
	end
	if kind == "Rex" then
		Cues.Sound(services, { "Event/RexStep" }, view.Root.Position, 1, distance, 0.16)
		dust(services, view.Root.Position, 6)
	elseif kind == "Bull" and view.State == "Charge" then
		Cues.Sound(services, { "Animal/Hoof", "Body/Thud" }, view.Root.Position, 0.7, distance, 0.04)
		dust(services, view.Root.Position, 3)
	elseif kind == "Bear" and view.State == "Charge" then
		Cues.Sound(services, { "Body/Thud" }, view.Root.Position, 0.5, distance, 0.03)
	end
end

function Cues.Tick(services: { [string]: any }, view: View, before: number, phase: number, distance: number)
	periodic(services, view, before, view.Elapsed, distance)
	steps(services, view, phase, distance)
end

return Cues
