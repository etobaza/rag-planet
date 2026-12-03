--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Piece = { any }

local palette: { [string]: Color3 } = {
	Steel = Color3.fromRGB(156, 160, 168),
	Dark = Color3.fromRGB(42, 44, 50),
	Black = Color3.fromRGB(24, 24, 28),
	Wood = Color3.fromRGB(128, 86, 52),
	Light = Color3.fromRGB(196, 158, 104),
	Olive = Color3.fromRGB(92, 104, 60),
	Red = Color3.fromRGB(188, 46, 40),
	Brass = Color3.fromRGB(204, 164, 72),
	White = Color3.fromRGB(232, 232, 232),
	Blue = Color3.fromRGB(56, 104, 200),
	Cyan = Color3.fromRGB(90, 236, 255),
	Orange = Color3.fromRGB(232, 120, 36),
	Yellow = Color3.fromRGB(236, 200, 56),
	Green = Color3.fromRGB(86, 168, 80),
	Mint = Color3.fromRGB(150, 240, 180),
	Purple = Color3.fromRGB(122, 38, 196),
	Grey = Color3.fromRGB(112, 112, 118),
	Brick = Color3.fromRGB(158, 70, 50),
	Stone = Color3.fromRGB(122, 120, 112),
	Tan = Color3.fromRGB(198, 164, 112),
}

local materials: { [string]: Enum.Material } = {
	M = Enum.Material.Metal,
	P = Enum.Material.SmoothPlastic,
	W = Enum.Material.Wood,
	N = Enum.Material.Neon,
	G = Enum.Material.SmoothPlastic,
	F = Enum.Material.Fabric,
	B = Enum.Material.Brick,
	R = Enum.Material.Slate,
}

local shapes: { [string]: Enum.PartType } = {
	B = Enum.PartType.Block,
	C = Enum.PartType.Cylinder,
	S = Enum.PartType.Ball,
	W = Enum.PartType.Wedge,
}

local recipes: { [string]: { Piece } } = {
	Bat = {
		{ "C", 1.4, 0.24, 0.24, 0, 0.1, 0, 0, 0, 90, "Black", "P" },
		{ "C", 2.6, 0.44, 0.44, 0, 2, 0, 0, 0, 90, "Light", "W" },
	},
	Crowbar = {
		{ "B", 0.16, 3.2, 0.16, 0, 1.1, 0, 0, 0, 0, "Red", "M" },
		{ "B", 0.16, 0.16, 0.7, 0, 2.66, -0.27, 0, 0, 0, "Red", "M" },
		{ "W", 0.14, 0.2, 0.4, 0, -0.55, 0.1, 0, 0, 0, "Dark", "M" },
	},
	GolfClub = {
		{ "C", 0.9, 0.18, 0.18, 0, 0, 0, 0, 0, 90, "Black", "P" },
		{ "C", 3.1, 0.1, 0.1, 0, 1.9, 0, 0, 0, 90, "Steel", "M" },
		{ "B", 0.28, 0.34, 0.72, 0, 3.45, -0.24, 0, 0, 0, "Steel", "M" },
	},
	Shovel = {
		{ "B", 0.62, 0.12, 0.14, 0, -0.55, 0, 0, 0, 0, "Black", "P" },
		{ "C", 3.2, 0.18, 0.18, 0, 1.1, 0, 0, 0, 90, "Wood", "W" },
		{ "B", 0.95, 1.15, 0.08, 0, 3.2, 0, 0, 0, 0, "Grey", "M" },
	},
	Sledgehammer = {
		{ "C", 3.4, 0.22, 0.22, 0, 1.2, 0, 0, 0, 90, "Wood", "W" },
		{ "B", 0.7, 0.7, 1.5, 0, 3.05, 0, 0, 0, 0, "Dark", "M" },
	},
	FireAxe = {
		{ "C", 3.1, 0.2, 0.2, 0, 1, 0, 0, 0, 90, "Red", "P" },
		{ "W", 0.12, 0.95, 0.85, 0, 2.45, -0.5, 0, 0, 0, "Steel", "M" },
		{ "B", 0.14, 0.3, 0.45, 0, 2.45, 0.3, 0, 0, 0, "Dark", "M" },
	},
	Katana = {
		{ "B", 0.18, 1, 0.2, 0, 0, 0, 0, 0, 0, "Black", "F" },
		{ "C", 0.08, 0.55, 0.55, 0, 0.54, 0, 0, 0, 90, "Brass", "M" },
		{ "B", 0.06, 3.4, 0.22, 0, 2.3, 0, 0, 0, 0, "Steel", "M" },
	},
	Sword = {
		{ "B", 0.22, 1.3, 0.22, 0, 0, 0, 0, 0, 0, "Dark", "F" },
		{ "B", 1.3, 0.16, 0.28, 0, 0.72, 0, 0, 0, 0, "Brass", "M" },
		{ "B", 0.1, 4.2, 0.5, 0, 2.95, 0, 0, 0, 0, "Steel", "M" },
	},
	EnergyBlade = {
		{ "C", 1, 0.24, 0.24, 0, 0, 0, 0, 0, 90, "Dark", "M" },
		{ "C", 3.6, 0.16, 0.16, 0, 2.3, 0, 0, 0, 90, "Cyan", "N" },
	},
	Chainsaw = {
		{ "B", 0.6, 0.7, 1.2, 0, 0.1, 0.25, 0, 0, 0, "Orange", "P" },
		{ "B", 0.08, 0.42, 2.4, 0, 0.1, -1.4, 0, 0, 0, "Steel", "M" },
		{ "B", 0.5, 0.12, 0.5, 0, 0.55, 0.3, 0, 0, 0, "Black", "P" },
	},
	Mop = {
		{ "C", 4, 0.15, 0.15, 0, 1.2, 0, 0, 0, 90, "Wood", "W" },
		{ "C", 0.4, 0.75, 0.75, 0, 3.3, 0, 0, 0, 90, "Grey", "F" },
	},
	Pistol = {
		{ "B", 0.22, 0.3, 1, 0, 0.26, -0.32, 0, 0, 0, "Dark", "M" },
		{ "B", 0.2, 0.62, 0.32, 0, -0.04, 0.06, 14, 0, 0, "Black", "P" },
	},
	Revolver = {
		{ "B", 0.28, 0.36, 1.3, 0, 0.28, -0.45, 0, 0, 0, "Steel", "M" },
		{ "B", 0.24, 0.66, 0.36, 0, -0.06, 0.08, 14, 0, 0, "Black", "P" },
	},
	HandCannon = {
		{ "C", 1.3, 0.2, 0.2, 0, 0.34, -0.8, 0, 90, 0, "Steel", "M" },
		{ "C", 0.42, 0.44, 0.44, 0, 0.3, -0.05, 0, 90, 0, "Dark", "M" },
		{ "B", 0.22, 0.64, 0.34, 0, -0.1, 0.22, 18, 0, 0, "Wood", "W" },
	},
	Rifle = {
		{ "B", 0.26, 0.42, 2.2, 0, 0.2, -0.6, 0, 0, 0, "Dark", "M" },
		{ "B", 0.2, 0.46, 0.9, 0, 0.1, 0.9, 0, 0, 0, "Black", "P" },
		{ "B", 0.18, 0.6, 0.3, 0, -0.3, -0.55, 8, 0, 0, "Black", "P" },
		{ "C", 0.8, 0.12, 0.12, 0, 0.26, -2.1, 0, 90, 0, "Black", "M" },
	},
	CombatRifle = {
		{ "B", 0.28, 0.46, 2.5, 0, 0.2, -0.7, 0, 0, 0, "Olive", "M" },
		{ "B", 0.22, 0.5, 1, 0, 0.08, 1, 0, 0, 0, "Dark", "P" },
		{ "B", 0.2, 0.72, 0.34, 0, -0.36, -0.6, 10, 0, 0, "Dark", "M" },
		{ "C", 0.9, 0.14, 0.14, 0, 0.26, -2.4, 0, 90, 0, "Black", "M" },
	},
	Shotgun = {
		{ "C", 2.6, 0.22, 0.22, 0, 0.3, -1.25, 0, 90, 0, "Dark", "M" },
		{ "B", 0.3, 0.26, 0.8, 0, 0.1, -1.1, 0, 0, 0, "Wood", "W" },
		{ "B", 0.26, 0.48, 1.3, 0, 0.12, 0.55, 0, 0, 0, "Wood", "W" },
	},
	Sniper = {
		{ "C", 3.4, 0.14, 0.14, 0, 0.3, -1.9, 0, 90, 0, "Dark", "M" },
		{ "B", 0.26, 0.4, 1.6, 0, 0.18, -0.1, 0, 0, 0, "Olive", "P" },
		{ "C", 1.1, 0.26, 0.26, 0, 0.62, -0.3, 0, 90, 0, "Black", "M" },
		{ "B", 0.22, 0.5, 1, 0, 0.08, 1.1, 0, 0, 0, "Olive", "P" },
	},
	Minigun = {
		{ "C", 2.6, 0.62, 0.62, 0, 0.1, -1.5, 0, 90, 0, "Dark", "M" },
		{ "B", 0.8, 0.72, 1, 0, 0.05, 0.1, 0, 0, 0, "Olive", "M" },
		{ "B", 0.14, 0.14, 0.9, 0, 0.62, 0, 0, 0, 0, "Black", "P" },
	},
	NailGun = {
		{ "B", 0.32, 0.5, 1, 0, 0.3, -0.35, 0, 0, 0, "Yellow", "P" },
		{ "B", 0.22, 0.6, 0.3, 0, -0.06, 0.06, 12, 0, 0, "Black", "P" },
		{ "C", 0.4, 0.16, 0.16, 0, 0.3, -1, 0, 90, 0, "Steel", "M" },
	},
	Rocket = {
		{ "C", 4.2, 0.62, 0.62, 0, 0.5, -0.6, 0, 90, 0, "Olive", "M" },
		{ "B", 0.2, 0.6, 0.3, 0, 0, 0, 10, 0, 0, "Black", "P" },
		{ "B", 0.1, 0.3, 0.3, 0, 0.92, -0.8, 0, 0, 0, "Black", "M" },
	},
	Crossbow = {
		{ "B", 0.2, 0.26, 1.9, 0, 0.18, -0.5, 0, 0, 0, "Wood", "W" },
		{ "B", 2.2, 0.1, 0.16, 0, 0.24, -1.35, 0, 0, 0, "Dark", "M" },
		{ "B", 2.1, 0.03, 0.03, 0, 0.26, -1.05, 0, 0, 0, "White", "F" },
	},
	Bow = {
		{ "B", 0.18, 0.62, 0.22, 0, 0, 0, 0, 0, 0, "Wood", "W" },
		{ "B", 0.12, 1.7, 0.16, 0, 1.12, 0.14, -12, 0, 0, "Wood", "W" },
		{ "B", 0.12, 1.7, 0.16, 0, -1.12, 0.14, 12, 0, 0, "Wood", "W" },
		{ "B", 0.03, 3.9, 0.03, 0, 0, 0.42, 0, 0, 0, "White", "F" },
	},
	Harpoon = {
		{ "C", 2.4, 0.36, 0.36, 0, 0.3, -0.8, 0, 90, 0, "Steel", "M" },
		{ "W", 0.24, 0.24, 0.5, 0, 0.3, -2.25, 0, 0, 0, "Dark", "M" },
		{ "B", 0.2, 0.6, 0.3, 0, -0.06, 0, 10, 0, 0, "Black", "P" },
	},
	Slingshot = {
		{ "B", 0.16, 0.7, 0.16, 0, -0.15, 0, 0, 0, 0, "Wood", "W" },
		{ "B", 0.12, 0.62, 0.12, 0.2, 0.45, 0, 0, 0, -22, "Wood", "W" },
		{ "B", 0.12, 0.62, 0.12, -0.2, 0.45, 0, 0, 0, 22, "Wood", "W" },
		{ "B", 0.6, 0.05, 0.05, 0, 0.72, 0.05, 0, 0, 0, "Red", "F" },
	},
	PoisonDart = {
		{ "C", 0.9, 0.06, 0.06, 0, 0, -0.2, 0, 90, 0, "Steel", "M" },
		{ "B", 0.22, 0.22, 0.12, 0, 0, 0.25, 0, 0, 45, "Purple", "F" },
	},
	SleepDart = {
		{ "C", 0.9, 0.06, 0.06, 0, 0, -0.2, 0, 90, 0, "Steel", "M" },
		{ "B", 0.22, 0.22, 0.12, 0, 0, 0.25, 0, 0, 45, "Blue", "F" },
	},
	ZombieDart = {
		{ "C", 0.9, 0.06, 0.06, 0, 0, -0.2, 0, 90, 0, "Steel", "M" },
		{ "B", 0.22, 0.22, 0.12, 0, 0, 0.25, 0, 0, 45, "Mint", "N" },
	},
	Brick = { { "B", 0.8, 0.42, 0.4, 0, 0, 0, 0, 0, 0, "Brick", "B" } },
	Rock = { { "S", 0.8, 0.7, 0.75, 0, 0, 0, 0, 0, 0, "Stone", "R" } },
	Knife = {
		{ "B", 0.12, 0.5, 0.18, 0, 0, 0, 0, 0, 0, "Black", "P" },
		{ "W", 0.05, 0.72, 0.2, 0, 0.6, 0, 0, 0, 0, "Steel", "M" },
	},
	Star = {
		{ "B", 0.95, 0.04, 0.24, 0, 0, 0, 0, 45, 0, "Steel", "M" },
		{ "B", 0.24, 0.04, 0.95, 0, 0, 0, 0, 45, 0, "Steel", "M" },
		{ "C", 0.05, 0.22, 0.22, 0, 0, 0, 0, 0, 90, "Dark", "M" },
	},
	Spear = {
		{ "C", 5, 0.12, 0.12, 0, 0, -0.6, 0, 90, 0, "Wood", "W" },
		{ "W", 0.12, 0.2, 0.6, 0, 0, -3.4, 0, 0, 0, "Steel", "M" },
	},
	Boomerang = {
		{ "B", 0.95, 0.08, 0.26, 0.3, 0, -0.18, 0, 35, 0, "Orange", "W" },
		{ "B", 0.95, 0.08, 0.26, -0.3, 0, -0.18, 0, -35, 0, "Orange", "W" },
	},
	Grenade = {
		{ "S", 0.62, 0.62, 0.62, 0, 0, 0, 0, 0, 0, "Olive", "M" },
		{ "B", 0.12, 0.3, 0.12, 0, 0.36, 0, 0, 0, 0, "Steel", "M" },
	},
	FireJar = {
		{ "C", 0.8, 0.42, 0.42, 0, 0, 0, 0, 0, 90, "Green", "G" },
		{ "C", 0.3, 0.16, 0.16, 0, 0.52, 0, 0, 0, 90, "Green", "G" },
		{ "B", 0.08, 0.3, 0.08, 0, 0.78, 0, 0, 0, 12, "Orange", "N" },
	},
	PoisonSplash = {
		{ "S", 0.56, 0.56, 0.56, 0, 0, 0, 0, 0, 0, "Mint", "G" },
		{ "C", 0.32, 0.16, 0.16, 0, 0.38, 0, 0, 0, 90, "Mint", "G" },
		{ "C", 0.1, 0.2, 0.2, 0, 0.56, 0, 0, 0, 90, "Dark", "P" },
	},
	Bottle = {
		{ "C", 0.8, 0.36, 0.36, 0, 0, 0, 0, 0, 90, "Green", "G" },
		{ "C", 0.4, 0.14, 0.14, 0, 0.56, 0, 0, 0, 90, "Green", "G" },
	},
	C4 = {
		{ "B", 0.8, 0.3, 0.52, 0, 0, 0, 0, 0, 0, "Olive", "P" },
		{ "S", 0.12, 0.12, 0.12, 0.25, 0.18, 0.14, 0, 0, 0, "Red", "N" },
	},
	StickyBomb = {
		{ "S", 0.66, 0.66, 0.66, 0, 0, 0, 0, 0, 0, "Mint", "G" },
		{ "S", 0.36, 0.36, 0.36, 0, 0, 0, 0, 0, 0, "Dark", "M" },
		{ "S", 0.12, 0.12, 0.12, 0, 0.34, 0, 0, 0, 0, "Red", "N" },
	},
	TNT = {
		{ "C", 1.1, 0.28, 0.28, 0, 0, 0, 0, 0, 90, "Red", "P" },
		{ "C", 1.1, 0.28, 0.28, 0.27, 0, 0, 0, 0, 90, "Red", "P" },
		{ "C", 1.1, 0.28, 0.28, -0.27, 0, 0, 0, 0, 90, "Red", "P" },
		{ "B", 0.04, 0.3, 0.04, 0, 0.7, 0, 0, 0, 10, "Tan", "F" },
	},
	Mine = {
		{ "C", 0.22, 1.2, 1.2, 0, 0, 0, 0, 0, 90, "Olive", "M" },
		{ "S", 0.14, 0.14, 0.14, 0, 0.12, 0, 0, 0, 0, "Red", "N" },
	},
	Fireworks = {
		{ "C", 1.4, 0.32, 0.32, 0, 0, 0, 0, 0, 90, "Blue", "P" },
		{ "W", 0.34, 0.34, 0.34, 0, 0.86, 0, 0, 0, 0, "Red", "P" },
		{ "B", 0.05, 1.2, 0.05, 0.2, -0.6, 0, 0, 0, 0, "Wood", "W" },
	},
	Arrow = {
		{ "C", 2.6, 0.07, 0.07, 0, 0, 0, 0, 90, 0, "Wood", "W" },
		{ "W", 0.08, 0.14, 0.28, 0, 0, -1.4, 0, 0, 0, "Steel", "M" },
		{ "B", 0.02, 0.2, 0.3, 0, 0, 1.15, 0, 0, 0, "Red", "F" },
	},
	Bolt = {
		{ "C", 1.5, 0.09, 0.09, 0, 0, 0, 0, 90, 0, "Dark", "M" },
		{ "W", 0.1, 0.16, 0.26, 0, 0, -0.86, 0, 0, 0, "Steel", "M" },
	},
	Nail = { { "C", 0.6, 0.06, 0.06, 0, 0, 0, 0, 90, 0, "Steel", "M" } },
	Pebble = { { "S", 0.32, 0.32, 0.32, 0, 0, 0, 0, 0, 0, "Stone", "R" } },
	Shell = {
		{ "C", 1.4, 0.4, 0.4, 0, 0, 0, 0, 90, 0, "Olive", "M" },
		{ "W", 0.4, 0.4, 0.4, 0, 0, -0.9, 0, 0, 0, "Red", "P" },
	},
	HarpoonHead = {
		{ "C", 2.2, 0.12, 0.12, 0, 0, 0, 0, 90, 0, "Steel", "M" },
		{ "W", 0.24, 0.24, 0.5, 0, 0, -1.3, 0, 0, 0, "Dark", "M" },
	},
}

local fallback: { [string]: { Piece } } = {
	Hand = { { "B", 0.3, 0.4, 0.3, 0, 0, 0, 0, 0, 0, "Grey", "P" } },
	Pistol = recipes.Pistol,
	Rifle = recipes.Rifle,
	Heavy = recipes.Minigun,
	Pole = {
		{ "C", 4, 0.18, 0.18, 0, 1.2, 0, 0, 0, 90, "Dark", "M" },
		{ "S", 0.5, 0.5, 0.5, 0, 3.3, 0, 0, 0, 0, "Cyan", "N" },
	},
	Throw = { { "S", 0.5, 0.5, 0.5, 0, 0, 0, 0, 0, 0, "Grey", "P" } },
}

local muzzles: { [string]: Vector3 } = {
	Pistol = Vector3.new(0, 0.28, -0.85),
	Revolver = Vector3.new(0, 0.3, -1.12),
	HandCannon = Vector3.new(0, 0.34, -1.48),
	Rifle = Vector3.new(0, 0.26, -2.52),
	CombatRifle = Vector3.new(0, 0.26, -2.86),
	Shotgun = Vector3.new(0, 0.3, -2.56),
	Sniper = Vector3.new(0, 0.3, -3.62),
	Minigun = Vector3.new(0, 0.1, -2.82),
	NailGun = Vector3.new(0, 0.3, -1.22),
	Rocket = Vector3.new(0, 0.5, -2.72),
	Crossbow = Vector3.new(0, 0.3, -1.5),
	Bow = Vector3.new(0, 0, -0.3),
	Harpoon = Vector3.new(0, 0.3, -2.5),
	Slingshot = Vector3.new(0, 0.72, -0.2),
}

local tips: { [string]: Vector3 } = {
	Bat = Vector3.new(0, 3.3, 0),
	Crowbar = Vector3.new(0, 2.7, -0.6),
	GolfClub = Vector3.new(0, 3.6, -0.55),
	Shovel = Vector3.new(0, 3.8, 0),
	Sledgehammer = Vector3.new(0, 3.4, 0),
	FireAxe = Vector3.new(0, 2.9, -0.9),
	Katana = Vector3.new(0, 4, 0),
	Sword = Vector3.new(0, 5, 0),
	EnergyBlade = Vector3.new(0, 4.1, 0),
	Mop = Vector3.new(0, 3.5, 0),
	Chainsaw = Vector3.new(0, 0.1, -2.6),
}

local projectiles: { [string]: string } = {
	Bow = "Arrow",
	Crossbow = "Bolt",
	NailGun = "Nail",
	Slingshot = "Pebble",
	Rocket = "Shell",
	Harpoon = "HarpoonHead",
	PoisonDart = "PoisonDartShot",
	SleepDart = "SleepDartShot",
	ZombieDart = "ZombieDartShot",
	MedicineDart = "MedicineDartShot",
}

local gold = Color3.fromRGB(232, 184, 64)

local ToolArt = {}

local function part(piece: Piece): BasePart
	local made: BasePart
	local shape = shapes[piece[1]]
	if shape == Enum.PartType.Wedge then
		made = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		block.Shape = shape
		made = block
	end
	made.Size = Vector3.new(piece[2], piece[3], piece[4])
	made.CFrame = CFrame.new(piece[5], piece[6], piece[7])
		* CFrame.Angles(math.rad(piece[8]), math.rad(piece[9]), math.rad(piece[10]))
	made.Color = palette[piece[11]]
	made.Material = materials[piece[12]]
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	made.CastShadow = false
	made.Massless = true
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	return made
end

local function point(handle: BasePart, name: string, at: Vector3)
	local made = Instance.new("Attachment")
	made.Name = name
	made.Position = handle.CFrame:PointToObjectSpace(at)
	made.Parent = handle
end

local function assemble(name: string, pieces: { Piece }, muzzle: Vector3?, tip: Vector3?): Model
	local model = Instance.new("Model")
	model.Name = name
	local handle = part(pieces[1])
	handle.Name = "Handle"
	local grip = Instance.new("Attachment")
	grip.Name = "Grip"
	grip.CFrame = handle.CFrame:Inverse()
	grip.Parent = handle
	if muzzle then
		point(handle, "Muzzle", muzzle)
	end
	if tip then
		point(handle, "Tip", tip)
	end
	handle.Parent = model
	for index = 2, #pieces do
		local piece = part(pieces[index])
		piece.Parent = model
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = handle, piece
		weld.C0 = handle.CFrame:ToObjectSpace(piece.CFrame)
		weld.Parent = piece
	end
	model.PrimaryPart = handle
	return model
end

local function prepared(model: Model): Model
	local handle = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not handle then
		return model
	end
	model.PrimaryPart = handle
	local jointed: { [Instance]: boolean } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") and item.Part1 then
			jointed[item.Part1] = true
		end
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			item.Massless, item.Anchored = true, false
			if item ~= handle and not jointed[item] then
				for _, old in item:GetChildren() do
					if old:IsA("WeldConstraint") then
						old:Destroy()
					end
				end
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1 = handle, item
				weld.C0 = handle.CFrame:ToObjectSpace(item.CFrame)
				weld.Parent = item
			end
		end
	end
	if not handle:FindFirstChild("Grip") then
		local grip = Instance.new("Attachment")
		grip.Name = "Grip"
		grip.Parent = handle
	end
	return model
end

local function authored(name: string): Model?
	local folder = ReplicatedStorage:FindFirstChild("ToolModels")
	local found = folder and folder:FindFirstChild(name)
	return if found and found:IsA("Model") then prepared(found:Clone()) else nil
end

function ToolArt.Held(key: string, grip: string): Model
	return authored(key)
		or assemble(key, recipes[key] or fallback[grip] or fallback.Hand, muzzles[key], tips[key])
end

function ToolArt.Shot(key: string, grip: string): Model
	local name = projectiles[key] or key
	return authored(name) or assemble(name, recipes[name] or fallback[grip] or fallback.Throw, nil, nil)
end

function ToolArt.Authored(key: string): boolean
	local folder = ReplicatedStorage:FindFirstChild("ToolModels")
	return folder ~= nil and folder:FindFirstChild(key) ~= nil
end

function ToolArt.Has(key: string): boolean
	return recipes[key] ~= nil
end

function ToolArt.Gild(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item.Material ~= Enum.Material.Neon then
			local tint = item:GetAttribute("Gold")
			item.Color = if typeof(tint) == "Color3" then tint else item.Color:Lerp(gold, 0.72)
			item.Material = Enum.Material.Foil
			item.Reflectance = 0.12
		end
	end
end

function ToolArt.Anchor(model: Model): BasePart
	local handle = model.PrimaryPart :: BasePart
	handle.Anchored = true
	return handle
end

return ToolArt
