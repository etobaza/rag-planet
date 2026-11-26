--!strict

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Png = require("./Png")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.CFrame = roblox.CFrame
env.Vector2 = roblox.Vector2
env.Color3 = roblox.Color3
env.Enum = roblox.Enum

local Stance = require("../src/shared/Sandbox/Stance")
local ToolRigs = require("../src/shared/Sandbox/ToolRigs")

type Solid = { Frame: CFrame, Size: Vector3, Color: { number } }
type Image = { Width: number, Height: number, Pixels: buffer, Depth: buffer }
type Sample = { Key: string, Family: string, Grip: string, Windup: number, Active: number, Recovery: number }

local heldScale = 1.35
local thin = Vector3.new(0.62, 1, 0.62)
local skin = { 232, 190, 150 }
local shirt = { 176, 44, 44 }
local sleeve = { 214, 96, 80 }
local other = { 60, 120, 190 }
local otherSleeve = { 110, 170, 230 }
local trousers = { 60, 70, 110 }
local steel = { 90, 96, 110 }
local accent = { 240, 200, 60 }
local light = Vector3.new(-0.42, 0.74, -0.52).Unit

local samples: { Sample } = {
	{ Key = "Hand", Family = "Hand", Grip = "Hand", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Fists", Family = "Melee", Grip = "Hand", Windup = 0.07, Active = 0.08, Recovery = 0.16 },
	{ Key = "Kick", Family = "Melee", Grip = "Hand", Windup = 0.16, Active = 0.1, Recovery = 0.38 },
	{ Key = "Slam", Family = "Melee", Grip = "Hand", Windup = 0.32, Active = 0.5, Recovery = 0.33 },
	{ Key = "Pistol", Family = "Gun", Grip = "Pistol", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Rifle", Family = "Gun", Grip = "Rifle", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Sniper", Family = "Gun", Grip = "Rifle", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Bow", Family = "Launcher", Grip = "Rifle", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Minigun", Family = "Gun", Grip = "Heavy", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Rocket", Family = "Launcher", Grip = "Heavy", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Chainsaw", Family = "Melee", Grip = "Heavy", Windup = 0, Active = 0.1, Recovery = 0 },
	{ Key = "FireAxe", Family = "Melee", Grip = "Heavy", Windup = 0.38, Active = 0.12, Recovery = 0.5 },
	{ Key = "Sledgehammer", Family = "Melee", Grip = "Heavy", Windup = 0.65, Active = 0.14, Recovery = 0.9 },
	{ Key = "Bat", Family = "Melee", Grip = "Pole", Windup = 0.2, Active = 0.1, Recovery = 0.35 },
	{ Key = "Sword", Family = "Melee", Grip = "Pole", Windup = 0.28, Active = 0.16, Recovery = 0.4 },
	{ Key = "GolfClub", Family = "Melee", Grip = "Pole", Windup = 0.45, Active = 0.08, Recovery = 0.45 },
	{ Key = "Shovel", Family = "Melee", Grip = "Pole", Windup = 0.42, Active = 0.12, Recovery = 0.6 },
	{ Key = "Katana", Family = "Melee", Grip = "Pole", Windup = 0.1, Active = 0.1, Recovery = 0.22 },
	{ Key = "Crowbar", Family = "Melee", Grip = "Pole", Windup = 0.14, Active = 0.08, Recovery = 0.32 },
	{ Key = "Brick", Family = "Throw", Grip = "Throw", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Spear", Family = "Throw", Grip = "Throw", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Lightning", Family = "Beam", Grip = "Pole", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Bandage", Family = "Medic", Grip = "Hand", Windup = 0, Active = 0, Recovery = 0 },
	{ Key = "Megaphone", Family = "Gadget", Grip = "Hand", Windup = 0, Active = 0, Recovery = 0 },
}

local function limb(side: number, offset: Vector3): Stance.Limb
	local a =
		{ C0 = CFrame.new(Vector3.new(side, 0.563, 0) + offset), C1 = CFrame.new(-0.5 * side, 0.394, 0) }
	local b = { C0 = CFrame.new(0, -0.334, 0), C1 = CFrame.new(0, 0.259, 0) }
	local c = { C0 = CFrame.new(0, -0.501, 0), C1 = CFrame.new(0, 0.125, 0) }
	local boneA = b.C0.Position - a.C1.Position
	local boneB = c.C0.Position - b.C1.Position
	return {
		A = a,
		B = b,
		C = c,
		Upper = boneA.Magnitude,
		Lower = boneB.Magnitude,
		BoneA = boneA,
		BoneB = boneB,
		Hinge = Vector3.xAxis,
		Pole = Stance.Pole * Vector3.new(side, 1, 1),
		End = CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0),
		Radius = 0.45,
		Wrist = true,
	}
end

local function leg(): Stance.Limb
	local a = { C0 = CFrame.new(0.5, -1.2, 0), C1 = CFrame.new(0, 0.421, 0) }
	local b = { C0 = CFrame.new(0, -0.401, 0), C1 = CFrame.new(0, 0.379, 0) }
	local c = { C0 = CFrame.new(0, -0.547, 0), C1 = CFrame.new(0, 0.102, 0) }
	local boneA = b.C0.Position - a.C1.Position
	local boneB = c.C0.Position - b.C1.Position
	return {
		A = a,
		B = b,
		C = c,
		Upper = boneA.Magnitude,
		Lower = boneB.Magnitude,
		BoneA = boneA,
		BoneB = boneB,
		Hinge = -Vector3.xAxis,
		Pole = Vector3.new(0, 0, -1),
		End = CFrame.new(c.C1.Position),
		Radius = 0.45,
		Wrist = false,
	}
end

local body: { Stance.Box } = {
	{ Center = Vector3.new(0, 0, 0), Half = Vector3.new(1, 0.8, 0.5) },
	{ Center = Vector3.new(0, -1, 0), Half = Vector3.new(1, 0.2, 0.5) },
	{ Center = Vector3.new(0, 1.39, 0), Half = Vector3.new(0.6, 0.6, 0.6) },
}
local center = Vector3.new(0, 0.563, 0)
local armSizes = { Vector3.new(1, 1.169, 1), Vector3.new(1, 1.052, 1), Vector3.new(1, 0.3, 1) }
local legSizes = { Vector3.new(1, 1.22, 1), Vector3.new(1, 1.2, 1), Vector3.new(1, 0.3, 1) }

local function scaled(frame: CFrame, scale: number): CFrame
	return frame - frame.Position + frame.Position * scale
end

local function chain(
	solids: { Solid },
	chainLimb: Stance.Limb,
	target: CFrame,
	class: Stance.Class,
	boxes: { Stance.Box }?,
	sizes: { Vector3 },
	colors: { { number } },
	grasp: { any }
): CFrame
	local ta, tb, tc = Stance.Transforms(chainLimb, target, grasp[1], grasp[2], boxes, grasp[3])
	local upper = chainLimb.A.C0 * ta * chainLimb.A.C1:Inverse()
	local lower = upper * chainLimb.B.C0 * tb * chainLimb.B.C1:Inverse()
	local hand = lower * chainLimb.C.C0 * tc * chainLimb.C.C1:Inverse()
	for index, frame in { upper, lower, hand } do
		table.insert(solids, { Frame = frame, Size = sizes[index], Color = colors[index] })
	end
	return hand * chainLimb.End
end

local function toolSolids(solids: { Solid }, key: string, frame: CFrame, shrink: number)
	local rig = (ToolRigs :: any)[key]
	if not rig then
		return
	end
	local heldScale = heldScale * shrink
	local base = frame * rig.Grip:Inverse()
	local function box(at: Vector3, size: Vector3, color: { number })
		table.insert(
			solids,
			{ Frame = base * CFrame.new(at * heldScale), Size = size * heldScale, Color = color }
		)
	end
	if rig.Tip then
		local tip = rig.Tip.Position
		local length = tip.Y + 0.45
		if math.abs(tip.Z) > math.abs(tip.Y) then
			box(Vector3.new(0, tip.Y, tip.Z / 2), Vector3.new(0.3, 0.5, math.abs(tip.Z) + 0.6), steel)
		else
			box(Vector3.new(0, tip.Y / 2 - 0.22, 0), Vector3.new(0.18, length, 0.18), steel)
			box(
				Vector3.new(tip.X, tip.Y - 0.2, tip.Z / 2),
				Vector3.new(0.24, 0.5, math.abs(tip.Z) + 0.3),
				accent
			)
		end
	elseif rig.Muzzle then
		local muzzle = rig.Muzzle.Position
		local back = math.max(0.35, rig.Size.Z + muzzle.Z)
		box(
			Vector3.new(0, muzzle.Y, (muzzle.Z + back) / 2),
			Vector3.new(0.22, 0.26, math.abs(muzzle.Z) + back),
			steel
		)
		box(Vector3.new(0, 0, 0), Vector3.new(0.2, 0.6, 0.26), accent)
	else
		box(Vector3.zero, rig.Size, accent)
	end
end

local function supportOf(key: string, class: Stance.Class): CFrame
	local rig = (ToolRigs :: any)[key]
	if rig and rig.Support then
		return CFrame.new((rig.Grip:Inverse() * rig.Support).Position * heldScale)
	end
	return Stance.Support(class)
end

local function arms(
	solids: { Solid },
	key: string,
	class: Stance.Class,
	pose: Stance.Pose,
	aim: CFrame,
	sizes: { Vector3 },
	boxes: { Stance.Box }?,
	view: boolean
)
	local drop = if view then Stance.ViewShoulder * 0.95 else Vector3.zero
	local right, left = limb(1, drop), limb(-1, drop * Vector3.new(-1, 1, 1))
	local scale = (right.Upper + right.Lower) / 1.73
	local colors = { shirt, sleeve, skin }
	local edge = pose.Edge
	local grasp = if view then { Stance.ViewWrist(class, edge) } else { Stance.Wrist(class, edge) }
	local hold: CFrame? = nil
	if pose.Right then
		hold = chain(solids, right, aim * scaled(pose.Right, scale), class, boxes, sizes, colors, grasp)
		toolSolids(solids, key, hold :: CFrame, if view then Stance.ViewTool else 1)
	end
	local target: CFrame? = nil
	if pose.LeftOnTool and hold then
		local reach = (left.Upper + left.Lower) * 0.85 + 0.19
		local support = supportOf(key, class)
		if view then
			support = Stance.ViewSupport(class, support)
		end
		target = Stance.Slide(left.A.C0.Position, hold :: CFrame, support, reach)
	elseif pose.Left then
		target = aim * scaled(pose.Left, scale)
	end
	if target then
		local assist = if pose.LeftOnTool then { Stance.Assist(class) } else grasp
		chain(solids, left, target, class, boxes, sizes, { other, otherSleeve, skin }, assist)
	end
end

local function figure(key: string, class: Stance.Class, pose: Stance.Pose, pitch: number): { Solid }
	local solids: { Solid } = {}
	local waist = CFrame.Angles(0, pose.Turn or 0, 0) * CFrame.Angles(-(pose.Lean or 0), 0, 0)
	local lift = if Stance.Aimed(class) then pitch else Stance.Lift(pitch)
	local aim = CFrame.new(center) * waist:Inverse() * CFrame.Angles(lift, 0, 0)
	local upper: { Solid } = {}
	table.insert(upper, { Frame = CFrame.identity, Size = Vector3.new(2, 1.6, 1), Color = shirt })
	table.insert(upper, { Frame = CFrame.new(0, 1.39, 0), Size = Vector3.new(1.2, 1.2, 1.2), Color = skin })
	arms(upper, key, class, pose, aim, armSizes, body, false)
	for _, solid in upper do
		table.insert(solids, { Frame = waist * solid.Frame, Size = solid.Size, Color = solid.Color })
	end
	table.insert(solids, { Frame = CFrame.new(0, -1, 0), Size = Vector3.new(2, 0.4, 1), Color = trousers })
	table.insert(
		solids,
		{ Frame = CFrame.new(-0.5, -2.6, 0), Size = Vector3.new(1, 2.8, 1), Color = trousers }
	)
	local foot = pose.Foot or Stance.Rest
	local right = leg()
	chain(
		solids,
		right,
		CFrame.new(right.A.C0.Position + foot),
		"Grab",
		nil,
		legSizes,
		{ trousers, trousers, steel },
		{ 0, 0, nil }
	)
	return solids
end

local function firstPerson(key: string, class: Stance.Class, pose: Stance.Pose): { Solid }
	local solids: { Solid } = {}
	local sizes = { armSizes[1] * thin, armSizes[2] * thin, armSizes[3] * thin }
	arms(solids, key, class, pose, CFrame.new(center), sizes, nil, true)
	local seen: { Solid } = {}
	for _, solid in solids do
		if solid.Color ~= shirt and solid.Color ~= other then
			table.insert(seen, solid)
		end
	end
	return seen
end

local function image(width: number, height: number): Image
	local pixels = buffer.create(width * height * 3)
	buffer.fill(pixels, 0, 226)
	local depth = buffer.create(width * height * 4)
	for at = 0, width * height - 1 do
		buffer.writef32(depth, at * 4, -math.huge)
	end
	return { Width = width, Height = height, Pixels = pixels, Depth = depth }
end

local function triangle(
	target: Image,
	ox: number,
	oy: number,
	width: number,
	height: number,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: { number }
)
	local span = (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X)
	if math.abs(span) < 1e-9 then
		return
	end
	local x0 = math.max(0, math.floor(math.min(a.X, b.X, c.X)))
	local x1 = math.min(width - 1, math.ceil(math.max(a.X, b.X, c.X)))
	local y0 = math.max(0, math.floor(math.min(a.Y, b.Y, c.Y)))
	local y1 = math.min(height - 1, math.ceil(math.max(a.Y, b.Y, c.Y)))
	for py = y0, y1 do
		for px = x0, x1 do
			local sx, sy = px + 0.5, py + 0.5
			local wa = ((b.X - sx) * (c.Y - sy) - (b.Y - sy) * (c.X - sx)) / span
			local wb = ((c.X - sx) * (a.Y - sy) - (c.Y - sy) * (a.X - sx)) / span
			local wc = 1 - wa - wb
			if wa < 0 or wb < 0 or wc < 0 then
				continue
			end
			local depth = wa * a.Z + wb * b.Z + wc * c.Z
			local at = (oy + height - 1 - py) * target.Width + ox + px
			if depth > buffer.readf32(target.Depth, at * 4) then
				buffer.writef32(target.Depth, at * 4, depth)
				buffer.writeu8(target.Pixels, at * 3, color[1])
				buffer.writeu8(target.Pixels, at * 3 + 1, color[2])
				buffer.writeu8(target.Pixels, at * 3 + 2, color[3])
			end
		end
	end
end

local function line(
	target: Image,
	ox: number,
	oy: number,
	width: number,
	height: number,
	a: Vector3,
	b: Vector3
)
	local steps = math.max(1, math.ceil(math.max(math.abs(b.X - a.X), math.abs(b.Y - a.Y))))
	if steps > 4000 then
		return
	end
	for step = 0, steps do
		local point = a:Lerp(b, step / steps)
		local px, py = math.floor(point.X), math.floor(point.Y)
		if px >= 0 and px < width and py >= 0 and py < height then
			local at = (oy + height - 1 - py) * target.Width + ox + px
			if point.Z + 0.02 >= buffer.readf32(target.Depth, at * 4) then
				buffer.writeu8(target.Pixels, at * 3, 20)
				buffer.writeu8(target.Pixels, at * 3 + 1, 20)
				buffer.writeu8(target.Pixels, at * 3 + 2, 24)
			end
		end
	end
end

local faces = {
	{ Vector3.xAxis, Vector3.yAxis, Vector3.zAxis },
	{ -Vector3.xAxis, Vector3.zAxis, Vector3.yAxis },
	{ Vector3.yAxis, Vector3.zAxis, Vector3.xAxis },
	{ -Vector3.yAxis, Vector3.xAxis, Vector3.zAxis },
	{ Vector3.zAxis, Vector3.xAxis, Vector3.yAxis },
	{ -Vector3.zAxis, Vector3.yAxis, Vector3.xAxis },
}

local function draw(
	target: Image,
	ox: number,
	oy: number,
	width: number,
	height: number,
	solids: { Solid },
	project: (point: Vector3) -> Vector3?,
	cuts: number
)
	for _, solid in solids do
		local half = solid.Size / 2
		for _, face in faces do
			local normal = solid.Frame:VectorToWorldSpace(face[1])
			local lit = 0.5 + 0.5 * math.max(0, normal:Dot(light))
			local color = {
				math.clamp(math.round(solid.Color[1] * lit), 0, 255),
				math.clamp(math.round(solid.Color[2] * lit), 0, 255),
				math.clamp(math.round(solid.Color[3] * lit), 0, 255),
			}
			local function corner(u: number, v: number): Vector3?
				return project(solid.Frame * ((face[1] + face[2] * u + face[3] * v) * half))
			end
			for i = 0, cuts - 1 do
				for j = 0, cuts - 1 do
					local u0, u1 = i / cuts * 2 - 1, (i + 1) / cuts * 2 - 1
					local v0, v1 = j / cuts * 2 - 1, (j + 1) / cuts * 2 - 1
					local p, q, r, s = corner(u0, v0), corner(u1, v0), corner(u1, v1), corner(u0, v1)
					if p and q and r and s then
						triangle(target, ox, oy, width, height, p, q, r, color)
						triangle(target, ox, oy, width, height, p, r, s, color)
					end
				end
			end
		end
	end
	for _, solid in solids do
		local half = solid.Size / 2
		for _, face in faces do
			for index = 0, cuts - 1 do
				local from, to = index / cuts * 2 - 1, (index + 1) / cuts * 2 - 1
				for _, edge in { { face[2], face[3] }, { face[3], face[2] } } do
					for _, sign in { -1, 1 } do
						local a = project(solid.Frame * ((face[1] + edge[1] * from + edge[2] * sign) * half))
						local b = project(solid.Frame * ((face[1] + edge[1] * to + edge[2] * sign) * half))
						if a and b then
							line(target, ox, oy, width, height, a, b)
						end
					end
				end
			end
		end
	end
end

local function orthographic(yaw: number, pitch: number, size: number): (point: Vector3) -> Vector3?
	local view = (CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)):Inverse()
	local scale = size / 7.6
	return function(point: Vector3): Vector3?
		local seen = view * (point + Vector3.new(0, 0.2, 0))
		return Vector3.new(size / 2 + seen.X * scale, size / 2 + seen.Y * scale, seen.Z)
	end
end

local function perspective(width: number, height: number, fov: number): (point: Vector3) -> Vector3?
	local eye = center + Stance.Eye
	local focal = height / 2 / math.tan(math.rad(fov / 2))
	return function(point: Vector3): Vector3?
		local seen = point - eye
		if seen.Z > -0.08 then
			return nil
		end
		return Vector3.new(
			width / 2 + seen.X / -seen.Z * focal,
			height / 2 + seen.Y / -seen.Z * focal,
			1 / seen.Z
		)
	end
end

local panel, wide, tall = 340, 544, 340

local function row(
	target: Image,
	index: number,
	key: string,
	class: Stance.Class,
	third: Stance.Pose,
	first: Stance.Pose
)
	local oy = index * panel
	local solids = figure(key, class, third, 0)
	draw(target, 0, oy, panel, panel, solids, orthographic(180, 0, panel), 1)
	draw(target, panel, oy, panel, panel, solids, orthographic(90, 0, panel), 1)
	draw(target, panel * 2, oy, panel, panel, solids, orthographic(25, -20, panel), 1)
	draw(target, panel * 3, oy, panel, panel, solids, orthographic(180, -89, panel), 1)
	draw(target, panel * 4, oy, wide, tall, firstPerson(key, class, first), perspective(wide, tall, 70), 4)
end

local function find(key: string): Sample
	for _, sample in samples do
		if sample.Key == key then
			return sample
		end
	end
	error(`unknown tool {key}`)
end

local started = os.clock()
local mode = process.args[1] or "holds"
if mode == "holds" then
	local raised = tonumber(process.args[2]) or 0
	local chosen: { Sample } = {}
	for index = 3, #process.args do
		table.insert(chosen, find(process.args[index]))
	end
	if #chosen == 0 then
		chosen = samples
	end
	local target = image(panel * 4 + wide, panel * #chosen)
	for index, sample in chosen do
		local class = Stance.Class(sample :: any)
		row(target, index - 1, sample.Key, class, Stance.Hold(class, raised), Stance.View(class, raised))
	end
	Png.Save(target.Width, target.Height, target.Pixels, ".cache/pose-holds.png")
	print(`Wrote .cache/pose-holds.png in {math.round((os.clock() - started) * 1000)} ms`)
else
	local sample = find(mode)
	local side = tonumber(process.args[2]) or 1
	local class = Stance.Class(sample :: any)
	local kind = (process.args[3] or Stance.Kind(sample :: any)) :: Stance.Kind
	local style = if kind == "Throw" and class ~= "Spear" then "Throw" else Stance.Style(sample :: any)
	local steps: { { any } } = {
		{ "Windup", 0 },
		{ "Windup", 0.5 },
		{ "Windup", 1 },
		{ "Active", 0.25 },
		{ "Active", 0.5 },
		{ "Active", 0.75 },
		{ "Active", 1 },
		{ "Recovery", 0.3 },
		{ "Recovery", 0.7 },
	}
	local target = image(panel * 4 + wide, panel * #steps)
	for index, step in steps do
		local third = Stance.Act(kind, style, side, step[1], step[2], Stance.Hold(class, 0))
		local first = Stance.Act(kind, style, side, step[1], step[2], Stance.View(class, 0), true)
		row(target, index - 1, sample.Key, class, third, first)
	end
	local path = `.cache/pose-{sample.Key}-{kind}{if side > 0 then "" else "-back"}.png`
	Png.Save(target.Width, target.Height, target.Pixels, path)
	print(`Wrote {path} in {math.round((os.clock() - started) * 1000)} ms`)
end
