--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Transparency: number | () -> number,
	Name: string?,
	Color: (Color3 | () -> Color3)?,
	Activated: (() -> ())?,
	Interactable: (() -> boolean)?,
	FreeMouse: boolean?,
}

local function Backdrop(props: Props): GuiObject
	local bleed = Theme.SafeAreaBleed * 2
	return create("TextButton")({
		Name = props.Name or "Backdrop",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, bleed, 1, bleed),
		BackgroundColor3 = props.Color or Theme.Colors.Backdrop,
		BackgroundTransparency = props.Transparency,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Modal = props.FreeMouse == true,
		Interactable = function()
			return props.Activated ~= nil and (props.Interactable == nil or props.Interactable())
		end,
		Activated = props.Activated,
	})
end

return Backdrop
