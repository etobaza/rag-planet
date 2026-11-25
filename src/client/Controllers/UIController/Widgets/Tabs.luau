--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)
local Button = require(script.Parent.Button)

local create = Vide.create

export type Props = {
	Tabs: { string },
	Selected: () -> string,
	Select: (tab: string) -> (),
	Name: string?,
	Labels: { [string]: string }?,
	Icons: { [string]: string }?,
	Vertical: boolean?,
	Size: (UDim2 | () -> UDim2)?,
	Position: (UDim2 | () -> UDim2)?,
	LayoutOrder: number?,
	TabSize: UDim2?,
}

local function Tabs(props: Props): GuiObject
	local vertical = props.Vertical == true
	local children: { any } = {
		create("UIListLayout")({
			FillDirection = if vertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, Theme.Spacing.Small),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, tab in props.Tabs do
		table.insert(
			children,
			Button({
				Name = tab,
				Text = if props.Labels then props.Labels[tab] or tab else tab,
				Icon = if props.Icons then props.Icons[tab] else nil,
				Style = function()
					return if props.Selected() == tab then "Selected" else "Secondary"
				end,
				Size = props.TabSize
					or if vertical then UDim2.new(1, 0, 0, 44) else UDim2.fromOffset(120, 48),
				TextSize = Theme.TextSize.Caption,
				LayoutOrder = index,
				Sound = "Tab",
				Activated = function()
					props.Select(tab)
				end,
			})
		)
	end
	return create("Frame")({
		Name = props.Name or "Tabs",
		Size = props.Size or if vertical then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 0, 48),
		Position = props.Position,
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
		[1] = children,
	})
end

return Tabs
