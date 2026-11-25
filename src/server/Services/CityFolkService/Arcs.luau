--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local Works = require(ReplicatedStorage.World.Works)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Toss = require(ReplicatedStorage.Sandbox.Toss)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Footing = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Kit.Footing)
local Floor = require(script.Parent.Floor)

export type Hit = {
	Kind: string,
	Time: number,
	Point: Vector3,
	Normal: Vector3,
	X: number,
	Z: number,
	Inset: number,
}
export type Context = {
	Floor: Floor.Floor,
	Npc: any,
	Fx: any,
	Landed: (model: Model, kind: string, point: Vector3) -> (),
}
type Arc = {
	Model: Model,
	Torso: BasePart,
	Parts: { BasePart },
	Offsets: { CFrame },
	Motion: Toss.Motion,
	Hit: Hit,
	Stage: string,
	Due: number,
	Pulse: number,
	Count: number,
	Reported: Vector3,
}
type Tower = { number }
export type Arcs = {
	List: { Arc },
	Towers: { [number]: Tower },
	Levels: { [number]: { number } },
	Cached: number,
}

local Arcs = {}
local s, base, cell, limit = Planet.SurfaceScale, Planet.RenderHeight, Planet.Cell, Planet.CityRadius
local seed = Planet.Cities[1].Seed
local sea = Planet.SeaLevel
local step = 1 / 30
local lead = 0.12
local random = Random.new()
local frames: { CFrame } = {}

local function id(x: number, z: number): number
	return (x + 512) * 1024 + z + 512
end

local function metres(position: Vector3): Vector3
	return Vector3.new(position.X / s, (position.Y - base) / s, position.Z / s)
end

local function studs(position: Vector3): Vector3
	return Vector3.new(position.X * s, base + position.Y * s, position.Z * s)
end

local function tower(arcs: Arcs, x: number, z: number): Tower?
	local key = id(x, z)
	local known = arcs.Towers[key]
	if not known then
		known = {}
		if Layout.Kind(x, z, seed, limit) == "Tower" then
			local w, h, d = Layout.Tower(x, z, seed, limit, cell)
			local ox, oz = Layout.Lot(x, z, seed, limit, cell)
			known = { x * cell + ox, z * cell + oz, w, h, d }
		end
		arcs.Towers[key] = known
		arcs.Cached += 1
	end
	return if #known > 0 then known else nil
end

local function level(arcs: Arcs, x: number, z: number, ex: number, ez: number): number
	if math.abs(x) > limit or math.abs(z) > limit then
		return sea
	end
	local key = id(x, z)
	local rects = arcs.Levels[key]
	if not rects then
		rects = Footing.Slabs(Layout.Describe(x, z, seed, limit, cell))
		arcs.Levels[key] = rects
		arcs.Cached += 1
	end
	local best = -math.huge
	for at = 1, #rects, 6 do
		if ex >= rects[at] and ex <= rects[at + 2] and ez >= rects[at + 1] and ez <= rects[at + 3] then
			best = math.max(best, rects[at + 4])
		end
	end
	return if best == -math.huge then sea else best
end

local function contact(
	arcs: Arcs,
	context: Context,
	x: number,
	z: number,
	a: Vector3,
	delta: Vector3
): (number?, Vector3, number)
	local box = tower(arcs, x, z)
	local first: number?, normal, inset = nil, Vector3.yAxis, 0
	if box and math.min(a.Y, a.Y + delta.Y) <= box[4] + 0.8 then
		local cx, cz, w, h, d = box[1], box[2], box[3], box[4], box[5]
		local wreck = context.Floor.Ruin(x, z)
		if wreck then
			if wreck.Alive > 0 then
				first = Structure.Trace(
					wreck.Grid,
					wreck.Mask,
					a.X - cx,
					a.Y,
					a.Z - cz,
					delta.X,
					delta.Y,
					delta.Z
				)
			end
		else
			first = Layout.Contact(a.X, a.Y, a.Z, delta.X, delta.Y, delta.Z, cx, cz, w, h, d)
			inset = 0.65
		end
		if first then
			local point = a + delta * first
			local nx, nz = (point.X - cx) / (w / 2), (point.Z - cz) / (d / 2)
			if point.Y >= h - 0.4 and math.max(math.abs(nx), math.abs(nz)) <= 1.05 then
				normal = Vector3.yAxis
			elseif math.abs(nx) > math.abs(nz) then
				normal = Vector3.xAxis * math.sign(nx)
			else
				normal = Vector3.zAxis * math.sign(nz)
			end
		end
	end
	for _, site in Works.Covering(seed, limit, x, z) do
		local wreck = context.Floor.Ruin(site.X, site.Z)
		local ox, oz = site.X * cell, site.Z * cell
		local mask = if wreck then wreck.Mask else nil
		local touch = Works.Trace(site, mask, a.X - ox, a.Y, a.Z - oz, delta.X, delta.Y, delta.Z)
		if touch and (not first or touch < first) then
			first, normal, inset = touch, Vector3.yAxis, 0
		end
	end
	return first, normal, inset
end

function Arcs.Trace(arcs: Arcs, context: Context, motion: Toss.Motion, from: number): Hit
	if arcs.Cached > 600 then
		table.clear(arcs.Towers)
		table.clear(arcs.Levels)
		arcs.Cached = 0
	end
	local origin, velocity, fall = motion.Frame.Position, motion.Velocity, motion.Fall
	local function at(t: number): Vector3
		return origin + velocity * t - Vector3.yAxis * (0.5 * fall * t * t)
	end
	local t = from
	local last = metres(at(t))
	while t < Config.ArcSeconds do
		t += step
		local here = at(t)
		local b = metres(here)
		local delta = b - last
		local first: number?, normal, inset = nil, Vector3.yAxis, 0
		Layout.Trace(last.X, last.Z, delta.X, delta.Z, cell, limit, function(x, z)
			local touch, facing, pad = contact(arcs, context, x, z, last, delta)
			if touch and (not first or touch < first) then
				first, normal, inset = touch, facing, pad
			end
			return first ~= nil
		end)
		if first then
			local point = last + delta * first
			local x, z = math.round(point.X / cell), math.round(point.Z / cell)
			local kind = if normal.Y > 0.5 then "Ground" else "Facade"
			return {
				Kind = kind,
				Time = t - step + step * first,
				Point = studs(point),
				Normal = normal,
				X = x,
				Z = z,
				Inset = inset,
			}
		end
		if Site.Inside(here, 0) and here.Y <= Site.Floor + 2.5 then
			return { Kind = "Park", Time = t, Point = here, Normal = Vector3.yAxis, X = 0, Z = 0, Inset = 0 }
		end
		local x, z = math.round(b.X / cell), math.round(b.Z / cell)
		local floor = level(arcs, x, z, b.X - x * cell, b.Z - z * cell)
		if b.Y <= floor + 0.35 then
			local point = studs(Vector3.new(b.X, floor, b.Z))
			local kind = if floor <= sea + 0.01 then "Sea" else "Ground"
			return { Kind = kind, Time = t, Point = point, Normal = Vector3.yAxis, X = x, Z = z, Inset = 0 }
		end
		last = b
	end
	return { Kind = "Lost", Time = t, Point = at(t), Normal = Vector3.yAxis, X = 0, Z = 0, Inset = 0 }
end

local function place(arc: Arc, frame: CFrame)
	table.clear(frames)
	for index, offset in arc.Offsets do
		frames[index] = frame * offset
	end
	workspace:BulkMoveTo(arc.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function report(arc: Arc, velocity: Vector3)
	arc.Reported = velocity
	arc.Torso.AssemblyLinearVelocity = velocity
end

local function fly(arcs: Arcs, context: Context, arc: Arc, motion: Toss.Motion)
	arc.Motion = motion
	arc.Hit = Arcs.Trace(arcs, context, motion, 0)
	arc.Stage = "Fly"
	arc.Due = motion.Start
		+ math.max(
			0.05,
			arc.Hit.Time - (if arc.Hit.Kind == "Ground" or arc.Hit.Kind == "Park" then lead else 0)
		)
	Toss.Write(arc.Model, motion)
end

local function release(context: Context, arc: Arc, frame: CFrame, velocity: Vector3, kind: string)
	local model = arc.Model
	place(arc, frame)
	Toss.Write(model, nil)
	if kind ~= "Smash" then
		context.Npc:Ragdoll(model)
	end
	for _, part in arc.Parts do
		part.Anchored = false
	end
	for _, part in arc.Parts do
		part.AssemblyLinearVelocity = velocity
		if kind ~= "Caught" then
			pcall(part.SetNetworkOwner, part, nil)
		end
	end
	context.Landed(model, kind, frame.Position)
end

local function pocket(context: Context, point: Vector3, now: number)
	local expiry = now + Config.PocketSeconds
	local x, z = Floor.Cell(point)
	Floor.Now(context.Floor, x, z, expiry)
	Floor.Around(context.Floor, point, expiry)
	Floor.Furnish(context.Floor, point, Config.Reach, expiry)
end

local function door(hit: Hit): Vector3
	local lot = Layout.Describe(hit.X, hit.Z, seed, limit, cell)
	local plot = lot.Tower
	if not plot then
		return hit.Point + hit.Normal * 8
	end
	local dx, dz = Layout.Turn(lot.Front, 0, 1)
	local half = if dx ~= 0 then (plot[2] - plot[1]) / 2 else (plot[4] - plot[3]) / 2
	local x = hit.X * cell + (plot[1] + plot[2]) / 2 + dx * (half + 2.2)
	local z = hit.Z * cell + (plot[3] + plot[4]) / 2 + dz * (half + 2.2)
	return studs(Vector3.new(x, 0, z)) + Vector3.yAxis * 2.5
end

local function landing(context: Context, arc: Arc, now: number)
	local hit, model, fx = arc.Hit, arc.Model, context.Fx
	local t = now - arc.Motion.Start
	if hit.Kind == "Ground" then
		pocket(context, hit.Point, now)
		release(context, arc, Toss.Frame(arc.Motion, t), Toss.Velocity(arc.Motion, t), "Ground")
	elseif hit.Kind == "Park" then
		release(context, arc, Toss.Frame(arc.Motion, t), Toss.Velocity(arc.Motion, t), "Park")
	elseif hit.Kind == "Sea" then
		place(arc, CFrame.new(hit.Point) * Toss.Frame(arc.Motion, t).Rotation)
		Toss.Write(model, nil)
		report(arc, Vector3.zero)
		fx:Emit(Wire.Splash, hit.Point, Vector3.yAxis, 12)
		context.Landed(model, "Sea", hit.Point)
		arc.Stage, arc.Due = "Sink", now + 1.2
		return
	elseif hit.Kind == "Lost" then
		arc.Stage, arc.Due = "Sink", now
		return
	end
	if hit.Kind ~= "Facade" then
		arc.Stage = "Done"
		return
	end
	local speed = Toss.Velocity(arc.Motion, t).Magnitude
	local wall = hit.Point - hit.Normal * hit.Inset * s
	local facing = CFrame.lookAlong(wall + hit.Normal * 0.8, -hit.Normal)
	if speed < Config.SplatSpeed then
		local motion: Toss.Motion =
			{ Frame = facing, Velocity = Vector3.zero, Fall = 0, Spin = Vector3.zero, Start = now }
		place(arc, facing)
		Toss.Write(model, motion)
		report(arc, Vector3.zero)
		fx:Emit(Wire.Goo, hit.Point, hit.Normal, 10)
		fx:Emit(Wire.Thud, hit.Point, hit.Normal, math.min(60, speed / 3))
		arc.Motion, arc.Stage, arc.Due = motion, "Splat", now + Config.SplatHold
		context.Landed(model, "Splat", hit.Point)
		return
	end
	place(arc, CFrame.new(wall - hit.Normal * 4 * s))
	Toss.Write(model, nil)
	fx:Emit(Wire.Shatter, hit.Point, hit.Normal, 14)
	fx:Emit(Wire.Dust, hit.Point, hit.Normal, 10)
	arc.Stage, arc.Due, arc.Count = "Smash", now + 0.6, 0
end

local function slide(arcs: Arcs, arc: Arc, now: number)
	local hit = arc.Hit
	local x, z, ex, ez = Floor.Cell(hit.Point)
	local ground = base + level(arcs, x, z, ex, ez) * s
	local top = arc.Motion.Frame.Position.Y
	local awning = ground + Config.AwningHeight * s
	local span = math.clamp((top - awning) / Config.SlideSpeed, 0, Config.SlideSeconds)
	local motion: Toss.Motion = {
		Frame = arc.Motion.Frame,
		Velocity = Vector3.yAxis * -Config.SlideSpeed,
		Fall = 0,
		Spin = Vector3.zero,
		Start = now,
	}
	Toss.Write(arc.Model, motion)
	report(arc, motion.Velocity)
	arc.Motion, arc.Stage, arc.Due, arc.Count = motion, "Slide", now + span, 0
end

local function peel(arcs: Arcs, context: Context, arc: Arc, now: number)
	local hit = arc.Hit
	local x, z, ex, ez = Floor.Cell(hit.Point)
	local ground = base + level(arcs, x, z, ex, ez) * s
	local frame = Toss.Frame(arc.Motion, now - arc.Motion.Start)
	local low = frame.Position.Y <= ground + (Config.AwningHeight + 0.6) * s
	local push = if low then hit.Normal * 10 + Vector3.yAxis * 16 else hit.Normal * 5
	if low then
		context.Fx:Emit(Wire.Thud, frame.Position, hit.Normal, 18)
	end
	local spin = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * 2.5
	local away = hit.Point + hit.Normal * 0.6
	local start = CFrame.new(away.X, frame.Position.Y, away.Z) * frame.Rotation
	place(arc, start)
	fly(
		arcs,
		context,
		arc,
		{ Frame = start, Velocity = push, Fall = Sandbox.Gravity, Spin = spin, Start = now }
	)
	report(arc, push)
end

local function smash(context: Context, arc: Arc, now: number)
	arc.Count += 1
	local fx = context.Fx
	if arc.Count <= 3 then
		fx:Emit(Wire.Thud, arc.Hit.Point, arc.Hit.Normal, 24)
		fx:Emit(Wire.Dust, arc.Hit.Point, arc.Hit.Normal, 4)
		arc.Due = now + (if arc.Count == 3 then Config.SmashHide - 1.8 else 0.6)
		return
	end
	local exit = door(arc.Hit)
	pocket(context, exit, now)
	local outward = (exit - arc.Hit.Point) * Vector3.new(1, 0, 1)
	local frame = CFrame.lookAlong(exit, if outward.Magnitude > 0.1 then outward.Unit else arc.Hit.Normal)
	fx:Emit(Wire.Dust, exit, Vector3.yAxis, 6)
	release(context, arc, frame, Vector3.zero, "Smash")
	arc.Stage = "Done"
end

function Arcs.New(): Arcs
	return { List = {}, Towers = {}, Levels = {}, Cached = 0 }
end

function Arcs.Busy(arcs: Arcs, model: Model): boolean
	for _, arc in arcs.List do
		if arc.Model == model then
			return true
		end
	end
	return false
end

function Arcs.Launch(arcs: Arcs, context: Context, model: Model, velocity: Vector3, now: number): boolean
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
	if not torso or not torso:IsA("BasePart") or torso.Anchored or Arcs.Busy(arcs, model) then
		return false
	end
	context.Npc:Ragdoll(model)
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local frame = torso.CFrame
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(parts, item)
			table.insert(offsets, frame:ToObjectSpace(item.CFrame))
		end
	end
	for _, part in parts do
		part.Anchored = true
	end
	local spin = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.4, 0.4), random:NextNumber(-1, 1))
	local motion: Toss.Motion = {
		Frame = frame,
		Velocity = velocity,
		Fall = Sandbox.Gravity,
		Spin = if spin.Magnitude > 0.05 then spin.Unit * random:NextNumber(2.2, 4.5) else Vector3.zero,
		Start = now,
	}
	local arc: Arc = {
		Model = model,
		Torso = torso,
		Parts = parts,
		Offsets = offsets,
		Motion = motion,
		Hit = {
			Kind = "Lost",
			Time = 0,
			Point = frame.Position,
			Normal = Vector3.yAxis,
			X = 0,
			Z = 0,
			Inset = 0,
		},
		Stage = "Fly",
		Due = now,
		Pulse = now,
		Count = 0,
		Reported = velocity,
	}
	report(arc, velocity)
	fly(arcs, context, arc, motion)
	table.insert(arcs.List, arc)
	local oldest = arcs.List[1]
	if #arcs.List > Config.ArcLimit and oldest.Stage == "Fly" then
		oldest.Motion.Start = now - math.max(0, oldest.Due - oldest.Motion.Start)
		oldest.Due = now
	end
	return true
end

local function advance(arcs: Arcs, context: Context, arc: Arc, now: number)
	local stage = arc.Stage
	if stage == "Fly" then
		landing(context, arc, now)
	elseif stage == "Splat" then
		slide(arcs, arc, now)
	elseif stage == "Slide" then
		peel(arcs, context, arc, now)
	elseif stage == "Smash" then
		smash(context, arc, now)
	elseif stage == "Sink" then
		context.Npc:Remove(arc.Model)
		arc.Stage = "Done"
	end
end

function Arcs.Step(arcs: Arcs, context: Context, now: number)
	for index = #arcs.List, 1, -1 do
		local arc = arcs.List[index]
		local model = arc.Model
		if not model.Parent or arc.Stage == "Done" then
			table.remove(arcs.List, index)
			continue
		end
		if model:GetAttribute("Mode") == "Held" and arc.Stage == "Fly" then
			local t = now - arc.Motion.Start
			release(context, arc, Toss.Frame(arc.Motion, t), Toss.Velocity(arc.Motion, t), "Caught")
			table.remove(arcs.List, index)
			continue
		end
		if now >= arc.Due then
			advance(arcs, context, arc, now)
		elseif arc.Stage == "Slide" and now - arc.Pulse >= 1 then
			arc.Pulse = now
			local frame = Toss.Frame(arc.Motion, now - arc.Motion.Start)
			context.Fx:Emit(Wire.Goo, frame.Position - arc.Hit.Normal * 1.2, arc.Hit.Normal, 4)
		end
		if arc.Stage == "Fly" and now - arc.Pulse >= 0.1 then
			arc.Pulse = now
			local t = now - arc.Motion.Start
			report(arc, Toss.Velocity(arc.Motion, t))
			place(arc, Toss.Frame(arc.Motion, t))
		elseif arc.Stage == "Smash" and arc.Reported.Magnitude > 0 then
			local speed = arc.Reported.Magnitude
			report(arc, if speed > 50 then arc.Reported * ((speed - 50) / speed) else Vector3.zero)
		end
	end
end

function Arcs.Clear(arcs: Arcs)
	table.clear(arcs.List)
end

return Arcs
