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
	TextSize: (number | () -> number)?,
	Font: Font?,
	Color: (Color3 | () -> Color3)?,
	Transparency: (number | () -> number)?,
	XAlignment: Enum.TextXAlignment?,
	YAlignment: Enum.TextYAlignment?,
	Wrapped: boolean?,
	RichText: boolean?,
	Outlined: boolean?,
	Visible: (boolean | () -> boolean)?,
	ZIndex: number?,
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
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
		Interactable = false,
		Text = props.Text,
		TextSize = props.TextSize or Theme.TextSize.Body,
		FontFace = props.Font or Theme.Fonts.Bold,
		TextColor3 = props.Color or Theme.Colors.Text,
		TextTransparency = props.Transparency,
		TextXAlignment = props.XAlignment or Enum.TextXAlignment.Left,
		TextYAlignment = props.YAlignment or Enum.TextYAlignment.Center,
		TextWrapped = props.Wrapped ~= false,
		TextTruncate = if props.Wrapped == false then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None,
		RichText = props.RichText == true,
		[1] = if props.Outlined
			then {
				create("UIStroke")({
					Color = Theme.Colors.Outline,
					Thickness = Theme.StrokeThickness,
					Transparency = props.Transparency,
				}),
			}
			else nil,
	})
end

return Label
