--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Cuffs = {}
local config = Config.Cuffs
local steel = Color3.fromRGB(150, 154, 162)
local chainColor = BrickColor.new(Color3.fromRGB(90, 92, 98))
local random = Random.new()

local function open(context: Context, cuff: Types.Cuff)
	local index = table.find(context.Cuffs, cuff)
	if not index then
		return
	end
	table.remove(context.Cuffs, index)
	for _, item in cuff.Parts do
		item:Destroy()
	end
	local model = cuff.Model
	if model.Parent then
		model:SetAttribute("Cuffed", nil)
		model:SetAttribute("Chained", nil)
		context.Fx(Gadgets.Fx.Drop, model, model:GetPivot().Position, Vector3.zero, nil)
	end
end

local function ring(context: Context, hand: BasePart, parts: { Instance }): Attachment
	local band = Query.Part(context, "Cuff", Vector3.new(0.3, 0.75, 0.75), steel, Enum.Material.Metal)
	band.Shape = Enum.PartType.Cylinder
	band.Anchored = false
	band.Massless = true
	band.CFrame = hand.CFrame * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hand, band
	weld.Parent = band
	band.Parent = hand
	table.insert(parts, band)
	local link = Query.Attach(hand, "CuffLink", Vector3.new(0, 0.25, 0))
	table.insert(parts, link)
	return link
end

local function post(context: Context, near: Vector3, reach: number): (BasePart?, Vector3)
	local sandbox = Query.Sandbox()
	if not sandbox then
		return nil, Vector3.zero
	end
	local best, bestDistance, at = nil, reach, Vector3.zero
	for _, part in Query.Near({ sandbox }, near, reach, 48) do
		local size = part.Size
		local thin = math.min(size.X, size.Z) <= 3 and size.Y >= 3
		if not part.Anchored or not thin or part:IsDescendantOf(context.Folder) then
			continue
		end
		local relative = part.CFrame:PointToObjectSpace(near)
		local half = size * 0.5
		local clamped = Vector3.new(
			math.clamp(relative.X, -half.X, half.X),
			math.clamp(relative.Y, -half.Y, half.Y),
			math.clamp(relative.Z, -half.Z, half.Z)
		)
		local distance = (part.CFrame:PointToWorldSpace(clamped) - near).Magnitude
		if distance < bestDistance then
			best, bestDistance, at = part, distance, clamped
		end
	end
	return best, at
end

function Cuffs.Hit(
	context: Context,
	player: Player,
	tool: Types.Tool,
	part: BasePart,
	_point: Vector3,
	_direction: Vector3
)
	if not Query.Timer(context, player, "Cuffs", tool.Cooldown * 0.7) then
		return
	end
	local model = context.Services.NpcService:Find(part)
	if not model or model:GetAttribute("Cuffed") then
		return
	end
	local left, right = model:FindFirstChild("LeftHand"), model:FindFirstChild("RightHand")
	if not left or not right or not left:IsA("BasePart") or not right:IsA("BasePart") then
		context.Fx(Gadgets.Fx.Refused, part, part.Position, Vector3.zero, nil)
		return
	end
	local mine: { Types.Cuff } = {}
	for _, cuff in context.Cuffs do
		if cuff.Owner == player then
			table.insert(mine, cuff)
		end
	end
	if #mine >= tool.Limit then
		open(context, mine[1])
	end
	if #context.Cuffs >= config.Global then
		open(context, context.Cuffs[1])
	end
	local parts: { Instance } = {}
	local a = ring(context, left, parts)
	local b = ring(context, right, parts)
	local chain = Instance.new("RopeConstraint")
	chain.Attachment0, chain.Attachment1 = a, b
	chain.Length = config.Chain
	chain.Visible = true
	chain.Color = chainColor
	chain.Thickness = 0.07
	chain.Parent = left
	table.insert(parts, chain)
	local scale = model:GetScale()
	local found, at = post(context, right.Position, config.PostRadius * scale)
	if found then
		local anchor = Query.Attach(found, "CuffPost", at)
		local tether = Instance.new("RopeConstraint")
		tether.Attachment0, tether.Attachment1 = b, anchor
		tether.Length = config.Reach * scale
		tether.Visible = true
		tether.Color = chainColor
		tether.Thickness = 0.08
		tether.Parent = right
		table.insert(parts, anchor)
		table.insert(parts, tether)
		model:SetAttribute("Chained", true)
	end
	model:SetAttribute("Cuffed", if random:NextNumber() < 0.5 then "Front" else "Back")
	table.insert(context.Cuffs, { Owner = player, Model = model, Parts = parts })
	context.Fx(Gadgets.Fx.Grip, right, right.Position, Vector3.zero, nil)
	context.Services.ProgressService:Stunt(player, "Cuff", 1)
end

function Cuffs.Use(
	context: Context,
	player: Player,
	_tool: Types.Tool,
	verb: number,
	target: Instance?,
	_point: Vector3,
	_direction: Vector3
)
	if verb ~= Gadgets.Verbs.Open then
		return
	end
	local model = if target then context.Services.NpcService:Find(target) else nil
	local newest: Types.Cuff? = nil
	for index = #context.Cuffs, 1, -1 do
		local cuff = context.Cuffs[index]
		if model and cuff.Model == model then
			open(context, cuff)
			return
		end
		if cuff.Owner == player then
			newest = newest or cuff
		end
	end
	if newest and not model then
		open(context, newest)
	end
end

function Cuffs.Step(context: Context, _dt: number, _now: number)
	for index = #context.Cuffs, 1, -1 do
		local cuff = context.Cuffs[index]
		if not cuff.Model.Parent then
			table.remove(context.Cuffs, index)
		end
	end
end

function Cuffs.Left(context: Context, player: Player)
	for index = #context.Cuffs, 1, -1 do
		if context.Cuffs[index].Owner == player then
			open(context, context.Cuffs[index])
		end
	end
end

function Cuffs.Clear(context: Context)
	for index = #context.Cuffs, 1, -1 do
		open(context, context.Cuffs[index])
	end
end

return Cuffs
