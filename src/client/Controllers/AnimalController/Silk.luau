--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Rigs = require(script.Parent.Rigs)
local Types = require(script.Parent.Types)

type View = Types.View
type State = {
	Web: BasePart?,
	Cocoons: { BasePart },
	Line: Beam,
	Top: BasePart,
	Ids: { number },
	Text: string,
}

local Silk = {}
local hide = CFrame.new(0, -1e5, 0)
local white = Color3.fromRGB(236, 234, 226)

function Silk.Setup(view: View, library: Rigs.Library)
	local anchor = view.Anchor
	local model = view.Rig.Model
	local scale = view.Rig.Scale
	local web: BasePart? = nil
	local center = anchor and anchor:GetAttribute("Web")
	local size = anchor and anchor:GetAttribute("PenSize")
	local frame = anchor and anchor:GetAttribute("PenFrame")
	if typeof(center) == "Vector3" and typeof(size) == "Vector3" and typeof(frame) == "CFrame" then
		local piece = Rigs.Pieces.Web
		local stretch = Vector3.new(math.max(10, size.X - 2), 4 + 0.2, math.max(10, size.Z - 2))
		local part = Rigs.Piece(library, piece.Mesh, stretch, piece.Color, nil, nil)
		part.Name = "Web"
		part.Transparency = if part:IsA("MeshPart") then 0.15 else 0.6
		part.CastShadow = false
		part.CFrame = CFrame.new(center.X, center.Y + stretch.Y * (1.97 / 4.33), center.Z) * frame.Rotation
		part.Parent = model
		web = part
	end
	local cocoons: { BasePart } = {}
	for index = 1, Animals.Kinds.Spider.Numbers.Cocoons + 1 do
		local piece = Rigs.Pieces.Cocoon
		local part = Rigs.Piece(library, piece.Mesh, piece.Size, white, nil, Enum.PartType.Ball)
		part.Name = `Cocoon{index}`
		part.Material = Enum.Material.Fabric
		part.CastShadow = false
		part.CFrame = hide
		part.Parent = model
		cocoons[index] = part
	end
	local top = Instance.new("Part")
	top.Name = "SilkTop"
	top.Size = Vector3.one * 0.2
	top.Transparency = 1
	top.Anchored = true
	top.CanCollide, top.CanQuery, top.CanTouch = false, false, false
	top.Parent = model
	local upper = Instance.new("Attachment")
	upper.Parent = top
	local abdomen = view.Rig.Parts[view.Rig.Index.Abdomen or 1]
	local lower = Instance.new("Attachment")
	lower.Position = Vector3.new(0, 0, abdomen.Size.Z * 0.45)
	lower.Parent = abdomen
	local line = Instance.new("Beam")
	line.Attachment0 = lower
	line.Attachment1 = upper
	line.Width0, line.Width1 = 0.12 * scale, 0.12 * scale
	line.Color = ColorSequence.new(white)
	line.Transparency = NumberSequence.new(0.15)
	line.FaceCamera = true
	line.Segments = 1
	line.Enabled = false
	line.Parent = top
	local state: State = { Web = web, Cocoons = cocoons, Line = line, Top = top, Ids = {}, Text = "" }
	view.Extra.Silk = state
end

local function parse(state: State, text: string)
	if text == state.Text then
		return
	end
	state.Text = text
	table.clear(state.Ids)
	for id in string.gmatch(text, "%d+") do
		table.insert(state.Ids, tonumber(id) :: number)
	end
end

local function place(state: State, used: number, model: Model?, growth: number): number
	local torso = model and model:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") or used >= #state.Cocoons then
		return used
	end
	local part = state.Cocoons[used + 1]
	local size = Rigs.Pieces.Cocoon.Size * growth
	if (part.Size - size).Magnitude > 0.05 then
		part.Size = size
	end
	part.CFrame = torso.CFrame * CFrame.new(0, -0.5, 0)
	return used + 1
end

function Silk.Update(view: View, find: (id: number) -> Model?)
	local state: State? = view.Extra.Silk
	local anchor = view.Anchor
	if not state or not anchor then
		return
	end
	local text = anchor:GetAttribute("Cocoons")
	parse(state, if type(text) == "string" then text else "")
	local used = 0
	for _, id in state.Ids do
		used = place(state, used, find(id), 1)
	end
	local victim = view.Victim
	if victim and (view.State == "Wrap" or view.State == "Haul") then
		local growth = if view.State == "Wrap" then math.clamp(view.Elapsed / 2.4, 0.2, 1) else 1
		used = place(state, used, victim, growth)
	end
	for index = used + 1, #state.Cocoons do
		local part = state.Cocoons[index]
		if part.CFrame ~= hide then
			part.CFrame = hide
		end
	end
	local climbing = view.State == "Descend" or view.State == "Haul" or view.State == "Climb"
	state.Line.Enabled = climbing
	if climbing then
		local web = anchor:GetAttribute("Top")
		local height = if type(web) == "number" then web - 4 else view.Root.Y + 10
		local root = view.Root.Position
		state.Top.CFrame = CFrame.new(root.X, height, root.Z)
	end
end

return Silk
