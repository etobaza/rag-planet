--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.UIController.Theme)

local create = Vide.create

export type Props = {
	Driving: () -> boolean,
	Riding: () -> boolean,
	Touch: () -> boolean,
	Armed: () -> boolean,
	Scoped: () -> boolean,
	Scale: () -> number,
	Bind: (name: string, button: GuiButton) -> (),
}

local Pad = {}

local function round(
	props: Props,
	name: string,
	text: string,
	order: number,
	visible: () -> boolean
): GuiButton
	local button = create("TextButton")({
		Name = name,
		Size = UDim2.fromOffset(64, 64),
		LayoutOrder = order,
		BackgroundColor3 = Theme.Colors.Surface,
		BackgroundTransparency = Theme.Transparency.Round,
		AutoButtonColor = true,
		Text = text,
		TextSize = Theme.TextSize.Caption,
		FontFace = Theme.Fonts.Heavy,
		TextColor3 = Theme.Colors.Text,
		Visible = visible,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({
				Color = Theme.Colors.Border,
				Thickness = Theme.StrokeThickness,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
		},
	}) :: GuiButton
	props.Bind(name, button)
	return button
end

function Pad.Mount(props: Props, parent: Instance): () -> ()
	return Vide.mount(function()
		local touchRide = function(): boolean
			return props.Touch() and props.Riding()
		end
		local touchDrive = function(): boolean
			return props.Touch() and props.Driving()
		end
		local touchArmed = function(): boolean
			return touchDrive() and props.Armed()
		end
		return create("ScreenGui")({
			Name = "VehiclePad",
			ResetOnSpawn = false,
			IgnoreGuiInset = false,
			ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
			DisplayOrder = Theme.DisplayOrder.Hud + 1,
			Enabled = function()
				return props.Riding()
			end,
			[1] = {
				create("Frame")({
					Name = "Reticle",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = function()
						return if props.Scoped() then UDim2.fromOffset(28, 28) else UDim2.fromOffset(14, 14)
					end,
					BackgroundTransparency = 1,
					Visible = function()
						return props.Driving() and props.Armed()
					end,
					[1] = {
						create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
						create("UIStroke")({ Color = Theme.Colors.Text, Thickness = 2 }),
					},
				}),
				create("Frame")({
					Name = "Controls",
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.new(1, -Theme.Spacing.Large, 1, -170),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					Visible = touchRide,
					[1] = {
						create("UIScale")({ Scale = props.Scale }),
						create("UIGridLayout")({
							CellSize = UDim2.fromOffset(64, 64),
							CellPadding = UDim2.fromOffset(Theme.Spacing.Medium, Theme.Spacing.Medium),
							FillDirectionMaxCells = 3,
							HorizontalAlignment = Enum.HorizontalAlignment.Right,
							VerticalAlignment = Enum.VerticalAlignment.Bottom,
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						round(props, "Fire", "FIRE", 1, touchArmed),
						round(props, "Sight", "AIM", 2, touchArmed),
						round(props, "Horn", "HORN", 3, touchDrive),
						round(props, "View", "VIEW", 4, touchDrive),
						round(props, "Handbrake", "BRAKE", 5, touchDrive),
						round(props, "Leave", "EXIT", 6, touchRide),
					},
				}),
			},
		})
	end, parent)
end

return Pad
