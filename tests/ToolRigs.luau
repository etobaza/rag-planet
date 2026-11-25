--!strict

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.CFrame = roblox.CFrame
env.Color3 = roblox.Color3
env.Enum = roblox.Enum

local ToolRigs = require("../src/shared/Sandbox/ToolRigs")

local bare = { Hand = true, Fists = true, Kick = true, Slam = true, CPR = true, Talk = true }
local projectiles = {
	"Arrow",
	"Bolt",
	"Nail",
	"Pebble",
	"Shell",
	"HarpoonHead",
	"PoisonDartShot",
	"SleepDartShot",
	"ZombieDartShot",
	"MedicineDartShot",
}

local keys = {}
for key in string.gmatch(fs.readFile("src/shared/Sandbox/Tools.luau"), '\n\t{ "(%w+)", "') do
	table.insert(keys, key)
end
assert(#keys >= 72, "tool catalogue parsed")

local function check(key: string)
	local rig = ToolRigs[key]
	assert(rig, `{key} has no model rig`)
	assert(rig.Parts.Handle, `{key} has no Handle part`)
	local count = 0
	for role, part in rig.Parts do
		count += 1
		local unlit = part.Material == Enum.Material.Neon or part.Material == Enum.Material.Glass
		assert(unlit == (part.Gold == nil), `{key}.{role} gold colour only on lit parts`)
		assert(not (part.Spin and part.Slide), `{key}.{role} moves one way`)
	end
	assert(count <= 6, `{key} has {count} parts; merge same-look pieces`)
	assert(rig.Size.Magnitude > 0.1 and rig.Size.Magnitude < 7, `{key} size is held scale`)
	for _, marker in { rig.Muzzle, rig.Tip, rig.Base, rig.Support, rig.Sight, rig.Eject, rig.Spark, rig.Back } do
		assert(
			(marker :: CFrame).Position.Magnitude < rig.Size.Magnitude + 0.5,
			`{key} marker inside the model reach`
		)
	end
end

local modelled = 0
for _, key in keys do
	if not bare[key] then
		check(key)
		modelled += 1
	end
end
for _, key in projectiles do
	check(key)
end

local gun = ToolRigs.Pistol
assert(gun.Muzzle and gun.Muzzle.Position.Z < -0.8, "pistol muzzle points forward")
assert(ToolRigs.Revolver.Parts.Cylinder.Spin, "revolver cylinder spins")
assert(ToolRigs.Minigun.Parts.Barrels.Spin, "minigun barrels spin")
assert(ToolRigs.Chainsaw.Parts.Chain.Slide, "chainsaw chain runs")
print(`{modelled} tool models and {#projectiles} projectiles have rigs`)
