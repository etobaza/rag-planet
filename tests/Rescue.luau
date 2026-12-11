--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.Vector2 = roblox.Vector2
env.CFrame = roblox.CFrame
env.Color3 = roblox.Color3

local Bearing = require("../src/shared/Rescue/Bearing")
local Config = require("../src/shared/Config/Rescue")
local Dispatch = require("../src/shared/Rescue/Dispatch")
local Kit = require("../src/shared/Rescue/Kit")
local Pacing = require("../src/shared/Rescue/Pacing")
local Triage = require("../src/shared/Rescue/Triage")

local function fail(message: string)
	error(`[defect] Rescue: {message}`, 0)
end

local tune = Config.Pacing
local calm = { Enabled = true, Walking = true, Cruising = false, Wanted = false, Fought = -1000, Speed = 8 }
local walker = Pacing.New(0)
local now = tune.First + tune.Calm
if Pacing.Due(walker, calm, tune.First - 1, 0, 0) then
	fail("no accident before the first delay")
end
walker.Calm = 0
if not Pacing.Due(walker, calm, now, 0, 0) then
	fail("a calm walker past the first delay gets an accident on a low roll")
end
if Pacing.Due(walker, calm, now + 0.1, 0, 0) then
	fail("rolls are spaced")
end
walker.Roll = 0
if Pacing.Due(walker, calm, now, 0, tune.Odds + 0.01) then
	fail("a high roll gives nothing")
end
walker.Roll = 0
if Pacing.Due(walker, calm, now, tune.Global, 0) then
	fail("the global cap holds")
end
for _, field in { "Cruising", "Wanted" } do
	local sense = table.clone(calm)
	sense[field] = true
	local fresh = Pacing.New(-1000)
	fresh.Calm = -1000
	if Pacing.Due(fresh, sense :: any, 0, 0, 0) then
		fail(`never while {field}`)
	end
	if fresh.Calm ~= 0 then
		fail(`{field} resets the calm clock`)
	end
end
local fighter = table.clone(calm)
fighter.Fought = -1
local fought = Pacing.New(-1000)
fought.Calm = -1000
if Pacing.Due(fought, fighter, 0, 0, 0) then
	fail("never right after a fight")
end
local disabled = table.clone(calm)
disabled.Enabled = false
local off = Pacing.New(-1000)
off.Calm = -1000
if Pacing.Due(off, disabled, 0, 0, 0) then
	fail("the setting turns accidents off")
end
Pacing.Fired(walker, 100, 0.5)
if math.abs(walker.Next - (100 + (tune.Gap[1] + tune.Gap[2]) / 2)) > 1e-6 then
	fail("the per-player gap follows the roll")
end

local function patient(trouble: number, heart: boolean, conscious: boolean, oxygen: number): Triage.Patient
	return {
		Model = trouble,
		Trouble = trouble,
		Heart = heart,
		Conscious = conscious,
		Oxygen = oxygen,
		Blood = 100,
	}
end
local leg = patient(1, false, true, 99)
local arrest = patient(1, true, false, 60)
local dead = patient(2, false, false, 0)
local fine = patient(0, false, true, 99)
local ranked = Triage.Order({ leg, fine, arrest, dead })
if #ranked ~= 3 or ranked[1] ~= dead or ranked[2] ~= arrest or ranked[3] ~= leg then
	fail("triage ranks the worst first and drops the fine")
end
local fleet = Config.Dispatch
if Triage.Fleet(1, 0, 0, 0) ~= 1 or Triage.Fleet(2, 0, 0, 0) ~= 1 then
	fail("one ambulance carries two patients")
end
if Triage.Fleet(fleet.Pileup, 0, 0, 0) ~= 2 then
	fail("a pile-up sends a second ambulance")
end
if Triage.Fleet(9, 0, fleet.PerPlayer, 0) ~= 0 or Triage.Fleet(9, 0, 0, fleet.Global) ~= 0 then
	fail("ambulance caps hold")
end
if Triage.Fleet(3, 1, 0, 1) ~= 1 then
	fail("ambulances already sent count")
end
local groups = Triage.Group({ Vector3.new(0, 0, 0), Vector3.new(10, 0, 0), Vector3.new(200, 0, 0) }, 30)
if #groups ~= 2 or #groups[1] ~= 2 then
	fail("casualties close together form one scene")
end

local facts = Dispatch.Facts()
facts.Waiting = 1
local state: Dispatch.State = "Drive"
state = Dispatch.Next(state, facts)
if state ~= "Drive" then
	fail("keep driving until arrival")
end
facts.Hot = true
state = Dispatch.Next(state, facts)
if state ~= "Hold" then
	fail("hold back from a hot scene")
end
facts.Hot = false
facts.Arrived = true
state = Dispatch.Next(Dispatch.Next(state, facts), facts)
if state ~= "Work" then
	fail("work once arrived and safe")
end
facts.Hot = true
state = Dispatch.Next(state, facts)
if state ~= "Cover" then
	fail("take cover under fire")
end
facts.Hot = false
facts.Waiting = 0
facts.Aboard = 1
state = Dispatch.Next(Dispatch.Next(state, facts), facts)
if state ~= "Leave" then
	fail("leave once nobody waits")
end
facts.Docked = true
state = Dispatch.Next(state, facts)
if state ~= "Unload" then
	fail("unload at the hospital")
end
facts.Aboard = 0
state = Dispatch.Next(state, facts)
if state ~= "Leave" then
	fail("drive off after unloading")
end
state = Dispatch.Next(state, facts)
if state ~= "Leave" then
	fail("an empty ambulance at the hospital keeps leaving")
end
facts.Gone = true
state = Dispatch.Next(state, facts)
if state ~= "Done" then
	fail("done once out of reach")
end
local stolen = Dispatch.Facts()
stolen.Stolen, stolen.Waiting = true, 1
if Dispatch.Next("Drive", stolen) ~= "Foot" then
	fail("crew carries on on foot when the ambulance is stolen")
end
stolen.Waiting = 0
if Dispatch.Next("Foot", stolen) ~= "Done" then
	fail("foot crew finishes when the scene is clear")
end
local far = Dispatch.Facts()
far.Gone, far.Aboard = true, 1
if Dispatch.Next("Leave", far) ~= "Done" then
	fail("an ambulance out of reach is done")
end
local expired = Dispatch.Facts()
expired.Expired, expired.Waiting = true, 2
if Dispatch.Next("Work", expired) ~= "Done" then
	fail("lifetime caps every dispatch")
end

local cot, van = Kit[Config.Gear.Stretcher], Kit[Config.Vehicle]
local head, hips, top, foot = cot.Head, cot.Hips, cot.GripHead, cot.GripFoot
if not head or not hips or not top or not foot or head.Z >= hips.Z or top.Z >= 0 or foot.Z <= 0 then
	fail("the stretcher lies head toward -Z with a grip at each end")
end
if not van.Doors or #van.Doors < 2 then
	fail("the ambulance marks a door for the driver and the passenger")
end

local view, viewport, inset = roblox.CFrame.new(), roblox.Vector2.new(1000, 600), roblox.Vector2.new(0, 0)
local ahead = Bearing.Project(view, 70, viewport, inset, Vector3.new(0, 0, -20), 40)
if ahead.Edge or math.abs(ahead.X - 0.5) > 1e-3 or math.abs(ahead.Y - 0.5) > 1e-3 then
	fail("a casualty straight ahead marks the centre")
end
local right = Bearing.Project(view, 70, viewport, inset, Vector3.new(200, 0, -5), 40)
if not right.Edge or math.abs(right.Angle - 90) > 1e-3 or right.X < 0.9 then
	fail("a casualty off to the right pins to the right edge")
end
local behind = Bearing.Project(view, 70, viewport, inset, Vector3.new(-1, 0, 30), 40)
if not behind.Edge or behind.Angle > -45 or behind.X > 0.1 then
	fail("a casualty behind and left pins to the left edge")
end
