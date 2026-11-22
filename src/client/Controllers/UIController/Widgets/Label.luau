--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Text: string | () -> string,
	Name: string?,
	Size: (UDim2 | () -> UDim2)?,
	Position: (UDim2 | () -> UDim2)?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	AutomaticSize: Enum.AutomaticSize?,
	TextSize: number?,
	Font: Font?,
	Color: (Color3 | () -> Color3)?,
	XAlignment: Enum.TextXAlignment?,
	Wrapped: boolean?,
	RichText: boolean?,
	Outlined: boolean?,
	Visible: (boolean | () -> boolean)?,
}

local function Label(props: Props): GuiObject
	return create("TextLabel")({
		Name = props.Name or "Label",
		Size = props.Size or UDim2.fromScale(1, 0),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		AutomaticSize = props.AutomaticSize or Enum.AutomaticSize.Y,
		Visible = props.Visible,
		BackgroundTransparency = 1,
		Text = props.Text,
		TextSize = props.TextSize or Theme.TextSize.Body,
		FontFace = props.Font or Theme.Fonts.Body,
		TextColor3 = props.Color or Theme.Colors.Text,
		TextXAlignment = props.XAlignment or Enum.TextXAlignment.Left,
		TextWrapped = props.Wrapped ~= false,
		TextTruncate = if props.Wrapped == false then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None,
		RichText = props.RichText == true,
		[1] = {
			create("UIStroke")({
				Enabled = props.Outlined == true,
				Color = Theme.Colors.Outline,
				Thickness = Theme.StrokeThickness,
			}),
		},
	})
end

return Label
