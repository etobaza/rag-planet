--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local InnardParts = require(ReplicatedStorage.Sandbox.InnardParts)
local Innards = require(ReplicatedStorage.Sandbox.Innards)
local Theme = require(script.Parent.Parent.Parent.Theme)

local create = Vide.create

export type Reading = {
	Parts: { [string]: string },
	Lost: { [string]: boolean },
	Anatomy: string,
}

export type Ping = { Part: string, Stamp: number }

export type Props = {
	Reading: () -> Reading?,
	Size: UDim2,
	Ping: (() -> Ping?)?,
}

type Piece = { Part: BasePart, Slot: number, Mesh: string, Shown: string }
type Stage = {
	Body: Model,
	Bones: Model,
	Organs: Model,
	Parts: { [string]: BasePart },
	Pieces: { Piece },
	Painted: { [string]: string },
	Base: { [string]: Color3 },
	Aspect: number,
	Camera: CFrame,
}

local fov = 4
local margin = 1.03
local armSpread = math.rad(12)
local legSpread = math.rad(4)
local lostFade = 0.84
local boneFade = 0.08
local faintFade = 0.62
local faintHurtFade = 0.2
local ambient = Color3.fromRGB(205, 205, 205)
local light = Color3.fromRGB(120, 120, 120)
local lightDirection = Vector3.new(0, -0.6, 1).Unit
local hidden = "x"
local white = Color3.new(1, 1, 1)

local partNames = {
	"Head",
	"UpperTorso",
	"LowerTorso",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
}
local sides = { { Name = "Right", Sign = 1 }, { Name = "Left", Sign = -1 } }
local chains = { { "UpperArm", "LowerArm", "Hand" }, { "UpperLeg", "LowerLeg", "Foot" } }
local faint: { [string]: boolean } = {
	Skull = true,
	Ribcage = true,
	SpineUpper = true,
	SpineLower = true,
	LeftCollarbone = true,
	RightCollarbone = true,
	LeftBlade = true,
	RightBlade = true,
	Pelvis = true,
}
local partColors: { [string]: Color3 } = {
	Ok = Color3.fromRGB(90, 95, 102),
	Hurt = Color3.fromRGB(138, 88, 34),
	Bad = Color3.fromRGB(154, 70, 18),
	Gone = Color3.fromRGB(154, 70, 18),
}

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
end

local function stance(frames: { [string]: CFrame }, parts: { [string]: BasePart })
	for _, side in sides do
		for _, chain in chains do
			local key = side.Name .. chain[1]
			local upper, part = frames[key], parts[key]
			if upper and part then
				local arm = chain[1] == "UpperArm"
				local pivot = upper.Position + upper.UpVector * (part.Size.Y / 2)
				if not arm then
					pivot += upper.RightVector * (side.Sign * part.Size.X / 2)
				end
				local turn = CFrame.new(pivot)
					* CFrame.Angles(0, 0, side.Sign * (if arm then armSpread else legSpread))
					* CFrame.new(-pivot)
				for _, name in chain do
					local link = side.Name .. name
					if frames[link] then
						frames[link] = turn * frames[link]
					end
				end
			end
		end
	end
end

local function frame(parts: { [string]: BasePart }): (number, CFrame)
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	for _, part in parts do
		local at, half = part.CFrame, part.Size / 2
		local x, y, z = at.XVector, at.YVector, at.ZVector
		local wide = math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z
		local tall = math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z
		x0, x1 = math.min(x0, at.X - wide), math.max(x1, at.X + wide)
		y0, y1 = math.min(y0, at.Y - tall), math.max(y1, at.Y + tall)
	end
	local centre = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, 0)
	local distance = (y1 - y0) / 2 * margin / math.tan(math.rad(fov / 2))
	return (x1 - x0) / (y1 - y0), CFrame.lookAt(centre - Vector3.new(0, 0, distance), centre)
end

local function piece(stage: Stage, index: number, code: string): Piece?
	local slot = Innards.Slots[index]
	local host = stage.Parts[slot.Host]
	if not host then
		return nil
	end
	local part, offset, mesh = InnardParts.Make(slot, 1, code)
	part.Anchored = true
	part.CFrame = host.CFrame * offset
	part.Parent = if slot.Kind == "Bone" then stage.Bones else stage.Organs
	return { Part = part, Slot = index, Mesh = mesh, Shown = "" }
end

local function build(): Stage?
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local source = rigs and rigs:FindFirstChild("Dummy")
	if not (source and source:IsA("Model")) then
		return nil
	end
	local clone = source:Clone()
	local torso = clone:FindFirstChild("UpperTorso")
	local root = if torso and torso:IsA("BasePart") then torso.CFrame else clone:GetPivot()
	local parts: { [string]: BasePart } = {}
	local frames: { [string]: CFrame } = {}
	for _, name in partNames do
		local part = clone:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			parts[name] = part
			frames[name] = root:ToObjectSpace(part.CFrame)
		end
	end
	stance(frames, parts)
	local body = Instance.new("Model")
	body.Name = "Body"
	for name, part in parts do
		part:ClearAllChildren()
		quiet(part)
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
		part.CFrame = frames[name]
		part.Parent = body
	end
	clone:Destroy()
	local bones = Instance.new("Model")
	bones.Name = "Bones"
	local organs = Instance.new("Model")
	organs.Name = "Organs"
	local aspect, camera = frame(parts)
	local stage: Stage = {
		Body = body,
		Bones = bones,
		Organs = organs,
		Parts = parts,
		Pieces = {},
		Painted = {},
		Base = {},
		Aspect = aspect,
		Camera = camera,
	}
	for index = 1, #Innards.Slots do
		local made = piece(stage, index, Innards.Ok)
		if made then
			table.insert(stage.Pieces, made)
		end
	end
	return stage
end

local function fade(slot: Innards.Slot, code: string): number
	if slot.Kind ~= "Bone" then
		return 0
	elseif faint[slot.Piece] then
		return if code == Innards.Ok then faintFade else faintHurtFade
	end
	return boneFade
end

local function paint(stage: Stage, reading: Reading)
	for name, part in stage.Parts do
		local lost = reading.Lost[name] == true
		local level = if lost then hidden else reading.Parts[name] or "Ok"
		if stage.Painted[name] ~= level then
			stage.Painted[name] = level
			stage.Base[name] = partColors[level] or partColors.Ok
			part.Color = stage.Base[name]
			part.Transparency = if lost then lostFade else 0
		end
	end
	for position, item in stage.Pieces do
		local slot = Innards.Slots[item.Slot]
		local code = Innards.Read(reading.Anatomy, item.Slot)
		local shown = if reading.Lost[slot.Host] then hidden else code
		if shown == item.Shown then
			continue
		end
		if shown ~= hidden and Innards.Mesh(slot.Piece, code) ~= item.Mesh then
			local fresh = piece(stage, item.Slot, code)
			if fresh then
				item.Part:Destroy()
				stage.Pieces[position] = fresh
				item = fresh
			end
		end
		item.Shown = shown
		item.Part.Color = InnardParts.Color(slot.Kind, code)
		item.Part.Transparency = if shown == hidden then 1 else fade(slot, code)
	end
end

local function project(stage: Stage, point: Vector3): Vector2
	local offset = stage.Camera:PointToObjectSpace(point)
	local half = math.tan(math.rad(fov / 2)) * math.max(-offset.Z, 1e-3)
	return Vector2.new(0.5 + offset.X / (half * stage.Aspect) * 0.5, 0.5 - offset.Y / half * 0.5)
end

local function Figure(props: Props): GuiObject
	local stage: Stage? = nil
	local release: thread? = nil
	local aspect = Vide.source(0.5)
	local cameras: { Camera } = {}

	local function view(name: string, order: number): ViewportFrame
		local camera = create("Camera")({ Name = "Camera", FieldOfView = fov }) :: Camera
		table.insert(cameras, camera)
		return create("ViewportFrame")({
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			CurrentCamera = camera,
			Ambient = ambient,
			LightColor = light,
			LightDirection = lightDirection,
			ZIndex = order,
			[1] = { camera },
		}) :: ViewportFrame
	end
	local body = view("Body", 1)
	local bones = view("Bones", 2)
	local organs = view("Organs", 3)

	local function drop()
		local current = stage
		if current then
			stage = nil
			current.Body:Destroy()
			current.Bones:Destroy()
			current.Organs:Destroy()
		end
	end

	local function ready(): Stage?
		if stage then
			return stage
		end
		local made = build()
		if made then
			stage = made
			made.Body.Parent = body
			made.Bones.Parent = bones
			made.Organs.Parent = organs
			for _, camera in cameras do
				camera.CFrame = made.Camera
			end
			aspect(made.Aspect)
		end
		return made
	end

	Vide.effect(function()
		local reading = props.Reading()
		if release then
			task.cancel(release)
			release = nil
		end
		if reading then
			local current = ready()
			if current then
				paint(current, reading)
			end
		elseif stage then
			release = task.delay(Theme.Motion.CacheSeconds, function()
				release = nil
				drop()
			end)
		end
	end)
	Vide.cleanup(function()
		if release then
			task.cancel(release)
		end
		drop()
	end)

	local wave, waveTween = VideRipple.useTween(1, { duration = 0.6, easing = "quadOut" })
	local pinged = Vide.source(nil :: string?)
	local ringAt = Vide.source(Vector2.new(0.5, 0.5))
	local seenPing = 0
	local flashed: string? = nil
	local ping = props.Ping
	if ping then
		Vide.effect(function()
			local current = ping()
			if not current or current.Stamp == seenPing then
				return
			end
			local made = ready()
			local part = made and made.Parts[current.Part]
			if made and part then
				seenPing = current.Stamp
				ringAt(project(made, part.Position))
				pinged(current.Part)
				waveTween:setPosition(0)
				waveTween:setGoal(1)
			end
		end)
	end
	Vide.effect(function()
		local name = pinged()
		local amount = (1 - wave()) * 0.85
		local current = stage
		if not current then
			return
		end
		if flashed and flashed ~= name then
			local previous = current.Parts[flashed]
			if previous then
				previous.Color = current.Base[flashed] or partColors.Ok
			end
		end
		flashed = name
		local part = name and current.Parts[name]
		if part and name then
			part.Color = (current.Base[name] or partColors.Ok):Lerp(white, amount)
		end
	end)

	return create("Frame")({
		Name = "Figure",
		Size = props.Size,
		BackgroundTransparency = 1,
		[1] = {
			create("UIAspectRatioConstraint")({ AspectRatio = aspect }),
			body,
			bones,
			organs,
			create("Frame")({
				Name = "Ping",
				AnchorPoint = Vector2.new(0.5, 0.5),
				SizeConstraint = Enum.SizeConstraint.RelativeXX,
				BackgroundTransparency = 1,
				ZIndex = 4,
				Visible = function()
					return wave() < 0.99
				end,
				Position = function()
					local at = ringAt()
					return UDim2.fromScale(at.X, at.Y)
				end,
				Size = function()
					local span = 0.12 + 0.38 * wave()
					return UDim2.fromScale(span, span)
				end,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					create("UIStroke")({ Color = white, Thickness = 2, Transparency = wave }),
				},
			}),
		},
	})
end

return Figure
