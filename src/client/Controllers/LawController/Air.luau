--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage.Law.Kit)
local Seated = require(ReplicatedStorage.Sandbox.Seated)

type Rig = {
	Model: Model,
	Parts: { BasePart },
	Offsets: { CFrame },
	Slump: { [number]: CFrame },
	Kinds: { number },
	Body: { BasePart },
	Glass: { BasePart },
	Red: { BasePart },
	Blue: { BasePart },
	Shaft: Beam?,
	Reach: Attachment?,
}
type View = {
	Box: BasePart,
	Rig: Rig?,
	Retry: number,
	Base: CFrame,
	From: CFrame,
	Spin: number,
	State: string,
	Dirty: boolean,
	Stage: number,
	Level: number,
	Canopy: boolean,
	Pilot: boolean,
	Crash: string,
	Land: Vector3,
	Began: number,
	Until: number,
	Target: number,
	Spot: Vector3?,
	Glide: Vector3?,
	Gap: number,
	Voice: Sound?,
	Smoke: { any },
	Connection: RBXScriptConnection,
}
export type State = {
	Controllers: { [string]: any },
	Root: Folder,
	Views: { [BasePart]: View },
	Free: { Rig },
	Parts: { BasePart },
	Frames: { CFrame },
	BlinkAt: number,
	Blink: boolean,
	VoiceAt: number,
	Near: { View },
}

local Air = {}
local entry = Kit.Helicopter
local bright =
	table.freeze({ LightRed = Color3.fromRGB(255, 60, 50), LightBlue = Color3.fromRGB(70, 130, 255) })
local dim = table.freeze({ LightRed = Color3.fromRGB(96, 26, 24), LightBlue = Color3.fromRGB(28, 46, 100) })
local soot = Color3.fromRGB(30, 28, 27)
local glass = Color3.fromRGB(196, 222, 238)
local bank = CFrame.Angles(math.rad(-5), 0, math.rad(-11))
local reach, voices = 520, 2
local plumes = table.freeze({ { Recipe = "Smoke", Rate = 6 }, { Recipe = "Embers", Rate = 5 } })
local kinds: { [string]: number } = table.freeze({ Rotor = 2, TailRotor = 3, Spot = 4 })
local slump = CFrame.Angles(-0.8, 0, 0.3)
local lean = CFrame.Angles(-0.1, 0, 0)
local lampWidth, poolWidth = 1.4, 18
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.IgnoreWater = true
local unlit: { Instance } = {}

function Air.New(controllers: { [string]: any }): State
	local root = Instance.new("Folder")
	root.Name = "LawVisuals"
	root.Parent = workspace
	return {
		Controllers = controllers,
		Root = root,
		Views = {},
		Free = {},
		Parts = {},
		Frames = {},
		BlinkAt = 0,
		Blink = false,
		VoiceAt = 0,
		Near = {},
	}
end

local function shaft(host: BasePart): (Beam, Attachment)
	local from = Instance.new("Attachment")
	from.Parent = host
	local tip = Instance.new("Attachment")
	tip.Parent = workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, tip
	beam.Width0, beam.Width1 = lampWidth, poolWidth
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Color = ColorSequence.new(Color3.fromRGB(226, 238, 255))
	beam.Transparency = NumberSequence.new(0.62, 0.94)
	beam.Parent = host
	return beam, tip
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

local function crew(rig: Rig)
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local dummy = rigs and rigs:FindFirstChild("Dummy")
	local hips = dummy and dummy:FindFirstChild("LowerTorso")
	local seats = entry.Seats
	if not dummy or not dummy:IsA("Model") or not hips or not hips:IsA("BasePart") or not seats then
		return
	end
	for index, seat in seats do
		local base = CFrame.new(seat + Vector3.new(0, hips.Size.Y / 2, 0))
		for name, frame in Seated.Frames(dummy, base * lean) do
			local source = dummy:FindFirstChild(name)
			if not source or not source:IsA("BasePart") then
				continue
			end
			local copy = source:Clone()
			for _, child in copy:GetChildren() do
				if
					not (child:IsA("SurfaceAppearance") or child:IsA("Decal") or child:IsA("DataModelMesh"))
				then
					child:Destroy()
				end
			end
			still(copy)
			copy.CastShadow = false
			copy.Parent = rig.Model
			table.insert(rig.Parts, copy)
			table.insert(rig.Offsets, frame)
			table.insert(rig.Kinds, 0)
			if index == 1 and not Seated.Legs[name] then
				rig.Slump[#rig.Parts] = base * slump * base:Inverse() * frame
			end
		end
	end
end

local function forge(): Rig?
	local folder = ReplicatedStorage:FindFirstChild("LawModels")
	local source = folder and folder:FindFirstChild("Helicopter")
	if not source or not source:IsA("Model") then
		return nil
	end
	local roles: { [string]: string } = {}
	local centers: { [string]: Vector3 } = {}
	for _, part in entry.Parts do
		roles[part.Name], centers[part.Name] = part.Role, part.Center
	end
	local model = source:Clone()
	local pivot = model:GetPivot()
	local rig: Rig = {
		Model = model,
		Parts = {},
		Offsets = {},
		Slump = {},
		Kinds = {},
		Body = {},
		Glass = {},
		Red = {},
		Blue = {},
		Shaft = nil,
		Reach = nil,
	}
	local shift = Vector3.zero
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and roles[part.Name] == "Body" then
			shift = centers[part.Name] - pivot:PointToObjectSpace(part.Position)
		end
	end
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		still(part)
		local role = roles[part.Name]
		table.insert(rig.Parts, part)
		table.insert(rig.Offsets, pivot:ToObjectSpace(part.CFrame) + shift)
		table.insert(rig.Kinds, kinds[role] or 0)
		part.Material = Enum.Material.SmoothPlastic
		part.CastShadow = role == "Body"
		part.Color = if role == "Glass" then glass else Color3.new(1, 1, 1)
		part.Transparency = if role == "Glass" then 0.6 else 0
		if role == "Body" then
			table.insert(rig.Body, part)
		elseif role == "Glass" then
			table.insert(rig.Glass, part)
		elseif role == "LightRed" then
			table.insert(rig.Red, part)
		elseif role == "LightBlue" then
			table.insert(rig.Blue, part)
		elseif role == "Spot" then
			rig.Shaft, rig.Reach = shaft(part)
		end
	end
	crew(rig)
	return rig
end

local function lamps(rig: Rig, red: boolean, blue: boolean)
	for _, part in rig.Red do
		part.Material = if red then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if red then bright.LightRed else dim.LightRed
	end
	for _, part in rig.Blue do
		part.Material = if blue then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if blue then bright.LightBlue else dim.LightBlue
	end
end

local function smoke(state: State, view: View, rig: Rig, level: number)
	if level == view.Level then
		return
	end
	view.Level = level
	local fx = state.Controllers.FxController
	for _, slot in view.Smoke do
		fx:Free(slot)
	end
	table.clear(view.Smoke)
	local host = rig.Body[1] or rig.Parts[1]
	for index = 1, level do
		local plume = plumes[index]
		local slot = fx:Hold(plume.Recipe, host, nil, plume.Rate)
		if slot then
			table.insert(view.Smoke, slot)
		end
	end
end

local function paint(state: State, view: View, rig: Rig)
	local crashing = view.State == "Crash"
	local color = view.Box:GetAttribute("Paint")
	local shade = if crashing and view.Crash == "Fall"
		then soot
		elseif typeof(color) == "Color3" then color
		else Color3.new(1, 1, 1)
	for _, part in rig.Body do
		part.Color = shade
	end
	for _, part in rig.Glass do
		part.Transparency = if view.Canopy then 0.6 else 1
	end
	if crashing then
		lamps(rig, false, false)
	end
	smoke(state, view, rig, if crashing then 2 else view.Stage)
	local beam = rig.Shaft
	if beam then
		beam.Enabled = view.State == "Fly"
	end
end

local function refresh(state: State, view: View)
	local box = view.Box
	view.Dirty = false
	local mode = box:GetAttribute("State")
	local was = view.State
	view.State = if type(mode) == "string" then mode else "Fly"
	local stage = box:GetAttribute("Stage")
	view.Stage = if type(stage) == "number" then stage else 0
	view.Canopy = box:GetAttribute("Canopy") ~= false
	view.Pilot = box:GetAttribute("Pilot") ~= false
	local target = box:GetAttribute("Target")
	view.Target = if type(target) == "number" then target else 0
	local spot = box:GetAttribute("Spot")
	view.Spot = if typeof(spot) == "Vector3" then spot else nil
	if view.State == "Crash" and was ~= "Crash" then
		local kind, land, finish =
			box:GetAttribute("Crash"), box:GetAttribute("Land"), box:GetAttribute("Until")
		view.Crash = if type(kind) == "string" then kind else "Fall"
		view.Land = if typeof(land) == "Vector3" then land else view.Base.Position - Vector3.yAxis * 60
		view.Began = workspace:GetServerTimeNow()
		view.Until = if type(finish) == "number" then finish else view.Began + 2.4
		view.From = view.Base
	end
	if view.Rig then
		paint(state, view, view.Rig)
	end
end

local function rest(box: BasePart): CFrame
	return box.CFrame * CFrame.new(-entry.Center)
end

function Air.Bind(state: State, box: BasePart)
	if box:GetAttribute("Air") ~= true or state.Views[box] then
		return
	end
	local base = rest(box)
	local view: View = {
		Box = box,
		Rig = nil,
		Retry = 0,
		Base = base,
		From = base,
		Spin = 0,
		State = "Fly",
		Dirty = true,
		Stage = 0,
		Level = 0,
		Canopy = true,
		Pilot = true,
		Crash = "Fall",
		Land = base.Position,
		Began = 0,
		Until = 0,
		Target = 0,
		Spot = nil,
		Glide = nil,
		Gap = math.huge,
		Voice = nil,
		Smoke = {},
		Connection = nil :: any,
	}
	view.Connection = box.AttributeChanged:Connect(function()
		view.Dirty = true
	end)
	state.Views[box] = view
end

function Air.Release(state: State, box: BasePart)
	local view = state.Views[box]
	if not view then
		return
	end
	state.Views[box] = nil
	view.Connection:Disconnect()
	if view.Voice then
		state.Controllers.AudioController:Stop(view.Voice)
		view.Voice = nil
	end
	local rig = view.Rig
	if rig then
		smoke(state, view, rig, 0)
		lamps(rig, false, false)
		rig.Model.Parent = nil
		table.insert(state.Free, rig)
	end
end

local function adopt(state: State, view: View, clock: number): Rig?
	if clock < view.Retry then
		return nil
	end
	view.Retry = clock + 1
	local rig = table.remove(state.Free) or forge()
	if rig then
		view.Rig = rig
		view.Base = rest(view.Box)
		view.Level = 0
		paint(state, view, rig)
		rig.Model.Parent = state.Root
	end
	return rig
end

local function fall(view: View, now: number)
	local span = math.max(view.Until - view.Began, 0.1)
	local t = math.clamp((now - view.Began) / span, 0, 1)
	local from, land = view.From, view.Land
	local start = from.Position
	local position = Vector3.new(
		start.X + (land.X - start.X) * t,
		start.Y + (land.Y - start.Y) * t * t,
		start.Z + (land.Z - start.Z) * t
	)
	local elapsed = t * span
	local yaw, pitch, roll = 0, 0, 0
	if view.Crash == "Spin" then
		yaw, roll = elapsed * (4 + elapsed * 2.2), math.sin(elapsed * 3) * 0.3
	elseif view.Crash == "Dive" then
		yaw, pitch, roll = elapsed * 0.6, -1 * t, 0.5 * t
	else
		yaw, pitch, roll = elapsed * 2.4, -0.35 * t, math.sin(elapsed * 4) * 0.6
	end
	view.Base = CFrame.new(position)
		* from.Rotation
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(pitch, 0, roll)
end

local function aim(view: View, rig: Rig, from: Vector3): CFrame?
	local tip = rig.Reach
	local glide = view.Glide
	local player = if view.Target ~= 0 and not glide then Players:GetPlayerByUserId(view.Target) else nil
	local character = player and player.Character
	local root = character and character.PrimaryPart
	local goal = if glide then glide elseif root then root.Position - Vector3.yAxis * 2.5 else nil
	if not tip or not goal or view.State ~= "Fly" then
		return nil
	end
	local span = goal - from
	unlit[1], unlit[2] = character or view.Box, view.Box
	solid.FilterDescendantsInstances = unlit
	local hit = workspace:Raycast(from, span, solid)
	local length = span.Magnitude
	local lit = if hit and length > 1 then hit.Distance / length else 1
	tip.WorldPosition = if hit then hit.Position else goal
	local beam = rig.Shaft
	local width = lampWidth + (poolWidth - lampWidth) * lit
	if beam and math.abs(beam.Width1 - width) > 0.05 then
		beam.Width1 = width
	end
	return CFrame.lookAt(from, goal)
end

local function pose(state: State, view: View, rig: Rig, count: number): number
	local parts, frames = state.Parts, state.Frames
	local base = view.Base
	local limp = not view.Pilot
	for index, part in rig.Parts do
		local offset = if limp then rig.Slump[index] or rig.Offsets[index] else rig.Offsets[index]
		local frame = base * offset
		local kind = rig.Kinds[index]
		if kind == 2 then
			frame *= CFrame.Angles(0, view.Spin, 0)
		elseif kind == 3 then
			frame *= CFrame.Angles(view.Spin, 0, 0)
		elseif kind == 4 then
			frame = aim(view, rig, frame.Position) or frame
		end
		count += 1
		parts[count], frames[count] = part, frame
	end
	return count
end

local function sound(state: State, eye: Vector3)
	local audio = state.Controllers.AudioController
	local near = state.Near
	table.clear(near)
	for _, view in state.Views do
		view.Gap = (view.Base.Position - eye).Magnitude
		if view.Rig and view.Gap < reach then
			table.insert(near, view)
		end
	end
	table.sort(near, function(a: View, b: View): boolean
		return a.Gap < b.Gap
	end)
	for _, view in state.Views do
		local rig = view.Rig
		local kept = rig ~= nil and (table.find(near, view) or voices + 1) <= voices
		if kept and rig and not view.Voice then
			view.Voice = audio:Drone("Law/Chopper", rig.Body[1] or rig.Parts[1], 1, 1)
		elseif not kept and view.Voice then
			audio:Stop(view.Voice)
			view.Voice = nil
		end
	end
end

function Air.Step(state: State, dt: number, clock: number)
	if next(state.Views) == nil then
		return
	end
	local now = workspace:GetServerTimeNow()
	local count = 0
	local flip = clock >= state.BlinkAt
	if flip then
		state.BlinkAt = clock + 0.22
		state.Blink = not state.Blink
	end
	for _, view in state.Views do
		if view.Dirty then
			refresh(state, view)
		end
		local rig = view.Rig or adopt(state, view, clock)
		if not rig then
			continue
		end
		if view.State == "Crash" then
			fall(view, now)
			view.Spin += dt * (if view.Crash == "Fall" then 14 else 38)
		else
			view.Base = view.Base:Lerp(rest(view.Box) * bank, 1 - math.exp(-5 * dt))
			view.Spin += dt * 38
		end
		local spot = view.Spot
		view.Glide = if spot then (view.Glide or spot):Lerp(spot, 1 - math.exp(-1.6 * dt)) else nil
		count = pose(state, view, rig, count)
		if flip and view.State ~= "Crash" then
			lamps(rig, state.Blink, not state.Blink)
		end
	end
	local parts, frames = state.Parts, state.Frames
	for index = #parts, count + 1, -1 do
		parts[index], frames[index] = nil, nil
	end
	if count > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local camera = workspace.CurrentCamera
	if camera and clock >= state.VoiceAt then
		state.VoiceAt = clock + 0.5
		sound(state, camera.CFrame.Position)
	end
end

function Air.Destroy(state: State)
	for box in state.Views do
		Air.Release(state, box)
	end
	for _, rig in state.Free do
		if rig.Reach then
			rig.Reach:Destroy()
		end
		rig.Model:Destroy()
	end
	table.clear(state.Free)
	state.Root:Destroy()
end

return Air
