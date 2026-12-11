--!strict

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3

local Arms = require("../src/shared/Sandbox/Arms")
local Ballistics = require("../src/shared/Sandbox/Ballistics")
local Body = require("../src/shared/Sandbox/Body")

local function fail(message: string)
	error(`[defect] Sandbox/Arms.luau: {message}`, 0)
end

local source = fs.readFile("src/shared/Sandbox/Tools.luau")
local families: { [string]: string } = {}
local count = 0
for key, family in source:gmatch('\n%s*{%s*"([%w]+)",%s*"[^"]*",%s*"([%w]+)"') do
	families[key] = family
	count += 1
end
if count < 80 then
	fail(`only {count} catalogue tools parsed`)
end

local allowed: { [string]: { [string]: boolean } } = {
	Hand = { Bare = true },
	Melee = { Swing = true, Bare = true },
	Gun = { Shoot = true },
	Launcher = { Launch = true },
	Throw = { Throw = true },
	Explosive = { Place = true, Throw = true, Show = true },
	Medic = { Treat = true, Bare = true },
}
for key, family in families do
	local entry = Arms.Row(key)
	if not entry then
		fail(`catalogue tool {key} has no behaviour row`)
	end
	local fits = allowed[family]
	if fits and not fits[(entry :: Arms.Row).Use] then
		fail(`{key} ({family}) uses {(entry :: Arms.Row).Use}`)
	end
end
for key in Arms.Rows do
	if not families[key] then
		fail(`row {key} is not a catalogue tool`)
	end
end

local radii: { [string]: number } = {}
for key, radius in source:gmatch("\n%s*(%w+) = {[^\n]-Radius = ([%d%.]+)") do
	radii[key] = tonumber(radius) :: number
end
for _, key in { "Grenade", "TNT", "C4", "Mine", "StickyBomb", "FireJar", "PoisonSplash", "Rocket" } do
	local entry = Arms.Row(key) :: Arms.Row
	local radius = radii[key]
	if not radius then
		fail(`no blast radius parsed for {key}`)
	end
	local safe = Arms.Safe(entry, radius)
	if safe < radius + 5 then
		fail(`{key} keeps only {safe} studs from a {radius} stud blast`)
	end
	if entry.Use ~= "Place" and entry.Near < entry.Safe then
		fail(`{key} may be used closer ({entry.Near}) than its own blast ({entry.Safe})`)
	end
end

local shotgun = Arms.Row("Shotgun") :: Arms.Row
local sniper = Arms.Row("Sniper") :: Arms.Row
local pistol = Arms.Row("Pistol") :: Arms.Row
local rifle = Arms.Row("Rifle") :: Arms.Row
local minigun = Arms.Row("Minigun") :: Arms.Row
if shotgun.Far >= sniper.Near or sniper.Aim < 1.5 or pistol.Burst[2] > 2 or rifle.Burst[1] < 3 then
	fail("gun rows lost their character (shotgun close, sniper far with an aim-up, pistol taps, bursts)")
end
if minigun.Gap >= rifle.Gap or sniper.Reload <= pistol.Reload then
	fail("fire rates and reloads are out of order")
end

local bat = Arms.Row("Bat") :: Arms.Row
local near, reach = Arms.Band(bat, 6.5, 1)
if near ~= 0 or reach < 3.6 or reach > 6.5 then
	fail(`bat reach {reach} is outside 3.6..6.5`)
end
local _, giant = Arms.Band(bat, 6.5, 3)
if giant <= reach then
	fail("a giant does not reach further")
end
local sniperNear, sniperFar = Arms.Band(sniper, 1500, 1)
if sniperFar ~= sniper.Far or sniperNear ~= sniper.Near then
	fail("sniper band ignores its row")
end
local _, shotFar = Arms.Band(shotgun, 90, 1)
if shotFar ~= 24 then
	fail("shotgun band should stop at 24 studs")
end

local at = Vector3.new(0, 3, 0)
local target = Vector3.new(100, 3, 0)
local spot = Arms.Spot(at, target, sniper.Near, sniper.Far)
if spot ~= nil then
	fail("a sniper 100 studs out should hold its spot")
end
local closer = Arms.Spot(at, target, pistol.Near, pistol.Far) :: Vector3
if not closer or (closer - target).Magnitude > pistol.Far or (closer - target).Magnitude < pistol.Near then
	fail("a pistol out of range should close into its band")
end
local back = Arms.Spot(Vector3.new(95, 3, 0), target, sniper.Near, sniper.Far) :: Vector3
if not back or (back - target).Magnitude < sniper.Near then
	fail("a sniper too close should back off past its near distance")
end

local seed = 4
local function roll(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local origin = Vector3.new(0, 5, 0)
for _, key in { "Grenade", "Brick", "Knife", "Bow", "Slingshot" } do
	local speed = if key == "Bow" then 260 elseif key == "Knife" then 120 else 70
	local lob = if key == "Grenade" or key == "Brick" then 0.35 else 0.05
	local goal = Vector3.new(30, 2, 12)
	local velocity = Arms.Lob(origin, goal, speed, lob, key)
	local t = Arms.Flight(origin, goal, speed, lob)
	local landed = Ballistics.At(origin, velocity, t, key)
	if (landed - goal).Magnitude > 0.01 then
		fail(`{key} lob lands {(landed - goal).Magnitude} studs off`)
	end
end
local lobbed = Arms.Lob(origin, Vector3.new(30, 2, 0), 70, 0.35, "Grenade")
local flat = Arms.Lob(origin, Vector3.new(30, 2, 0), 120, 0.05, "Knife")
if lobbed.Y <= flat.Y then
	fail("a grenade lob should rise higher than a knife throw")
end

local still = Arms.Lead(origin, target, Vector3.zero, 70, 0.3)
if (still - target).Magnitude > 1e-6 then
	fail("leading a still target moved the aim")
end
local running = Arms.Lead(origin, target, Vector3.new(0, 0, 16), 70, 0.3)
if running.Z <= target.Z + 1 then
	fail("leading a runner should aim ahead of it")
end

local spreadNear, spreadFar, spreadSkilled = 0, 0, 0
for _ = 1, 200 do
	spreadNear = math.max(spreadNear, (Arms.Err(target, 10, 0.5, roll) - target).Magnitude)
	spreadFar = math.max(spreadFar, (Arms.Err(target, 60, 0.5, roll) - target).Magnitude)
	spreadSkilled = math.max(spreadSkilled, (Arms.Err(target, 60, 0.95, roll) - target).Magnitude)
end
if spreadFar <= spreadNear or spreadSkilled >= spreadFar or spreadFar > 6 then
	fail("throw error should grow with distance, shrink with skill and stay bounded")
end

if Arms.Clear(target, 20, { target + Vector3.new(10, 0, 0) }) then
	fail("a friend 10 studs from a 20 stud blast was called clear")
end
if not Arms.Clear(target, 20, { target + Vector3.new(30, 0, 0) }) then
	fail("a friend 30 studs out was not clear of a 20 stud blast")
end
if Arms.Fire(origin, target, { Vector3.new(50, 5, 0.5) }, 1.5) then
	fail("fired through a friend on the line")
end
if not Arms.Fire(origin, target, { Vector3.new(50, 5, 9) }, 1.5) then
	fail("refused a shot with the friend well off the line")
end
if not Arms.Fire(origin, target, { target + Vector3.new(0.5, 0, 0) }, 1.5) then
	fail("the target itself should not block the shot")
end

local close = Arms.Chance(pistol, 10, pistol.Far, 0, 2)
local far = Arms.Chance(pistol, 65, pistol.Far, 0, 2)
local moving = Arms.Chance(pistol, 10, pistol.Far, 16, 2)
local hasty = Arms.Chance(pistol, 10, pistol.Far, 0, 0)
if not (close > far and close > moving and close > hasty and close < 1) then
	fail("hit chance should fall with distance, target speed and rushed aim, and never be certain")
end

local healthy = Body.New(3)
if Arms.Treatment(healthy, nil) ~= nil then
	fail("a healthy body asked for treatment")
end
local broken = Body.New(5)
broken.Limbs.LeftLeg.Broken = true
if Arms.Treatment(broken, nil) ~= "Splint" or Arms.Treatment(broken, "Prosthetic") ~= "Prosthetic" then
	fail("a broken leg should get a splint, or the held robot limb")
end
local pale = Body.New(6)
pale.Blood = 50
if Arms.Treatment(pale, nil) ~= "BloodBag" or Arms.Treatment(pale, "Splint") ~= "BloodBag" then
	fail("blood loss should get a blood bag even from a medic holding a splint")
end
local cut = Body.New(8)
Body.Hit(cut, "LeftUpperArm", Body.Sharp, 40, 0)
if Body.Bleeding(cut) < 0.3 then
	fail("test cut does not bleed")
end
if Arms.Treatment(cut, nil) ~= "Bandage" or Arms.Treatment(cut, "Medkit") ~= "Medkit" then
	fail("bleeding should get a bandage, or the held medkit")
end
local poisoned = Body.New(9)
poisoned.Poison = 20
if Arms.Treatment(poisoned, "Antidote") ~= "Antidote" then
	fail("poison should get the antidote")
end

if Arms.Decode(0).Kind ~= "Clubs" or Arms.Decode(1).Kind ~= "Any" then
	fail("choice 0 and 1 decode wrong")
end
if Arms.Decode(2).Family ~= "Melee" or Arms.Decode(9).Family ~= "Medic" then
	fail("family choices decode wrong")
end
local single = Arms.Decode(Arms.ToolOffset + 15)
if single.Kind ~= "Tool" or single.Tool ~= 15 then
	fail("tool choices decode wrong")
end
local owned = {
	{ Key = "Hand", Family = "Hand" },
	{ Key = "Pistol", Family = "Gun" },
	{ Key = "Rifle", Family = "Gun" },
	{ Key = "Bat", Family = "Melee" },
	{ Key = "ZombieDart", Family = "Gadget" },
}
local guns = Arms.Decode(3)
for pick = 0, 0.99, 0.11 do
	local key = Arms.Pick(guns, owned, pick)
	if key ~= "Pistol" and key ~= "Rifle" then
		fail(`gun family picked {key}`)
	end
end
for _ = 1, 50 do
	local shots = Arms.Count(rifle.Burst, roll)
	local rest = Arms.Pause(rifle.Rest, roll)
	if shots < rifle.Burst[1] or shots > rifle.Burst[2] or rest < rifle.Rest[1] or rest > rifle.Rest[2] then
		fail("burst counts or rests left their range")
	end
	local miss = Arms.Miss(origin, target, roll)
	local off = (miss - target).Magnitude
	if off < 2.4 or off > 7.3 then
		fail(`a miss landed {off} studs from the target`)
	end
end

if Arms.Pick(Arms.Decode(1), { { Key = "Hand", Family = "Hand" } }, 0.5) ~= nil then
	fail("bare hands should never be handed out as a weapon")
end
if Arms.Pick(Arms.Decode(8), owned, 0.5) ~= nil then
	fail("a fumbled gadget should not be handed out")
end

print(`{count} catalogue tools have behaviour rows; ranges, arcs, safety and treatments hold`)
