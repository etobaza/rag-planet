# UI examples

Read when: writing a new screen. Read [ui.md](ui.md) first; these are the starting points for step 1 of its Adding a screen.

## HUD screen

A Hud screen that starts open, shows the player's cash from data and opens the Settings modal. The full-screen root is unscaled; the corner cluster inside it carries the `UIScale`.

```lua
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Button = require(script.Parent.Parent.Widgets.Button)
local Label = require(script.Parent.Parent.Widgets.Label)

local create = Vide.create

local Hud: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local cash = context.Data({ "Cash" })

		return create("Frame")({
			Name = "Hud",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			[1] = {
				create("Frame")({
					Name = "TopRight",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -Theme.Spacing.Medium, 0, Theme.Spacing.Medium),
					Size = UDim2.fromOffset(Theme.ButtonSize.X, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							HorizontalAlignment = Enum.HorizontalAlignment.Right,
							Padding = UDim.new(0, Theme.Spacing.Small),
						}),
						Label({
							Name = "Cash",
							Text = function()
								local value = cash()
								return if type(value) == "number" then tostring(value) else "..."
							end,
							TextSize = Theme.TextSize.Title,
							Font = Theme.Fonts.Heavy,
							XAlignment = Enum.TextXAlignment.Right,
							Outlined = true,
							LayoutOrder = 1,
						}),
						Button({
							Name = "Settings",
							Text = "Settings",
							Style = "Secondary",
							LayoutOrder = 2,
							Activated = function()
								context.Open("Settings")
							end,
						}),
					},
				}),
			},
		})
	end,
}

return Hud
```

## Modal screen

A modal screen wraps its content in `Modal`, which adds the window, title, close button, backdrop and motion. The file's other requires, the `create` local and the `return` are as in the HUD example:

```lua
local Modal = require(script.Parent.Parent.Widgets.Modal)

local Settings: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		return Modal({
			Context = context,
			Title = "Settings",
			Size = Vector2.new(560, 320),
			Children = {
				create("UIListLayout")({ Padding = UDim.new(0, Theme.Spacing.Medium) }),
				Label({
					Name = "Hint",
					Text = "Nothing to set yet.",
					Color = Theme.Colors.TextMuted,
					LayoutOrder = 1,
				}),
				Button({
					Name = "Done",
					Text = "Done",
					LayoutOrder = 2,
					Activated = function()
						context.Close(context.Name)
					end,
				}),
			},
		})
	end,
}
```
