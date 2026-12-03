--!strict

local Shape = require(script.Parent.Parent.Shape)

type Builder = (model: Model) -> ()
type Add = (
	section: string,
	kind: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
) -> ()

local Chunked = {}

local wood = Enum.Material.WoodPlanks
local green = Color3.fromRGB(122, 138, 108)
local white = Color3.fromRGB(230, 226, 214)
local slate = Color3.fromRGB(84, 66, 60)
local door = Color3.fromRGB(98, 74, 52)
local glass = Color3.fromRGB(172, 208, 222)
local brick = Color3.fromRGB(156, 74, 56)
local cap = Color3.fromRGB(176, 170, 160)
local concrete = Color3.fromRGB(178, 174, 165)
local post = Color3.fromRGB(150, 146, 138)
local rail = Color3.fromRGB(120, 90, 60)
local picket = Color3.fromRGB(168, 130, 88)
local stone = Color3.fromRGB(150, 144, 134)
local pitch = math.atan(0.5)

local function adder(model: Model): Add
	local counts: { [string]: number } = {}
	return function(section, kind, size, cframe, color, material)
		local key = section .. "_" .. kind
		counts[key] = (counts[key] or 0) + 1
		local part = Shape.Part(model, key .. counts[key], size, cframe, color, material)
		if kind == "Glass" then
			part.Transparency = 0.4
		end
	end
end

local function under(z: number): number
	return 8 + (7 - math.abs(z)) * 0.5
end

local function frame(add: Add)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			add(
				"Frame",
				"Post",
				Vector3.new(0.8, 7.15, 0.8),
				CFrame.new(sx * 8.6, 3.975, sz * 6.6),
				white,
				wood
			)
		end
		add("Frame", "Plate", Vector3.new(18, 0.6, 0.5), CFrame.new(0, 7.85, sx * 6.45), white, wood)
		add("Frame", "Plate", Vector3.new(0.5, 0.6, 12.4), CFrame.new(sx * 8.45, 7.85, 0), white, wood)
	end
	for _, x in { -4.67, -0.57 } do
		add("Frame", "Post", Vector3.new(0.5, 6.4, 0.8), CFrame.new(x, 3.6, -6.6), white, wood)
	end
	add("Frame", "Lintel", Vector3.new(4.6, 0.4, 0.7), CFrame.new(-2.62, 7, -6.55), white, wood)
	local length = 7.1 / math.cos(pitch)
	for _, slope in { -1, 1 } do
		for _, x in { -8.5, -2.85, 2.85, 8.5 } do
			local at = CFrame.new(x, under(3.85) + 0.31, slope * 3.85) * CFrame.Angles(slope * pitch, 0, 0)
			add("Frame", "Rafter", Vector3.new(0.4, 0.6, length), at, white, wood)
		end
		local roof = if slope < 0 then "RoofFront" else "RoofBack"
		for k = 0, 3 do
			local at = CFrame.new(-7.2 + 4.8 * k, under(4.1) + 0.84, slope * 4.1)
				* CFrame.Angles(slope * pitch, 0, 0)
			add(roof, "Shingle", Vector3.new(4.8, 0.3, 7.6 / math.cos(pitch)), at, slate, Enum.Material.Slate)
		end
	end
	add("Frame", "Ridge", Vector3.new(19.2, 1.3, 0.6), CFrame.new(0, 11.8, 0), white, wood)
end

local function walls(add: Add)
	local function board(
		section: string,
		x0: number,
		x1: number,
		y0: number,
		y1: number,
		z0: number,
		z1: number
	)
		local size = Vector3.new(math.abs(x1 - x0), y1 - y0, math.abs(z1 - z0))
		add(section, "Board", size, CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), green, wood)
	end
	for k = 0, 1 do
		board("Front", -8.2 + 1.64 * k, -6.56 + 1.64 * k, 0.4, 8, -7, -6.7)
	end
	for k = 0, 2 do
		board("Front", -4.92 + 4.6 / 3 * k, -4.92 + 4.6 / 3 * (k + 1), 7.2, 8, -7, -6.7)
	end
	local width = 8.52 / 5
	for k = 0, 4 do
		local x0, x1 = -0.32 + width * k, -0.32 + width * (k + 1)
		if k == 2 or k == 3 then
			board("Front", x0, x1, 0.4, 3.4, -7, -6.7)
			board("Front", x0, x1, 5.8, 8, -7, -6.7)
		else
			board("Front", x0, x1, 0.4, 8, -7, -6.7)
		end
	end
	for k = 0, 9 do
		board("Back", -8.2 + 1.64 * k, -6.56 + 1.64 * k, 0.4, 8, 6.7, 7)
	end
	for _, side in { "Left", "Right" } do
		local x0 = if side == "Right" then 8.7 else -9
		for k = 0, 7 do
			local z0, z1 = -6.2 + 1.55 * k, -4.65 + 1.55 * k
			local top = under(math.max(math.abs(z0), math.abs(z1))) + 0.67
			if side == "Right" and (k == 3 or k == 4) then
				board(side, x0, x0 + 0.3, 0.4, 3.4, z0, z1)
				board(side, x0, x0 + 0.3, 5.8, top, z0, z1)
			else
				board(side, x0, x0 + 0.3, 0.4, top, z0, z1)
			end
		end
	end
end

local builders: { [string]: Builder } = {
	Shed = function(model)
		Shape.Part(
			model,
			"Base",
			Vector3.new(19.6, 0.4, 15.6),
			CFrame.new(0, 0.2, 0),
			Shape.Colors.Concrete,
			Enum.Material.Concrete
		)
		local add = adder(model)
		frame(add)
		walls(add)
		local hinge = CFrame.new(-4.42, 3.55, -7.2) * CFrame.Angles(0, math.rad(165), 0)
		add("Door", "Door", Vector3.new(3.5, 6.3, 0.2), hinge * CFrame.new(1.75, 0, 0.1), door, wood)
		add(
			"Glass",
			"Glass",
			Vector3.new(3.6, 2.6, 0.1),
			CFrame.new(4.792, 4.6, -6.8),
			glass,
			Enum.Material.SmoothPlastic
		)
		add(
			"Glass",
			"Glass",
			Vector3.new(0.1, 2.6, 3.3),
			CFrame.new(8.8, 4.6, 0),
			glass,
			Enum.Material.SmoothPlastic
		)
	end,
	BrickWall = function(model)
		local add = adder(model)
		for course = 0, 3 do
			local cuts = if course % 2 == 0 then { -8, -4, 0, 4, 8 } else { -8, -6, -2, 2, 6, 8 }
			for index = 1, #cuts - 1 do
				local a, b = cuts[index], cuts[index + 1]
				add(
					"Wall",
					"Brick",
					Vector3.new(b - a, 2, 1.6),
					CFrame.new((a + b) / 2, course * 2 + 1, 0),
					brick,
					Enum.Material.Brick
				)
			end
		end
		for x = -6, 6, 4 do
			add("Cap", "Brick", Vector3.new(4, 0.4, 1.9), CFrame.new(x, 8.2, 0), cap, Enum.Material.Concrete)
		end
	end,
	ConcreteWall = function(model)
		local add = adder(model)
		for _, sx in { -1, 1 } do
			add(
				"Posts",
				"Post",
				Vector3.new(1.6, 10.6, 2.4),
				CFrame.new(sx * 9.2, 5.3, 0),
				post,
				Enum.Material.Concrete
			)
		end
		for row = 0, 3 do
			for column = 0, 3 do
				local at = CFrame.new(-6.3 + column * 4.2, 1.25 + row * 2.5, 0)
				add("Panel", "Panel", Vector3.new(4.2, 2.5, 1.8), at, concrete, Enum.Material.Concrete)
			end
		end
	end,
	WoodFence = function(model)
		local add = adder(model)
		for _, x in { -5.7, 0, 5.7 } do
			add("Posts", "Post", Vector3.new(0.6, 5, 0.6), CFrame.new(x, 2.5, 0), rail, wood)
		end
		for _, x in { -3, 3 } do
			for _, y in { 1.2, 3.4 } do
				add("Posts", "Rail", Vector3.new(6, 0.5, 0.3), CFrame.new(x, y, 0.45), rail, wood)
			end
		end
		for _, left in { -5.4, 0.3 } do
			for k = 0, 4 do
				add(
					"Pickets",
					"Picket",
					Vector3.new(0.82, 3.9, 0.18),
					CFrame.new(left + 0.51 + k * 1.02, 2.65, 0.69),
					picket,
					wood
				)
			end
		end
	end,
	StoneTower = function(model)
		local add = adder(model)
		for course = 0, 7 do
			local section = if course < 3 then "Storey1" elseif course < 6 then "Storey2" else "Storey3"
			local offset = if course < 2 or course % 2 == 1 then 22.5 else 0
			local outer = 6.3 - 0.07 * course
			for k = 0, 7 do
				local angle = offset + k * 45 + 22.5
				if course < 2 and math.abs(angle - 180) < 1 then
					continue
				end
				local radians = math.rad(angle)
				local at = CFrame.new(
					math.sin(radians) * (outer - 0.75),
					course * 4 + 2,
					math.cos(radians) * (outer - 0.75)
				) * CFrame.Angles(0, radians, 0)
				local size = Vector3.new(2 * outer * math.sin(math.rad(22.5)), 4, 1.5)
				add(section, "Stone", size, at, stone, Enum.Material.Cobblestone)
			end
		end
	end,
}

function Chunked.Get(name: string): Builder?
	return builders[name]
end

return Chunked
