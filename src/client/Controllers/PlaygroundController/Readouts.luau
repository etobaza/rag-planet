--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.UIController.Theme)
local Label = require(script.Parent.Parent.UIController.Widgets.Label)
local Plaque = require(script.Parent.Parent.UIController.Widgets.Plaque)

type Readout = { Value: Vide.Source<number>, Stop: () -> () }

local Readouts = {}
local create = Vide.create
local scores: { [Model]: Readout } = {}
local numbers: { [Model]: Readout } = {}
local plateSize = Vector2.new(8, 3.4)
local plateLift = 2.6

local function grouped(value: number): string
	local digits = tostring(math.floor(math.abs(value)))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	formatted = string.gsub(formatted, "^,", "")
	return if value < 0 then "-" .. formatted else formatted
end

local function pop(value: () -> number): () -> number
	local scale, spring = VideRipple.useSpring(1, { frequency = 4, dampingRatio = 0.45 })
	local last = Vide.untrack(value)
	Vide.effect(function()
		local current = value()
		if current ~= last then
			last = current
			spring:setPosition(1.3)
			spring:setGoal(1)
		end
	end)
	return scale
end

local function scoreFace(value: () -> number): { Instance }
	local scale = pop(value)
	return {
		create("Frame")({
			Name = "Panel",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Colors.Background,
			BackgroundTransparency = Theme.Transparency.Window,
			[1] = {
				create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
				create("UIStroke")({
					Color = Theme.Colors.Gold,
					Thickness = 3,
					Transparency = 0.2,
				}),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Label({
					Name = "Title",
					Text = "SCORE",
					TextSize = Theme.TextSize.Caption,
					Font = Theme.Fonts.Bold,
					Color = Theme.Colors.TextMuted,
					XAlignment = Enum.TextXAlignment.Center,
					LayoutOrder = 1,
				}),
				create("TextLabel")({
					Name = "Value",
					Size = UDim2.new(1, 0, 0, Theme.TextSize.Display),
					BackgroundTransparency = 1,
					Interactable = false,
					Text = function()
						return grouped(value())
					end,
					TextSize = Theme.TextSize.Display,
					FontFace = Theme.Fonts.Heavy,
					TextColor3 = Theme.Colors.Gold,
					LayoutOrder = 2,
					[1] = {
						create("UIScale")({ Scale = scale }),
					},
				}),
			},
		}),
	}
end

local function stencil(value: () -> number): Instance
	return create("TextLabel")({
		Name = "Number",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Interactable = false,
		Text = function()
			return `#{math.floor(value())}`
		end,
		TextSize = Theme.TextSize.Display,
		FontFace = Theme.Fonts.Heavy,
		TextColor3 = Theme.Colors.Text,
		TextTransparency = 0.1,
		[1] = {
			create("UIStroke")({
				Color = Theme.Colors.Outline,
				Thickness = Theme.StrokeThickness,
				Transparency = 0.4,
			}),
		},
	})
end

local function forget(list: { [Model]: Readout }, model: Model)
	local readout = list[model]
	if readout then
		list[model] = nil
		readout.Stop()
	end
end

function Readouts.Score(model: Model)
	local value = model:GetAttribute("Score")
	local current = scores[model]
	if type(value) ~= "number" then
		forget(scores, model)
		return
	elseif current then
		current.Value(value)
		return
	end
	local box, size = model:GetBoundingBox()
	local source = Vide.source(value)
	scores[model] = {
		Value = source,
		Stop = Plaque({
			Name = "ScorePlate",
			Parent = model,
			CFrame = box * CFrame.new(0, size.Y / 2 + plateLift, 0),
			Size = plateSize,
			PixelsPerStud = 20,
			Faces = { Enum.NormalId.Front, Enum.NormalId.Back },
			MaxDistance = 260,
			Render = function()
				return scoreFace(source)
			end,
		}),
	}
end

function Readouts.Number(model: Model)
	local value = model:GetAttribute("Number")
	local current = numbers[model]
	local beam = model:FindFirstChild("Beam")
	if type(value) ~= "number" or not beam or not beam:IsA("BasePart") then
		forget(numbers, model)
		return
	elseif current then
		current.Value(value)
		return
	end
	local source = Vide.source(value)
	local surfaces: { Instance } = {}
	local stop = Vide.mount(function()
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			table.insert(
				surfaces,
				create("SurfaceGui")({
					Name = "BeamNumber",
					Face = face,
					SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
					PixelsPerStud = 24,
					LightInfluence = 1,
					MaxDistance = 240,
					ResetOnSpawn = false,
					Active = false,
					[1] = { stencil(source) },
				})
			)
		end
		return surfaces
	end, beam)
	numbers[model] = {
		Value = source,
		Stop = function()
			stop()
			for _, surface in surfaces do
				surface:Destroy()
			end
		end,
	}
end

function Readouts.Forget(model: Model)
	forget(scores, model)
	forget(numbers, model)
end

function Readouts.Clear()
	for model in scores do
		forget(scores, model)
	end
	for model in numbers do
		forget(numbers, model)
	end
end

return Readouts
