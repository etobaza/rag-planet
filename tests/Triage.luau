--!strict

local Config = require("../src/shared/Config/Law")
local Planet = require("../src/shared/Config/Planet")
local Roads = require("../src/shared/World/Roads")
local Triage = require("../src/shared/Law/Triage")

local trouble, patrol = Config.Trouble, Config.Patrol
local scale = Planet.SurfaceScale
local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell)

local function fail(message: string)
	error(`[defect] Law/Triage.luau: {message}`, 0)
end

for name, row in trouble.Kinds do
	if #row.Fleet ~= #row.At or #row.Fleet == 0 then
		fail(`trouble {name} needs one severity threshold per car`)
	end
	local previous = 0
	for index, name2 in row.Fleet do
		if not Config.Fleet[name2] then
			fail(`trouble {name} sends {name2}, which is not a fleet row`)
		end
		if row.At[index] < previous then
			fail(`trouble {name} thresholds must not fall`)
		end
		previous = row.At[index]
	end
	if row.At[1] ~= 1 or row.Hold <= 0 then
		fail(`trouble {name} answers its first report and holds the scene for a while`)
	end
	if #Triage.Fleet(name, 1) ~= 1 or #Triage.Fleet(name, trouble.Cap) ~= #row.Fleet then
		fail(`trouble {name} sends one car at first and its whole fleet at the cap`)
	end
end

if Triage.Merge("Brawl", "Shooting") ~= "Shooting" or Triage.Merge("Shooting", "Body") ~= "Shooting" then
	fail("the graver trouble names a merged scene")
end
if Triage.Merge("Nonsense", "Body") ~= "Body" or Triage.Known("Nonsense") then
	fail("an unknown kind never names a scene")
end
if Triage.Join(trouble.Cap - 1, 5) ~= trouble.Cap or Triage.Join(1, -4) ~= 1 then
	fail("severity stays between one and the cap")
end
if Triage.Air("Shooting", 1) or not Triage.Air("Shooting", 2) or Triage.Air("Brawl", trouble.Cap) then
	fail("a helicopter watches only shootouts and outbreaks that grew")
end

if Triage.Surrender("Outbreak", false, 5, 0) then
	fail("zombies never surrender")
end
if not Triage.Surrender("Accident", true, 0, 0.999) then
	fail("there is nobody to resist at an accident")
end
local yielded = { 0, 0 }
for step = 0, 999 do
	local roll = (step + 0.5) / 1000
	yielded[1] += if Triage.Surrender("Shooting", true, 0, roll) then 1 else 0
	yielded[2] += if Triage.Surrender("Shooting", true, 2, roll) then 1 else 0
end
if yielded[2] <= yielded[1] or yielded[1] < 200 or yielded[1] > 700 then
	fail(`a culprit challenged again after resisting is likelier to give up ({yielded[1]}, {yielded[2]})`)
end

local street: Triage.Street? = nil
for i = -6, 6 do
	for k = -6, 6 do
		if Roads.Class(map, 0, i + 1, k) >= 2 and Roads.Class(map, 0, i + 2, k) >= 2 then
			local cell = map.Cell
			local x = (i + 0.5 + 0.4) * cell * scale
			local z = (k + 0.5) * cell * scale + 8
			street = Triage.Street(map, x, z, scale)
			if street then
				if math.abs(street.AlongX) ~= 1 or street.AlongZ ~= 0 then
					fail("a point on an east-west street finds that street")
				end
				if math.abs(street.Z - (k + 0.5) * cell * scale) > 0.01 or math.abs(street.X - x) > 0.01 then
					fail("the street point is the foot of the perpendicular on the centre line")
				end
				local normalZ = street.AlongX * street.Side
				if normalZ <= 0 then
					fail("the side points from the centre line toward the asking point")
				end
			end
			break
		end
	end
	if street then
		break
	end
end
if not street then
	fail("no east-west street found near the city centre")
	return
end

local posts = Triage.Posts(street, 4)
local roles = { "Crowd", "Traffic", "Traffic", "Crowd" }
for index, post in posts do
	if post.Role ~= roles[index] then
		fail(`post {index} should hold the {roles[index]}`)
	end
	local nx, nz = -street.AlongZ, street.AlongX
	local off = (post.X - street.X) * nx + (post.Z - street.Z) * nz
	local ahead = (post.X - street.X) * street.AlongX + (post.Z - street.Z) * street.AlongZ
	if math.abs(off) > street.Half then
		fail(`post {index} stands on the road, not past the kerb`)
	end
	if
		post.Role == "Traffic"
		and (math.abs(off) > 0.01 or math.abs(math.abs(ahead) - trouble.Posts.Traffic) > 0.01)
	then
		fail("traffic posts stand on the centre line up and down the street")
	end
	if
		post.Role == "Traffic"
		and post.FaceX * (post.X - street.X) + post.FaceZ * (post.Z - street.Z) <= 0
	then
		fail("a traffic post faces the traffic coming at it")
	end
	if post.Role == "Crowd" and post.FaceX * (post.X - street.X) + post.FaceZ * (post.Z - street.Z) <= 0 then
		fail("a crowd post faces the pavement it holds back")
	end
end
if #Triage.Posts(street, 2) ~= 2 then
	fail("posts are capped by the officers on scene")
end

for _, toward in { 1, -1 } do
	local points = Triage.Beat(street, toward)
	if not points then
		fail("a street with pavements has a beat")
		return
	end
	local nx, nz = -street.AlongZ * street.Side, street.AlongX * street.Side
	local walk = street.Half + street.Walk * 0.5
	local first = if street.CrossA and toward > 0 or street.CrossB and toward < 0 then 3 else 1
	local last = #points - (if street.CrossB and toward > 0 or street.CrossA and toward < 0 then 3 else 1)
	for index = first, last, 2 do
		local off = (points[index] - street.X) * nx + (points[index + 1] - street.Z) * nz
		if math.abs(off - walk) > 0.01 then
			fail(`beat point {index} leaves the pavement ({off} vs {walk})`)
		end
	end
	for index = 3, #points - 1, 2 do
		local leg =
			math.sqrt((points[index] - points[index - 2]) ^ 2 + (points[index + 1] - points[index - 1]) ^ 2)
		if leg > patrol.Beat.Leg + 0.01 then
			fail("beat legs stay short enough to walk without a road route")
		end
	end
	local startAlong = (points[first] - street.X) * street.AlongX
		+ (points[first + 1] - street.Z) * street.AlongZ
	if startAlong * toward > 0 then
		fail("a beat walks the way it was sent")
	end
end

local counts: { [string]: number } = {}
local runs = 3000
for turn = 1, runs do
	local kind, gap = Triage.Patrol(patrol.Seed, turn)
	local again, gapAgain = Triage.Patrol(patrol.Seed, turn)
	if kind ~= again or gap ~= gapAgain then
		fail("the patrol schedule is a pure function of its seed and turn")
	end
	if gap < patrol.Gap[1] or gap > patrol.Gap[2] then
		fail("patrol gaps stay in range")
	end
	counts[kind] = (counts[kind] or 0) + 1
end
for index, kind in patrol.Kinds do
	local share = (counts[kind] or 0) / runs
	if math.abs(share - patrol.Weights[index]) > 0.05 then
		fail(`patrol {kind} turns up {share} of the time, not about {patrol.Weights[index]}`)
	end
end
