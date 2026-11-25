--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Crowd = {}
local megaphone = Config.Megaphone
local capeColors = {
	Color3.fromRGB(190, 30, 40),
	Color3.fromRGB(30, 70, 190),
	Color3.fromRGB(230, 180, 30),
	Color3.fromRGB(40, 150, 70),
}

local function shout(
	context: Context,
	player: Player,
	range: number,
	order: number,
	charged: boolean,
	origin: Vector3,
	direction: Vector3
)
	local npcs = context.Services.NpcService
	local found: { { Model: Model, Distance: number, Torso: BasePart } } = {}
	for _, model in Query.Bodies(context) do
		local torso = Query.Torso(context, model)
		local distance = torso and Fields.Cone(origin, direction, torso.Position, range, megaphone.HalfAngle)
		if torso and distance then
			table.insert(found, { Model = model, Distance = distance, Torso = torso })
		end
	end
	table.sort(found, function(a, b)
		return a.Distance < b.Distance
	end)
	local name = megaphone.Orders[order]
	local stamp = workspace:GetServerTimeNow()
	for index, entry in found do
		if index > megaphone.Targets then
			break
		end
		local model = entry.Model
		model:SetAttribute("Order", name)
		model:SetAttribute("OrderAt", stamp)
		model:SetAttribute("OrderBy", player.UserId)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if name == "Jump" and humanoid and model:GetAttribute("Mode") ~= "Down" then
			humanoid.Jump = true
		end
		if charged and index <= 4 then
			local push = (direction + Vector3.new(0, 0.2, 0)).Unit * megaphone.Push * 40
			npcs:Hit(entry.Torso, Body.Blunt, 0, entry.Torso.Position, push, player)
		end
	end
	context.Fx(
		Gadgets.Fx.Shout,
		player.Character,
		origin,
		Vector3.new(order, if charged then 1 else 0, 0),
		player
	)
end

local function attach(context: Context, model: Model, name: string, part: Part, offset: CFrame): boolean
	local torso = model:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") or model:FindFirstChild(name, true) then
		return false
	end
	part.Name = name
	part.Anchored = false
	part.Massless = true
	part.CFrame = torso.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = torso, part
	weld.Parent = part
	part.Parent = torso
	local _ = context
	return true
end

local function cape(context: Context, model: Model)
	local count = #context.Capes
	local color = capeColors[count % #capeColors + 1]
	local cloth = Query.Part(context, "Cape", Vector3.new(2, 2.8, 0.08), color, Enum.Material.Fabric)
	if
		not attach(
			context,
			model,
			"Cape",
			cloth,
			CFrame.new(0, -0.6, 0.62) * CFrame.Angles(math.rad(12), 0, 0)
		)
	then
		cloth:Destroy()
		return
	end
	if #context.Capes >= Config.Cape.Global then
		local oldest = table.remove(context.Capes, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	table.insert(context.Capes, cloth)
	model:SetAttribute("Cape", true)
	cloth.Destroying:Once(function()
		if model.Parent then
			model:SetAttribute("Cape", nil)
		end
	end)
	context.Fx(Gadgets.Fx.Strap, model, cloth.Position, Vector3.zero, nil)
end

function Crowd.Sign(context: Context, model: Model): boolean
	local board = Query.Part(
		context,
		"KickMe",
		Vector3.new(1.4, 0.9, 0.06),
		Color3.fromRGB(245, 242, 230),
		Enum.Material.SmoothPlastic
	)
	if not attach(context, model, "KickMe", board, CFrame.new(0, 0.1, 0.56)) then
		board:Destroy()
		return false
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(140, 90)
	gui.LightInfluence = 1
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "KICK ME"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(30, 30, 30)
	label.Parent = gui
	gui.Parent = board
	if #context.Signs >= Config.Sign.Global then
		local oldest = table.remove(context.Signs, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	table.insert(context.Signs, board)
	model:SetAttribute("KickMe", true)
	board.Destroying:Once(function()
		if model.Parent then
			model:SetAttribute("KickMe", nil)
		end
	end)
	context.Fx(Gadgets.Fx.Strap, model, board.Position, Vector3.zero, nil)
	return true
end

function Crowd.Unsign(context: Context, model: Model)
	for index = #context.Signs, 1, -1 do
		local board = context.Signs[index]
		if board:IsDescendantOf(model) then
			table.remove(context.Signs, index)
			board:Destroy()
		end
	end
end

function Crowd.Hit(
	context: Context,
	player: Player,
	tool: Types.Tool,
	part: BasePart,
	_point: Vector3,
	_direction: Vector3
)
	if not Query.Timer(context, player, tool.Key, tool.Cooldown * 0.7) then
		return
	end
	local model = context.Services.NpcService:Find(part)
	if not model then
		return
	end
	if tool.Key == "Cape" then
		cape(context, model)
	elseif tool.Key == "Sign" then
		Crowd.Sign(context, model)
	end
end

function Crowd.Use(
	context: Context,
	player: Player,
	tool: Types.Tool,
	verb: number,
	_target: Instance?,
	point: Vector3,
	direction: Vector3
)
	local root = Query.Root(player)
	if tool.Key ~= "Megaphone" or verb ~= Gadgets.Verbs.Order or not root then
		return
	end
	local order = math.round(point.X)
	if order < 1 or order > #megaphone.Orders or direction.Magnitude < 0.5 then
		return
	end
	if not Query.Timer(context, player, "Megaphone", tool.Cooldown * 0.7) then
		return
	end
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	shout(context, player, tool.Range, order, point.Y >= megaphone.Charge, origin, direction.Unit)
end

function Crowd.Step(context: Context, _dt: number, _now: number)
	for index = #context.Signs, 1, -1 do
		local board = context.Signs[index]
		local holder = board.Parent and board.Parent.Parent
		if not board.Parent then
			table.remove(context.Signs, index)
		elseif holder and holder:IsA("Model") and holder:GetAttribute("Ragdoll") == true then
			table.remove(context.Signs, index)
			board:Destroy()
		end
	end
	for index = #context.Capes, 1, -1 do
		if not context.Capes[index].Parent then
			table.remove(context.Capes, index)
		end
	end
end

function Crowd.Clear(context: Context)
	for _, item in context.Signs do
		item:Destroy()
	end
	for _, item in context.Capes do
		item:Destroy()
	end
	table.clear(context.Signs)
	table.clear(context.Capes)
end

return Crowd
