--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Icons = require(script.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Icon: string | () -> string,
	Name: string?,
	Size: (UDim2 | () -> UDim2)?,
	Position: (UDim2 | () -> UDim2)?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Color: (Color3 | () -> Color3)?,
	Transparency: (number | () -> number)?,
	Rotation: (number | () -> number)?,
	Visible: (boolean | () -> boolean)?,
	ZIndex: number?,
	SizeConstraint: Enum.SizeConstraint?,
}

local function Icon(props: Props): GuiObject
	local function current(): Icons.Icon
		local name = props.Icon
		return Icons.Get(if type(name) == "function" then name() else name)
	end
	return create("ImageLabel")({
		Name = props.Name or "Icon",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		Visible = props.Visible,
		ZIndex = props.ZIndex,
		SizeConstraint = props.SizeConstraint,
		Rotation = props.Rotation,
		BackgroundTransparency = 1,
		Interactable = false,
		Image = function()
			return current().Image
		end,
		ImageRectOffset = function()
			return current().Offset
		end,
		ImageRectSize = Icons.Size,
		ImageColor3 = props.Color or Theme.Colors.Text,
		ImageTransparency = props.Transparency,
		ScaleType = Enum.ScaleType.Fit,
	})
end

return Icon
