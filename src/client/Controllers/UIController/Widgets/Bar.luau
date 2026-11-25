--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Value: () -> number,
	Name: string?,
	Size: (UDim2 | () -> UDim2)?,
	Position: (UDim2 | () -> UDim2)?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Color: (Color3 | () -> Color3)?,
	Visible: (boolean | () -> boolean)?,
}

local function Bar(props: Props): GuiObject
	local fill, tween = VideRipple.useTween(math.clamp(Vide.untrack(props.Value), 0, 1), {
		duration = Theme.Motion.BarSeconds,
		easing = "quadOut",
	})
	Vide.effect(function()
		tween:setGoal(math.clamp(props.Value(), 0, 1))
	end)
	return create("Frame")({
		Name = props.Name or "Bar",
		Size = props.Size or UDim2.new(1, 0, 0, 8),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		Visible = props.Visible,
		BackgroundColor3 = Theme.Colors.Text,
		BackgroundTransparency = Theme.Transparency.Track,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("Frame")({
				Name = "Fill",
				Size = function()
					return UDim2.fromScale(fill(), 1)
				end,
				BackgroundColor3 = props.Color or Theme.Colors.Accent,
				BorderSizePixel = 0,
				[1] = { create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) },
			}),
		},
	})
end

return Bar
