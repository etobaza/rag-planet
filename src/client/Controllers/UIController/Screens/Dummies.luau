--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Arms = require(ReplicatedStorage.Sandbox.Arms)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Progress = require(ReplicatedStorage.Config.Progress)
local Shapes = require(ReplicatedStorage.Sandbox.Shapes)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Icons = require(script.Parent.Parent.Icons)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local UsePasses = require(script.Parent.Parent.UsePasses)
local Button = require(script.Parent.Parent.Widgets.Button)
local Label = require(script.Parent.Parent.Widgets.Label)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Panel = require(script.Parent.Parent.Widgets.Panel)
local Setting = require(script.Parent.Parent.Widgets.Setting)

local create = Vide.create

type Look = { Shape: string, Head: Color3, Body: Color3 }

local tint = ColorSequence.new(Color3.fromRGB(181, 88, 30), Color3.fromRGB(146, 69, 23))
local shapes: { [string]: Shapes.Shape } = NpcConfig.Shapes :: any
local tallest = 1
for _, shape in shapes do
	tallest = math.max(tallest, shape.Scale)
end
local skinNames = { "None" }
for _, skin in Progress.Skins do
	table.insert(skinNames, skin.Name)
end
local armedNames = { "Clubs", "Any of mine" }
local armedIcons = { "Armed", "Dice" }
for index, name in Arms.FamilyNames do
	table.insert(armedNames, name)
	table.insert(armedIcons, Arms.FamilyIcons[index])
end
for _, tool in Tools.List do
	table.insert(armedNames, tool.Name)
	table.insert(armedIcons, if Icons.Has(tool.Key) then tool.Key else "Armed")
end

local mine: { { any } } = {
	{
		"BodyType",
		"Body type",
		Progress.BodyTypes,
		{ "Standard", "Slim", "Stocky", "Short", "Tall", "Lanky", "BodyMixed" },
	},
	{
		"DummyFace",
		"Face",
		Progress.DummyFaces,
		{ "FaceOwn", "FaceMixed", "Cheery", "Stern", "Sleepy", "WideEyed" },
	},
	{ "DummySkin", "Skin", skinNames },
	{ "OutfitColor", "Outfit" },
	{ "Armed", "Some are armed" },
	{ "ArmedWith", "Armed with", armedNames, armedIcons },
	{ "Bystanders", "Bystanders react" },
	{ "CantDie", "Can't die" },
	{ "Graves", "Bury the dead" },
	{ "KeepBodies", "Keep bodies" },
}
local everyone: { { any } } = {
	{ "Fighters", "Fighters come at you" },
	{ "Brawl", "Dummies brawl" },
	{ "HurtMe", "Dummies can hurt me" },
	{ "GooColor", "Goo" },
}

local function unpack(packed: any): Color3
	if type(packed) ~= "number" then
		return Progress.OutfitSwatches[1]
	end
	return Color3.fromRGB(packed // 65536 % 256, packed // 256 % 256, packed % 256)
end

local function preview(context: Types.Context, look: () -> Look): GuiObject
	local camera = create("Camera")({ FieldOfView = 30 }) :: Camera
	local model: Model? = nil
	local built = ""
	local release: thread? = nil
	local viewport = create("ViewportFrame")({
		Name = "Dummy",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		CurrentCamera = camera,
		Ambient = Color3.fromRGB(140, 140, 150),
		LightDirection = Vector3.new(-1, -1, -0.8),
		[1] = { camera },
	})
	local function paint(current: Look)
		if model then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					part.Color = if part.Name == "Head" then current.Head else current.Body
				end
			end
		end
	end
	local function drop()
		if model then
			model:Destroy()
			model = nil
		end
	end
	local function build(name: string)
		local rigs = ReplicatedStorage:FindFirstChild("Rigs")
		local source = rigs and rigs:FindFirstChild("Dummy")
		if not source or not source:IsA("Model") then
			return
		end
		local box, size = source:GetBoundingBox()
		local shape = shapes[name] or shapes.Standard
		local clone = source:Clone()
		Shapes.Apply(clone, shape)
		if shape.Scale ~= 1 then
			clone:ScaleTo(shape.Scale)
		end
		local after, grown = clone:GetBoundingBox()
		clone:PivotTo(clone:GetPivot() + Vector3.yAxis * ((box.Y - size.Y / 2) - (after.Y - grown.Y / 2)))
		local height = size.Y * tallest
		local focus = box.Position + Vector3.yAxis * (height - size.Y) / 2
		camera.CFrame =
			CFrame.lookAt(focus + box.LookVector * height * 2.1 + Vector3.new(0, height * 0.1, 0), focus)
		clone.Parent = viewport
		model, built = clone, name
	end
	Vide.effect(function()
		local open = context.IsOpen()
		local current = look()
		if release then
			task.cancel(release)
			release = nil
		end
		if open and (not model or built ~= current.Shape) then
			drop()
			build(current.Shape)
			paint(current)
		elseif open then
			paint(current)
		elseif model then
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
	end)
	return viewport
end

local function heading(text: string, order: number): GuiObject
	return Label({
		Name = "Heading",
		Text = string.upper(text),
		Font = Theme.Fonts.Heavy,
		Color = Theme.Colors.Gold,
		TextSize = Theme.TextSize.Caption,
		LayoutOrder = order,
	})
end

local Dummies: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local sandbox = context.Controllers.SandboxController
		local saved = context.Data({ "Settings" })
		local owned = context.Data({ "Cosmetics", "Skins" })
		local function hasSkin(value: number): boolean
			local skin = Progress.Skins[value]
			local flags = owned()
			return value == 0 or (skin ~= nil and type(flags) == "table" and flags[skin.Key] == true)
		end
		local tools = context.Data({ "Tools", "Owned" })
		local passes = UsePasses()
		local function armable(value: number): boolean
			if value <= Arms.ToolOffset then
				return true
			end
			local tool = Tools.Get(value - Arms.ToolOffset)
			local row = tool and Arms.Row(tool.Key)
			if not tool or not row or row.Use == "Bare" then
				return false
			end
			local flags = tools()
			return GameConfig.UnlockAll
				or (type(flags) == "table" and flags[tool.Key] == true)
				or Ladder.PassTool(passes(), tool.Key, tool.Family)
				or (Progress.Unlocks[tool.Key] == 0 and Progress.RobuxOnly[tool.Key] == nil)
		end
		local function look(): Look
			local values = saved()
			local outfit = Requests.SettingValue(values, "OutfitColor")
			local skin = Progress.Skins[Requests.SettingValue(values, "DummySkin") :: number]
			local shape = Progress.BodyTypes[Requests.SettingValue(values, "BodyType") :: number]
				or "Standard"
			local dressed = outfit ~= Progress.SettingByName.OutfitColor.Default
			local body = if dressed or not skin then unpack(outfit) else skin.Color
			return {
				Shape = if shape == "Mixed" then "Standard" else shape,
				Head = if skin then skin.Color else body,
				Body = body,
			}
		end
		local function walking(): boolean
			return sandbox:IsWalking()
		end
		local rows: { any } = {
			create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			heading("My dummies", 0),
			heading("Everyone", 100),
		}
		local function add(entry: { any }, order: number)
			local key = entry[1]
			table.insert(
				rows,
				Setting({
					Setting = key,
					Text = entry[2],
					Saved = saved,
					Choices = entry[3],
					ChoiceIcons = entry[4],
					Swatches = if key == "OutfitColor"
						then Progress.OutfitSwatches
						elseif key == "GooColor" then Progress.GooSwatches
						else nil,
					Allowed = if key == "DummySkin"
						then hasSkin
						elseif key == "ArmedWith" then armable
						else nil,
					Locked = if key == "DummySkin"
						then function()
							for index in Progress.Skins do
								if hasSkin(index) then
									return false
								end
							end
							return true
						end
						else nil,
					LayoutOrder = order,
				})
			)
		end
		for index, entry in mine do
			add(entry, index)
		end
		for index, entry in everyone do
			add(entry, 100 + index)
		end
		return Modal({
			Context = context,
			Title = "Dummies",
			Icon = "Dummies",
			Tint = tint,
			Size = Vector2.new(720, 400),
			Children = {
				create("ScrollingFrame")({
					Name = "Rows",
					Size = UDim2.new(1, -200, 1, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageTransparency = 0.45,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					[1] = {
						create("UIPadding")({ PaddingRight = UDim.new(0, 10) }),
						rows,
					},
				}),
				Panel({
					Name = "PreviewCard",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.new(0, 188, 1, 0),
					Children = {
						create("Frame")({
							Name = "Stage",
							Size = UDim2.new(1, 0, 1, -170),
							BackgroundTransparency = 1,
							[1] = { preview(context, look) },
						}),
						create("Frame")({
							Name = "Actions",
							AnchorPoint = Vector2.new(0, 1),
							Position = UDim2.new(0, 8, 1, -8),
							Size = UDim2.new(1, -16, 0, 160),
							BackgroundTransparency = 1,
							[1] = {
								create("UIListLayout")({
									Padding = UDim.new(0, Theme.Spacing.Small),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								Button({
									Name = "Spawn",
									Text = "Spawn",
									Icon = "Summon",
									Size = UDim2.new(1, 0, 0, 48),
									TextSize = Theme.TextSize.Caption,
									LayoutOrder = 1,
									Disabled = function()
										return not walking()
									end,
									Activated = function()
										sandbox:Summon(true)
										context.Close(context.Name)
									end,
								}),
								Button({
									Name = "Revive",
									Text = "Revive all",
									Icon = "Revive",
									Style = "Secondary",
									Size = UDim2.new(1, 0, 0, 48),
									TextSize = Theme.TextSize.Caption,
									LayoutOrder = 2,
									Disabled = function()
										return not walking()
									end,
									Activated = function()
										sandbox:Revive()
									end,
								}),
								Button({
									Name = "Clear",
									Text = "Clear mine",
									Icon = "ClearMine",
									Style = "Stop",
									Size = UDim2.new(1, 0, 0, 48),
									TextSize = Theme.TextSize.Caption,
									LayoutOrder = 3,
									Activated = function()
										Requests.Sandbox("Clear")
									end,
								}),
							},
						}),
					},
				}),
			},
		})
	end,
}

return Dummies
