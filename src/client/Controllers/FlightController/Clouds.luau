--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Clouds)
local Planet = require(ReplicatedStorage.Config.Planet)
local Images = require(ReplicatedStorage.Assets.Images)
local Field = require(ReplicatedStorage.World.Clouds)
local Flight = require(ReplicatedStorage.World.Flight)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local Geometry = require(script.Parent.Geometry)
local Pace = require(script.Parent.Pace)

type Cloud = {
	Key: number,
	X: number,
	Z: number,
	Base: number,
	Radius: number,
	Height: number,
	Gap: number,
	Seen: number,
	Slot: Slot?,
}
type Puff = {
	Board: BillboardGui,
	Image: ImageLabel,
	Spot: Attachment,
	Under: boolean,
	Offset: Vector3,
	Span: number,
	Light: number,
	Shown: number,
	Tone: number,
}
type Slot = {
	Part: Part,
	Puffs: { Puff },
	Cloud: Cloud?,
	Center: Vector3,
	Inverse: Vector3,
	Radius: number,
	Near: number,
	Fade: number,
	Goal: number,
	Look: number,
}

local Clouds = {}

local scale = Planet.SurfaceScale
local steps = 16
local frame = 256
local golden = 2.39996
local closeness = 2.4
local memory = 6000

local function tint(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local crownLit, crownShade, crownDusk =
	tint(Config.Colors.CrownLit), tint(Config.Colors.CrownShade), tint(Config.Colors.CrownDusk)
local underLit, underShade, underDusk =
	tint(Config.Colors.UnderLit), tint(Config.Colors.UnderShade), tint(Config.Colors.UnderDusk)
local hazeDay, hazeDusk = tint(Config.Colors.Haze), tint(Config.Colors.HazeDusk)
local vaporDay, vaporDusk = tint(Config.Colors.Vapor), tint(Config.Colors.VaporDusk)

local function nearer(a: Cloud, b: Cloud): boolean
	return a.Gap < b.Gap
end

function Clouds.Create(parent: Instance): (
	view: CFrame,
	east: number,
	south: number,
	distance: number,
	alt: number,
	velocity: Vector3,
	dt: number
) -> number
	local tier = Pace.Tier()
	local capacity, full, far = Config.Slots[tier], Config.Puffs[tier], Config.Far[tier]
	local sun = Lighting:GetSunDirection() * Vector3.new(1, 0, 1)
	sun = if sun.Magnitude > 0.05 then sun.Unit else Vector3.xAxis

	local folder = Instance.new("Folder")
	folder.Name = "Clouds"
	folder.Parent = parent

	local slots: { Slot } = table.create(capacity)
	local free: { Slot } = table.create(capacity)
	for index = 1, capacity do
		local part = Geometry.Part(folder, "Cloud", Vector3.one, Color3.new(1, 1, 1), CFrame.identity)
		part.Transparency = 1
		local slot: Slot = {
			Part = part,
			Puffs = {},
			Cloud = nil,
			Center = Vector3.zero,
			Inverse = Vector3.one,
			Radius = 1,
			Near = 1,
			Fade = 0,
			Goal = 0,
			Look = -1,
		}
		slots[index], free[index] = slot, slot
	end

	local haunt =
		Geometry.Part(folder, "Mist", Vector3.new(260, 180, 260), Color3.new(1, 1, 1), CFrame.identity)
	haunt.Transparency = 1
	local mist = Instance.new("ParticleEmitter")
	ParticleTexture.Apply(mist, Images.Clouds.Mist)
	mist.Enabled, mist.Rate = false, 0
	mist.LightInfluence, mist.LightEmission = 0, 0
	mist.Lifetime = NumberRange.new(0.6, 1.1)
	mist.Speed = NumberRange.new(0, 6)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-10, 10)
	mist.Size = NumberSequence.new(46, 96)
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.7),
		NumberSequenceKeypoint.new(0.7, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Shape = Enum.ParticleEmitterShape.Box
	mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	mist.Parent = haunt

	local known: { [number]: Cloud } = {}
	local bare: { [number]: boolean } = {}
	local stored = 0
	local nearby: { Cloud } = {}
	local level, pass, cursor, clock = 0, 0, 1, Config.Scan
	local horizon = Config.Reach[tier]
	local active, inside = false, false
	local vapor, flow = 0, 0
	local duskStep, dusk, haze = -1, 0, hazeDay

	local function lookup(i: number, j: number): Cloud?
		local key = Field.Key(level, i, j)
		local found = known[key]
		if found or bare[key] then
			return found
		end
		stored += 1
		local present, x, z, base, radius, height = Field.Sample(level, i, j)
		if not present then
			bare[key] = true
			return nil
		end
		local made: Cloud = {
			Key = key,
			X = x,
			Z = z,
			Base = base,
			Radius = radius,
			Height = height,
			Gap = 0,
			Seen = 0,
			Slot = nil,
		}
		known[key] = made
		return made
	end

	local function grow(slot: Slot, index: number): Puff
		local under = index == 3 or index == 4 or (index > 6 and index % 4 == 0)
		local spot = Instance.new("Attachment")
		local board = Instance.new("BillboardGui")
		board.Enabled = false
		board.LightInfluence = 0
		board.ResetOnSpawn = false
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.Image = if index == 1 then Images.Clouds.Whole else Images.Clouds.Puffs
		image.ImageRectSize = Vector2.new(frame, frame)
		image.Parent = board
		board.Parent = spot
		spot.Parent = slot.Part
		return {
			Board = board,
			Image = image,
			Spot = spot,
			Under = under,
			Offset = Vector3.zero,
			Span = 1,
			Light = 0,
			Shown = 0,
			Tone = -1,
		}
	end

	local function shape(slot: Slot, cloud: Cloud)
		local radius = cloud.Radius * scale
		local floor = Flight.Height(cloud.Base)
		local height = Flight.Height(cloud.Base + cloud.Height) - floor
		local center =
			Vector3.new(cloud.X * scale, Planet.RenderHeight + floor + height * 0.5, cloud.Z * scale)
		slot.Cloud, cloud.Slot = cloud, slot
		slot.Center, slot.Radius, slot.Near = center, cloud.Radius, radius * closeness
		slot.Inverse = Vector3.new(1 / radius, 2 / height, 1 / radius)
		slot.Fade, slot.Goal, slot.Look = 0, 1, -1
		slot.Part.CFrame = CFrame.new(center)
		local key = cloud.Key
		local turn = Seeded.Unit(Config.Seed, key, 40) * math.pi * 2
		for index = 1, full do
			local puff = slot.Puffs[index]
			if not puff then
				puff = grow(slot, index)
				slot.Puffs[index] = puff
			end
			local under = puff.Under
			local a = Seeded.Unit(Config.Seed, key, 41 + index * 4)
			local b = Seeded.Unit(Config.Seed, key, 42 + index * 4)
			local c = Seeded.Unit(Config.Seed, key, 43 + index * 4)
			local away = if index == 1 then 0 elseif index == 2 then 0.15 else 0.3 + 0.5 * a
			local angle = turn + index * golden
			local wide: number, tall: number, lift: number
			if index == 1 then
				wide, tall, lift = radius * 2.7, radius * 2.7, -0.05 * height
			elseif under then
				wide = radius * (1.1 + 0.4 * b)
				tall, lift = wide * 0.8, -0.3 * height
			else
				wide = radius * (0.95 + 0.45 * b) * (1 - 0.3 * away)
				tall, lift = wide, height * (0.45 * c * (1 - away) - 0.15)
			end
			local offset = Vector3.new(math.cos(angle) * away * radius, lift, math.sin(angle) * away * radius)
			local facing = (offset.X * sun.X + offset.Z * sun.Z) / radius
			local light = if index == 1
				then 0.65
				else math.clamp(0.55 + 0.7 * facing + (if under then -0.1 else 0.25 * c), 0, 1)
			local cell = Seeded.Int(Config.Seed, key, 44 + index * 4, 0, 15)
			puff.Offset, puff.Span, puff.Light = offset, wide, light
			puff.Shown, puff.Tone = 0, -1
			puff.Spot.Position = offset
			puff.Board.Enabled = false
			puff.Board.Size = UDim2.fromScale(wide, tall)
			puff.Board.Brightness = if under then 1 else 1 + Config.Glow * light * light
			puff.Image.ImageRectOffset = Vector2.new(cell % 4 * frame, cell // 4 * frame)
			puff.Image.Rotation = if index == 1 then 0 else (c - 0.5) * Config.Tilt
		end
	end

	local function release(slot: Slot)
		local cloud = slot.Cloud
		if cloud and cloud.Slot == slot then
			cloud.Slot = nil
		end
		slot.Cloud, slot.Goal = nil, 0
		for _, puff in slot.Puffs do
			if puff.Shown > 0 then
				puff.Shown = 0
				puff.Board.Enabled = false
			end
		end
		table.insert(free, slot)
	end

	local function retire(slot: Slot)
		local cloud = slot.Cloud
		if cloud and cloud.Slot == slot then
			cloud.Slot = nil
		end
		slot.Goal = 0
	end

	local function paint(
		slot: Slot,
		alpha: number,
		detail: number,
		tone: number,
		bias: number,
		hazed: number,
		eye: Vector3?
	)
		for index, puff in slot.Puffs do
			local solid = alpha * (if index > far then detail else 1)
			if eye and solid > 0 then
				local gap = (eye - slot.Center - puff.Offset).Magnitude / puff.Span
				solid *= math.clamp((gap - Config.Melt[1]) / (Config.Melt[2] - Config.Melt[1]), 0, 1)
			end
			local shown = math.round(solid * Config.Solid[if puff.Under then 2 else 1] * steps)
			if shown ~= puff.Shown then
				if shown == 0 then
					puff.Board.Enabled = false
				else
					puff.Image.ImageTransparency = 1 - shown / steps
					if puff.Shown == 0 then
						puff.Board.Enabled = true
					end
				end
				puff.Shown = shown
			end
			if shown > 0 and puff.Tone ~= tone then
				puff.Tone = tone
				local light = math.clamp(puff.Light + bias, 0, 1)
				local lit = if puff.Under
					then underShade:Lerp(underLit, light):Lerp(underDusk, dusk)
					else crownShade:Lerp(crownLit, light):Lerp(crownDusk, dusk)
				puff.Image.ImageColor3 = lit:Lerp(haze, hazed)
			end
		end
	end

	local function survey(east: number, south: number)
		if stored > memory then
			table.clear(known)
			table.clear(bare)
			stored = 0
			for _, slot in slots do
				local cloud = slot.Cloud
				if cloud and cloud.Slot == slot then
					known[cloud.Key] = cloud
					stored += 1
				end
			end
		end
		pass += 1
		cursor = 1
		table.clear(nearby)
		local cell = Field.Cell(level)
		local reach = math.min(Config.Reach[tier] * 2 ^ level, Config.MaxReach)
		for i = math.floor((east - reach) / cell), math.floor((east + reach) / cell) do
			for j = math.floor((south - reach) / cell), math.floor((south + reach) / cell) do
				local cloud = lookup(i, j)
				if cloud then
					local gap = math.sqrt((cloud.X - east) ^ 2 + (cloud.Z - south) ^ 2) - cloud.Radius
					if gap < reach then
						cloud.Gap = gap
						table.insert(nearby, cloud)
					end
				end
			end
		end
		table.sort(nearby, nearer)
		horizon = reach
		if #nearby > capacity then
			horizon = math.max(nearby[capacity + 1].Gap, cell)
			for index = #nearby, capacity + 1, -1 do
				nearby[index] = nil
			end
		end
		for _, cloud in nearby do
			cloud.Seen = pass
		end
		for _, slot in slots do
			local cloud = slot.Cloud
			if cloud and slot.Goal == 1 and cloud.Seen ~= pass then
				retire(slot)
			end
		end
	end

	return function(
		view: CFrame,
		east: number,
		south: number,
		distance: number,
		alt: number,
		velocity: Vector3,
		dt: number
	): number
		debug.profilebegin("Perigee clouds")
		local eye = view.Position
		local presence = math.min(
			math.clamp((Flight.Reach(alt) - Config.WrapMargin - distance) / Config.WrapFade, 0, 1),
			math.clamp((Planet.FrameRadius - Config.FrameMargin - distance) / Config.FrameFade, 0, 1),
			math.clamp((Config.Ceiling - alt) / Config.CeilingFade, 0, 1)
		)
		local soak = 0
		if presence <= 0 then
			if active then
				active = false
				table.clear(nearby)
				for _, slot in slots do
					if slot.Cloud then
						release(slot)
					end
				end
			end
		else
			local step =
				math.round(math.clamp(math.log(math.max(1000, alt) / 1000) / math.log(190), 0, 1) * 10)
			if step ~= duskStep then
				duskStep, dusk = step, Config.Dusk * step / 10
				haze = hazeDay:Lerp(hazeDusk, dusk)
				mist.Color = ColorSequence.new(vaporDay:Lerp(vaporDusk, dusk))
			end
			local rung = Field.Level(alt, level)
			if rung ~= level or not active then
				level, active, clock = rung, true, Config.Scan
				for _, slot in slots do
					if slot.Cloud and slot.Goal == 1 then
						retire(slot)
					end
				end
			end
			clock += dt
			if clock >= Config.Scan then
				clock = 0
				survey(east, south)
			end
			local budget = Config.Assign[tier]
			while budget > 0 and cursor <= #nearby and #free > 0 do
				local cloud = nearby[cursor]
				cursor += 1
				if not cloud.Slot then
					shape(table.remove(free) :: Slot, cloud)
					budget -= 1
				end
			end

			local veil = presence * (1 - Config.Veil * vapor)
			local near = Config.Detail[tier] * 2 ^ level
			local band = horizon * Config.Rim
			local pace = dt / Config.Fade
			for _, slot in slots do
				if not slot.Cloud then
					continue
				end
				if slot.Fade ~= slot.Goal then
					slot.Fade = math.clamp(slot.Fade + (if slot.Goal > slot.Fade then pace else -pace), 0, 1)
				end
				local offset = eye - slot.Center
				local span = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
				local flat = span / scale - slot.Radius
				local rim = math.clamp((horizon - flat) / band, 0, 1)
				if slot.Goal == 0 and (slot.Fade <= 0 or rim <= 0) then
					release(slot)
					continue
				end
				local depth = (offset * slot.Inverse).Magnitude
				soak = math.max(soak, math.clamp((1 - depth) * Config.Soak, 0, 1) * presence * slot.Fade)
				local alpha = rim * slot.Fade * veil
				local detail = math.clamp((near - flat) / (near * 0.5), 0, 1)
				local hazed = math.round(math.clamp(flat / horizon, 0, 1) ^ 2 * 8)
				local toward = if span > 1 then -(offset.X * sun.X + offset.Z * sun.Z) / span else 0
				local shade = math.round(toward * math.clamp(flat / slot.Radius, 0, 1) * 2)
				local tone = (shade + 2) * 1000 + hazed * 20 + duskStep
				local look = math.round(alpha * 64) * 100000 + math.round(detail * 8) * 10000 + tone
				local close = offset.Magnitude < slot.Near
				if close or look ~= slot.Look then
					slot.Look = if close then -1 else look
					paint(
						slot,
						alpha,
						detail,
						tone,
						-0.12 * shade,
						Config.Haze * hazed / 8,
						if close then eye else nil
					)
				end
			end
		end

		vapor += (soak - vapor) * (1 - math.exp(-dt * 5))
		if vapor < 0.01 and soak <= 0 then
			vapor = 0
		end
		local speed = velocity.Magnitude
		local rate = if vapor > 0.05
			then math.round(Config.Mist.Rate[tier] * vapor * math.clamp(speed / Config.Mist.Speed, 0.25, 1))
			else 0
		if rate ~= flow then
			flow = rate
			mist.Rate, mist.Enabled = rate, rate > 0
		end
		if rate > 0 or soak > 0 then
			local lead =
				math.clamp(speed * scale * Config.Mist.Ahead, Config.Mist.Lead[1], Config.Mist.Lead[2])
			haunt.CFrame = CFrame.new(eye + (if speed > 1 then velocity.Unit else view.LookVector) * lead)
		end
		if soak > 0.3 and not inside then
			inside = true
			if speed > Config.Mist.Punch then
				mist:Emit(Config.Mist.Burst[tier])
			end
		elseif soak < 0.1 then
			inside = false
		end
		debug.profileend()
		return vapor
	end
end

return Clouds
