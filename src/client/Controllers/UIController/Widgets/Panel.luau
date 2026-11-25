--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Name: string?,
	Size: (UDim2 | () -> UDim2)?,
	Position: (UDim2 | () -> UDim2)?,
	AnchorPoint: (Vector2 | () -> Vector2)?,
	LayoutOrder: number?,
	AutomaticSize: Enum.AutomaticSize?,
	Transparency: (number | () -> number)?,
	Color: (Color3 | () -> Color3)?,
	Radius: number?,
	Visible: (boolean | () -> boolean)?,
	ClipsDescendants: boolean?,
	ZIndex: number?,
	Children: { any }?,
}

local function Panel(props: Props): GuiObject
	return create("Frame")({
		Name = props.Name or "Panel",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		AutomaticSize = props.AutomaticSize,
		Visible = props.Visible,
		ClipsDescendants = props.ClipsDescendants,
		ZIndex = props.ZIndex,
		BackgroundColor3 = props.Color or Theme.Colors.Background,
		BackgroundTransparency = props.Transparency or Theme.Transparency.Card,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, props.Radius or Theme.Radius.Medium) }),
			props.Children,
		},
	})
end

return Panel
