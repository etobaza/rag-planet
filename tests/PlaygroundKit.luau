--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.Vector2 = roblox.Vector2
env.CFrame = roblox.CFrame
env.Color3 = roblox.Color3
env.Enum = roblox.Enum

local PlaygroundKit = require("../src/shared/Sandbox/PlaygroundKit")

local required = {
	"Fan",
	"Trampoline",
	"Seesaw",
	"Cannon",
	"SpinArm",
	"ArmArena",
	"CrusherPress",
	"Shredder",
	"TeslaCoil",
	"SpikeWall",
	"GyroCage",
	"Rocket",
	"RocketPad",
	"CrashCar",
	"CrashWall",
	"CrashRail",
	"Train",
	"TrainTrack",
	"TunnelShed",
	"TargetBoard",
	"WreckingBall",
	"Catapult",
	"SwingCrate",
	"Boulder",
	"SlideTower",
	"DiveTower",
	"StairTower",
	"FightRing",
	"Kennel",
	"Bleachers",
	"Leaderboard",
	"DisplayStand",
	"VehiclePad",
	"PinWall",
	"SpawnPlaza",
	"ParkFence",
	"ParkGate",
	"DeepPool",
	"SharkTank",
	"CrocPit",
	"SpiderPit",
	"SnakeTrench",
	"LavaBed",
	"QuicksandBed",
	"HoneyBed",
	"IceRink",
	"AcidVat",
	"PaddockFence",
	"PaddockGate",
	"Headstone1",
	"GraveMound",
	"GraveFence",
	"BrickWall",
	"ConcreteWall",
	"WoodFence",
	"Shed",
	"StoneTower",
	"IceBlock",
	"OldCar",
	"Oak",
	"Pine",
	"Palm",
	"RockCliff",
	"RopeBridge",
	"Dock",
	"Lookout",
	"TowerCrane",
	"SteelBeam",
	"PipeRack",
	"Pipe",
	"CementMixer",
	"BuildingFrame",
	"Scaffold",
	"Conveyor",
	"StampStation",
	"RollerStation",
	"SawStation",
	"PaintBooth",
	"XrayArch",
	"Tipper",
	"Hydrant",
	"ElevatorCar",
	"PyramidStage",
	"RevolvingDoor",
	"GrandPiano",
	"PianoHoist",
	"QueueRail",
	"Slingshot",
	"NewsBox",
	"ButtonPost",
	"LeverPost",
	"Bench",
	"Crate",
	"ExplosiveBarrel",
	"ExplosiveBarrelFragments",
	"Pallet",
}
for _, name in required do
	assert(PlaygroundKit[name], `missing kit model {name}`)
end
local barrel = PlaygroundKit.ExplosiveBarrel
assert(barrel.Parts.Drum.Texture == "ExplosiveBarrelAlbedo", "barrel warning must be painted on the drum")
assert(not barrel.Parts.Warning, "barrel warning must use the drum texture")
for _, name in { "Lid", "Shell1", "Shell2", "Shell3", "Shell4" } do
	local piece = PlaygroundKit.ExplosiveBarrelFragments.Parts[name]
	assert(piece and piece.Collide == "Mesh", `barrel fragment {name} must be a physical mesh`)
end

local motions = { Spin = true, Hinge = true, Slide = true }
local collides = { Mesh = true, Boxes = true, None = true }
local count = 0
for name, entry in PlaygroundKit do
	count += 1
	assert(entry.Size.X > 0 and entry.Size.Y > 0 and entry.Size.Z > 0, `{name} has an empty size`)
	assert(entry.Triangles > 0 and entry.Triangles <= 20000 * 20, `{name} triangle count`)
	if entry.Hole then
		assert((entry.Depth or 0) > 0, `{name} has a hole without depth`)
	end
	local owners: { [string]: number } = {}
	for _, box in entry.Boxes do
		assert(entry.Parts[box.Owner], `{name} box owner {box.Owner} is not a part`)
		assert(box.Size.X > 0 and box.Size.Y > 0 and box.Size.Z > 0, `{name} has an empty box`)
		owners[box.Owner] = (owners[box.Owner] or 0) + 1
	end
	for partName, part in entry.Parts do
		assert(collides[part.Collide], `{name}.{partName} collide mode {part.Collide}`)
		if part.Collide == "Boxes" then
			assert(owners[partName], `{name}.{partName} collides by boxes but owns none`)
		end
		if part.Motion then
			assert(motions[part.Motion], `{name}.{partName} motion {part.Motion}`)
			local axis = part.Axis :: Vector3
			assert(math.abs(axis.Magnitude - 1) < 1e-3, `{name}.{partName} axis is not a unit vector`)
			assert(part.Pivot ~= nil and (part.Range or 0) >= 0, `{name}.{partName} pivot or range`)
		end
	end
	for markerName, marker in entry.Markers do
		local position = marker.Position
		assert(
			position.X == position.X and position.Y == position.Y and position.Z == position.Z,
			`{name}.{markerName}`
		)
	end
end
assert(count >= #required, `kit has {count} models`)
