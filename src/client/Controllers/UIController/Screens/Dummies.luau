--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Progress = require(ReplicatedStorage.Config.Progress)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Button = require(script.Parent.Parent.Widgets.Button)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Panel = require(script.Parent.Parent.Widgets.Panel)
local Setting = require(script.Parent.Parent.Widgets.Setting)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(181, 88, 30), Color3.fromRGB(146, 69, 23))
local bodyTypes = { "Standard", "Slim", "Stocky", "Short", "Tall", "Blocky", "Mixed" }
local faces = { "Own", "Random", "Named" }

local function unpack(packed: any): Color3
	if type(packed) ~= "number" then
		return Progress.OutfitSwatches[1]
	end
	return Color3.fromRGB(packed // 65536 % 256, packed // 256 % 256, packed % 256)
end

local function preview(context: Types.Context, outfit: () -> Color3): GuiObject
	local camera = create("Camera")({ FieldOfView = 30 }) :: Camera
	local model: Model? = nil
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
	local function paint(color: Color3)
		if model then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "Head" and part.Name ~= "HumanoidRootPart" then
					part.Color = color
				end
			end
		end
	end
	Vide.effect(function()
		local open = context.IsOpen()
		if release then
			task.cancel(release)
			release = nil
		end
		if open and not model then
			local rigs = ReplicatedStorage:FindFirstChild("Rigs")
			local source = rigs and rigs:FindFirstChild("Dummy")
			if source and source:IsA("Model") then
				local clone = source:Clone()
				local box, size = clone:GetBoundingBox()
				camera.CFrame = CFrame.lookAt(
					box.Position + box.LookVector * size.Y * 1.9 + Vector3.new(0, size.Y * 0.1, 0),
					box.Position
				)
				clone.Parent = viewport
				model = clone
				paint(Vide.untrack(outfit))
			end
		elseif not open and model then
			release = task.delay(Theme.Motion.CacheSeconds, function()
				release = nil
				if model then
					model:Destroy()
					model = nil
				end
			end)
		end
	end)
	Vide.effect(function()
		paint(outfit())
	end)
	Vide.cleanup(function()
		if release then
			task.cancel(release)
		end
	end)
	return viewport
end

local Dummies: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local sandbox = context.Controllers.SandboxController
		local saved = context.Data({ "Settings" })
		local function outfit(): Color3
			return unpack(Requests.SettingValue(saved(), "OutfitColor"))
		end
		local skinNames = { "None" }
		for _, skin in Progress.Skins do
			table.insert(skinNames, skin.Key)
		end
		local rows: { any } = {
			create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		}
		local entries: { { any } } = {
			{ "BodyType", "Body type", bodyTypes },
			{ "DummyFace", "Face", faces },
			{ "Fighters", "Fighters come at you" },
			{ "Brawl", "Dummies brawl" },
			{ "Bystanders", "Bystanders react" },
			{ "Armed", "Some are armed" },
			{ "HurtMe", "Dummies can hurt me" },
			{ "CantDie", "Dummies can't die" },
			{ "DummySkin", "Earned skin", skinNames },
		}
		for index, entry in entries do
			table.insert(
				rows,
				Setting({
					Setting = entry[1],
					Text = entry[2],
					Saved = saved,
					Choices = entry[3],
					LayoutOrder = index,
				})
			)
		end
		table.insert(
			rows,
			Setting({
				Setting = "OutfitColor",
				Text = "Outfit",
				Saved = saved,
				Swatches = Progress.OutfitSwatches,
				LayoutOrder = 20,
			})
		)
		table.insert(
			rows,
			Setting({
				Setting = "GooColor",
				Text = "Goo",
				Saved = saved,
				Swatches = Progress.GooSwatches,
				LayoutOrder = 21,
			})
		)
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
							[1] = { preview(context, outfit) },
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
									Activated = function()
										sandbox:Summon()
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
									Activated = function()
										sandbox:Revive()
									end,
								}),
								Button({
									Name = "Clear",
									Text = "Clear mine",
									Icon = "Clear",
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
