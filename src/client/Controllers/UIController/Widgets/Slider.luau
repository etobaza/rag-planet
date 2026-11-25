--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Value: () -> number,
	Min: number,
	Max: number,
	Step: number,
	Changed: (value: number) -> (),
	Name: string?,
	Size: (UDim2 | () -> UDim2)?,
	LayoutOrder: number?,
	Disabled: (() -> boolean)?,
}

local function Slider(props: Props): GuiObject
	local dragging: InputObject? = nil
	local track: GuiObject? = nil

	local function ratio(): number
		return math.clamp((props.Value() - props.Min) / (props.Max - props.Min), 0, 1)
	end

	local function apply(x: number)
		local bar = track
		if not bar then
			return
		end
		local t = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
		local value = props.Min + math.round(t * (props.Max - props.Min) / props.Step) * props.Step
		if value ~= Vide.untrack(props.Value) then
			props.Changed(value)
		end
	end

	local function nudge(direction: number)
		local value = math.clamp(Vide.untrack(props.Value) + direction * props.Step, props.Min, props.Max)
		props.Changed(value)
	end

	Vide.cleanup(UserInputService.InputChanged:Connect(function(input: InputObject)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or (input == dragging and input.UserInputType == Enum.UserInputType.Touch)
			)
		then
			apply(input.Position.X)
		end
	end))
	Vide.cleanup(UserInputService.InputEnded:Connect(function(input: InputObject)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end))

	local bar = create("TextButton")({
		Name = props.Name or "Slider",
		Size = props.Size or UDim2.new(1, 0, 0, 44),
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
		Text = "",
		Interactable = function()
			return props.Disabled == nil or not props.Disabled()
		end,
		InputBegan = function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dragging = input
				apply(input.Position.X)
			elseif input.KeyCode == Enum.KeyCode.DPadLeft then
				nudge(-1)
			elseif input.KeyCode == Enum.KeyCode.DPadRight then
				nudge(1)
			end
		end,
		[1] = {
			create("Frame")({
				Name = "Track",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.new(1, 0, 0, 8),
				BackgroundColor3 = Theme.Colors.Text,
				BackgroundTransparency = Theme.Transparency.Track,
				BorderSizePixel = 0,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					create("Frame")({
						Name = "Fill",
						Size = function()
							return UDim2.fromScale(ratio(), 1)
						end,
						BackgroundColor3 = Theme.Colors.Accent,
						BorderSizePixel = 0,
						[1] = { create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) },
					}),
					create("Frame")({
						Name = "Knob",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = function()
							return UDim2.fromScale(ratio(), 0.5)
						end,
						Size = UDim2.fromOffset(24, 24),
						BackgroundColor3 = Theme.Colors.Selected,
						BorderSizePixel = 0,
						[1] = { create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) },
					}),
				},
			}),
		},
	})
	track = bar
	return bar
end

return Slider
