--!strict

local Materials = require(script.Parent.Materials)
local PropTypes = require(script.Parent.Types)

type Saved = PropTypes.Saved
type Piece = PropTypes.Piece
type Breakable = PropTypes.Breakable

local Pieces = {}

local cores = { Stump = true, Body = true, Base = true, Chassis = true, Stairs = true, Hoist = true }

function Pieces.Snapshot(part: BasePart): Saved
	return {
		Part = part,
		Parent = part.Parent :: Instance,
		CFrame = part.CFrame,
		Anchored = part.Anchored,
		Transparency = part.Transparency,
		CanCollide = part.CanCollide,
		CanQuery = part.CanQuery,
		CanTouch = part.CanTouch,
		Group = part.CollisionGroup,
		Color = part.Color,
	}
end

function Pieces.Restore(list: { Saved })
	for _, saved in list do
		local part = saved.Part
		part.Anchored = true
		part.Parent = saved.Parent
		part.CFrame = saved.CFrame
		part.Transparency = saved.Transparency
		part.CanCollide = saved.CanCollide
		part.CanQuery = saved.CanQuery
		part.CanTouch = saved.CanTouch
		part.CollisionGroup = saved.Group
		part.Color = saved.Color
	end
	for _, saved in list do
		saved.Part.Anchored = saved.Anchored
		if not saved.Anchored then
			saved.Part.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

function Pieces.Hide(list: { Saved })
	for _, saved in list do
		local part = saved.Part
		part.Anchored = true
		part.Transparency = 1
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
end

function Pieces.Release(list: { Saved }, folder: Instance)
	for _, saved in list do
		local part = saved.Part
		part.CanTouch = false
		if saved.CanCollide then
			part.CollisionGroup = "SandboxDebris"
		end
		part.Parent = folder
	end
	for _, saved in list do
		saved.Part.Anchored = false
	end
end

function Pieces.Tint(list: { Saved }, color: Color3, alpha: number)
	for _, saved in list do
		if saved.Transparency < 1 then
			saved.Part.Color = saved.Color:Lerp(color, alpha)
		end
	end
end

local function corners(part: BasePart, space: CFrame, low: Vector3, high: Vector3): (Vector3, Vector3)
	local half = part.Size / 2
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				local point =
					space:PointToObjectSpace(part.CFrame:PointToWorldSpace(half * Vector3.new(x, y, z)))
				low = low:Min(point)
				high = high:Max(point)
			end
		end
	end
	return low, high
end

local function weld(main: BasePart, part: BasePart)
	if part:FindFirstChild("PieceWeld") then
		return
	end
	local joint = Instance.new("WeldConstraint")
	joint.Name = "PieceWeld"
	joint.Part0 = main
	joint.Part1 = part
	joint.Parent = part
end

local function volumeOf(parts: { BasePart }): number
	local total = 0
	for _, part in parts do
		total += part.Size.X * part.Size.Y * part.Size.Z
	end
	return total
end

function Pieces.Collect(model: Model, owner: Breakable, health: number?): { Piece }
	local root = model.PrimaryPart
	local space = if root then root.CFrame else model:GetPivot()
	local order: { string } = {}
	local visuals: { [string]: { BasePart } } = {}
	local boxes: { [string]: { BasePart } } = {}
	for _, child in model:GetChildren() do
		if not child:IsA("BasePart") or child == root then
			continue
		end
		local boxOwner = child:GetAttribute("Owner")
		if type(boxOwner) == "string" then
			local list = boxes[boxOwner] or {}
			boxes[boxOwner] = list
			table.insert(list, child)
		else
			local list = visuals[child.Name]
			if not list then
				list = {}
				visuals[child.Name] = list
				table.insert(order, child.Name)
			end
			table.insert(list, child)
		end
	end
	local pieces: { Piece } = {}
	for _, name in order do
		local parts = visuals[name]
		table.sort(parts, function(a: BasePart, b: BasePart)
			return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z
		end)
		local main = parts[1]
		local saved: { Saved } = {}
		local hits: { BasePart } = {}
		local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
		for index, part in parts do
			if index > 1 then
				weld(main, part)
			end
			low, high = corners(part, space, low, high)
			table.insert(saved, Pieces.Snapshot(part))
			if part.CanQuery then
				table.insert(hits, part)
			end
		end
		local owned = boxes[name]
		if owned then
			for _, box in owned do
				table.insert(saved, Pieces.Snapshot(box))
				if box.CanQuery then
					table.insert(hits, box)
				end
			end
		end
		local tagged = main:GetAttribute("Material")
		local material = if type(tagged) == "string" then tagged else Materials.FromEnum(main.Material.Name)
		local max = health or Materials.PieceHealth(material, volumeOf(parts))
		table.insert(pieces, {
			Name = name,
			Main = main,
			Parts = saved,
			Hits = hits,
			Material = material,
			Max = max,
			Health = max,
			Broken = false,
			Loose = false,
			Core = cores[name] == true,
			Low = low,
			High = high,
			Below = {},
			Above = {},
			Near = {},
			Ground = low.Y < 0.6,
			Heat = 0,
			Burning = false,
			Frozen = 0,
			Acid = 0,
			Carves = 0,
			Owner = owner,
			Touched = 0,
			LastHit = 0,
			LastAmount = 0,
		})
	end
	Pieces.Link(pieces)
	return pieces
end

local function overlap(a: Piece, b: Piece, pad: number): boolean
	return a.Low.X < b.High.X + pad
		and b.Low.X < a.High.X + pad
		and a.Low.Z < b.High.Z + pad
		and b.Low.Z < a.High.Z + pad
end

function Pieces.Link(pieces: { Piece })
	for _, a in pieces do
		for _, b in pieces do
			if a == b then
				continue
			end
			local touching = overlap(a, b, 0.6) and a.Low.Y < b.High.Y + 0.6 and b.Low.Y < a.High.Y + 0.6
			if touching then
				table.insert(a.Near, b)
			end
			if math.abs(a.Low.Y - b.High.Y) < 0.6 and overlap(a, b, -0.1) then
				table.insert(a.Below, b)
				table.insert(b.Above, a)
			end
		end
	end
	for _, piece in pieces do
		if not piece.Ground and #piece.Below == 0 then
			for _, other in piece.Near do
				if (other.Low + other.High).Y < (piece.Low + piece.High).Y + 0.1 or other.Core then
					table.insert(piece.Below, other)
					table.insert(other.Above, piece)
				end
			end
		end
	end
end

function Pieces.Center(piece: Piece): Vector3
	return piece.Main.Position
end

function Pieces.Supported(piece: Piece): boolean
	if piece.Ground or piece.Core then
		return true
	end
	for _, below in piece.Below do
		if not below.Broken and not below.Loose then
			return true
		end
	end
	return #piece.Below == 0
end

return Pieces
