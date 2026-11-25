--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Out = require(script.Parent.Out)
local Types = require(script.Parent.Types)

type State = Types.State

local Decor = {}
local voidColor = Color3.fromRGB(150, 90, 255)
local dressRange = 320

local function piece(
	state: State,
	name: string,
	shape: Enum.PartType,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Color = color
	part.Material = material
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	part.Parent = state.Folder
	return part
end

local function oval(
	state: State,
	frame: CFrame,
	color: Color3,
	scale: Vector3,
	transparency: number
): (Part, SpecialMesh)
	local part = piece(state, "Portal", Enum.PartType.Block, color, Enum.Material.Neon)
	part.Size = Vector3.one
	part.Transparency = transparency
	part.CFrame = frame
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = scale
	mesh.Parent = part
	return part, mesh
end

local function dressPortal(state: State, part: BasePart): Types.Dressing
	local slot = (part:GetAttribute("Slot") :: number?) or 1
	local color = Config.Portal.Colors[slot] or Config.Portal.Colors[1]
	local size = Config.Portal.Size
	local rim, rimMesh = oval(
		state,
		part.CFrame * CFrame.new(0, 0, 0.02),
		color,
		Vector3.new(size.X + 0.5, size.Y + 0.5, 0.1),
		0
	)
	local inner, innerMesh = oval(
		state,
		part.CFrame * CFrame.new(0, 0, -0.04),
		color:Lerp(Color3.new(0, 0, 0), 0.55),
		Vector3.new(size.X, size.Y, 0.05),
		0.15
	)
	inner.Material = Enum.Material.SmoothPlastic
	local nozzle = Instance.new("Attachment")
	nozzle.Parent = rim
	local slotFx = Out.Hold(state, "Glints", nozzle, 6)
	local hum = Out.Loop(state, "Gadget", "PortalHum", rim)
	Out.Sound(state, "Gadget", "PortalOpen", part.Position)
	state.Portals[part] = true
	local born = state.Now
	return {
		Kind = "Portal",
		Items = { rim, inner },
		Born = born,
		Stop = function()
			state.Portals[part] = nil
			Out.Free(state, slotFx)
			Out.Stop(state, hum)
		end,
		Animate = function(now: number)
			local t = math.clamp((now - born) / Config.Portal.Open, 0, 1)
			local spring = 1 + math.sin(t * math.pi * 1.5) * (1 - t) * 0.35
			local grow = math.min(1, t * 1.4) * spring
			rimMesh.Scale = Vector3.new((size.X + 0.5) * grow, (size.Y + 0.5) * grow, 0.1)
			innerMesh.Scale = Vector3.new(size.X * grow, size.Y * grow, 0.05)
			return t >= 1
		end,
	}
end

local function dressVoid(state: State, part: BasePart): Types.Dressing
	local core =
		piece(state, "VoidCore", Enum.PartType.Ball, Color3.fromRGB(6, 4, 12), Enum.Material.SmoothPlastic)
	core.Size = Vector3.one * 0.2
	core.CFrame = part.CFrame
	local disc = piece(state, "VoidDisc", Enum.PartType.Cylinder, voidColor, Enum.Material.Neon)
	disc.Transparency = 0.45
	local nozzle = Instance.new("Attachment")
	nozzle.Parent = core
	local swirl = Out.Hold(state, "Swirl", nozzle, 18)
	local hum = Out.Loop(state, "Gadget", "VoidLoop", core)
	Out.Sound(state, "Gadget", "VoidOpen", part.Position)
	Out.Shake(state, 0.55 * Out.Near(state, part.Position, 180))
	state.Fields[part] = { Part = part, Void = true, Candidates = {}, Scanned = 0 }
	local born = state.Now
	local center = part.Position
	return {
		Kind = "Void",
		Items = { core, disc },
		Born = born,
		Stop = function()
			state.Fields[part] = nil
			Out.Free(state, swirl)
			Out.Stop(state, hum)
		end,
		Animate = function(now: number)
			local t = math.clamp((now - born) / Config.Void.Grow, 0, 1)
			local size = Config.Void.Core * (1 - (1 - t) ^ 3) + math.sin(now * 6) * 0.15
			core.Size = Vector3.one * math.max(0.2, size)
			disc.Size = Vector3.new(0.1, size * 2.6, size * 2.6)
			disc.CFrame = CFrame.new(center) * CFrame.Angles(0, now * 2.4, math.rad(90) + math.sin(now) * 0.2)
			return false
		end,
	}
end

local function dressFire(state: State, part: BasePart): Types.Dressing
	local nozzle = Instance.new("Attachment")
	nozzle.Parent = part
	local flames = Out.Hold(state, "Flames", nozzle, 14)
	local crackle = Out.Loop(state, "Element", "Fire", part)
	return {
		Kind = "Fire",
		Items = { nozzle },
		Born = state.Now,
		Stop = function()
			Out.Free(state, flames)
			Out.Stop(state, crackle)
		end,
	}
end

local function dressBalloon(state: State, part: BasePart): Types.Dressing
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.one * 0.1
	mesh.Parent = part
	Out.Sound(state, "Gadget", "Inflate", part)
	local born = state.Now
	local deflating = part:GetAttributeChangedSignal("Air"):Connect(function()
		local air = math.sqrt(math.max((part:GetAttribute("Air") :: number?) or 1, 0.05))
		mesh.Scale = Vector3.new(air, air * 1.12, air)
	end)
	return {
		Kind = "Balloon",
		Items = { mesh },
		Born = born,
		Stop = function()
			deflating:Disconnect()
		end,
		Animate = function(now: number)
			local t = math.clamp((now - born) / Config.Balloon.Inflate, 0, 1)
			local swell = 1 - (1 - t) ^ 2
			mesh.Scale = Vector3.new(swell, swell * 1.12, swell)
			return t >= 1
		end,
	}
end

local dressers: { [string]: (State, BasePart) -> Types.Dressing } = {
	Portal = dressPortal,
	Void = dressVoid,
	Fire = dressFire,
	Balloon = dressBalloon,
}

local function strip(state: State, item: Instance)
	local dressing = state.Dressed[item]
	if not dressing then
		return
	end
	state.Dressed[item] = nil
	if dressing.Stop then
		dressing.Stop()
	end
	for _, made in dressing.Items do
		made:Destroy()
	end
end

function Decor.Added(state: State, item: Instance)
	if item:IsA("RopeConstraint") then
		state.Ropes[item] = 0
		return
	end
	if not item:IsA("BasePart") then
		return
	end
	local kind = item:GetAttribute("Gadget")
	if kind == "Peel" then
		state.Peels[item] = true
		return
	elseif kind == "Field" then
		state.Fields[item] = { Part = item, Void = false, Candidates = {}, Scanned = 0 }
		return
	end
	local dresser = if type(kind) == "string" then dressers[kind] else nil
	if not dresser then
		return
	end
	local camera = workspace.CurrentCamera
	if
		kind ~= "Portal"
		and kind ~= "Void"
		and camera
		and (camera.CFrame.Position - item.Position).Magnitude > dressRange
	then
		return
	end
	state.Dressed[item] = dresser(state, item)
end

function Decor.Removed(state: State, item: Instance)
	strip(state, item)
	if item:IsA("RopeConstraint") then
		state.Ropes[item] = nil
	end
	if item:IsA("BasePart") then
		state.Peels[item] = nil
		state.Fields[item] = nil
		state.Portals[item] = nil
	end
end

function Decor.Creak(state: State)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for rope, quiet in state.Ropes do
		local a, b = rope.Attachment0, rope.Attachment1
		if state.Now < quiet or not a or not b or not a.Parent or not b.Parent then
			continue
		end
		local middle = (a.WorldPosition + b.WorldPosition) * 0.5
		if (middle - eye).Magnitude > 60 or rope.CurrentDistance < rope.Length * 0.98 then
			continue
		end
		local pa, pb = a.Parent :: BasePart, b.Parent :: BasePart
		local strain = (pa.AssemblyLinearVelocity - pb.AssemblyLinearVelocity).Magnitude
		if strain >= Config.Rope.Creak then
			state.Ropes[rope] = state.Now + 0.8
			Out.Sound(state, "Gadget", "RopeCreak", middle, math.clamp(strain / 30, 0.4, 1))
		end
	end
end

function Decor.Step(state: State)
	for item, dressing in state.Dressed do
		local animate = dressing.Animate
		if animate and animate(state.Now) then
			dressing.Animate = nil
		end
		if not item.Parent then
			strip(state, item)
		end
	end
end

function Decor.Clear(state: State)
	for item in state.Dressed do
		strip(state, item)
	end
end

return Decor
