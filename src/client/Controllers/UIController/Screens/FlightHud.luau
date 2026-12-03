--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Input = require(script.Parent.Parent.Input)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Button = require(script.Parent.Parent.Widgets.Button)
local Icon = require(script.Parent.Parent.Widgets.Icon)
local KeyPill = require(script.Parent.Parent.Widgets.KeyPill)
local Label = require(script.Parent.Parent.Widgets.Label)
local RoundButton = require(script.Parent.Parent.Widgets.RoundButton)

local create = Vide.create

local function waypoint(context: Types.Context, slot: number): GuiObject
	local flight = context.Controllers.FlightController
	local function pin(): any
		return flight:GetMarker(slot)
	end
	local color = if slot == 1 then Theme.Colors.Gold else Theme.Colors.Text
	return create("Frame")({
		Name = if slot == 1 then "PrimaryWaypoint" else "SecondaryWaypoint",
		Visible = function()
			return pin() ~= nil and not flight:IsWalking()
		end,
		Position = function()
			local p = pin()
			return if p then UDim2.fromScale(p.X, p.Y) else UDim2.fromScale(0.5, 0.5)
		end,
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		[1] = {
			create("UIScale")({ Scale = context.Scale }),
			Icon({
				Name = "Bearing",
				Icon = function()
					local p = pin()
					return if p and p.Edge then "EdgeArrow" else "Waypoint"
				end,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(30, 30),
				Color = color,
				Rotation = function()
					local p = pin()
					return if p and p.Edge then p.Angle else 0
				end,
			}),
			Label({
				Name = "Range",
				Text = function()
					local p = pin()
					return if p then p.Text else ""
				end,
				Position = UDim2.fromOffset(0, 18),
				AnchorPoint = Vector2.new(0.5, 0),
				Size = UDim2.fromOffset(200, 22),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Heavy,
				Color = color,
				XAlignment = Enum.TextXAlignment.Center,
				Wrapped = false,
				Outlined = true,
			}),
		},
	})
end

local function hint(device: Input.Device, tumbling: boolean, compact: boolean): string
	if tumbling then
		return if device == "Touch"
			then "Tap Tumble to recover"
			elseif device == "Gamepad" then "Hold RB to recover"
			else "Hold Space to recover"
	end
	if device == "Touch" then
		return "Drag to aim"
	elseif device == "Gamepad" then
		return "Sticks  fly / aim     RT  boost     LT  shockwave"
	end
	return if compact
		then "Mouse  look    Shift  boost    E  walk"
		else "WASD  fly    Mouse  look    Q  cursor    F  ragdoll    Shift  boost    E  walk"
end

local FlightHud: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local flight = context.Controllers.FlightController
		local device = Input.UseDevice()
		local function aloft(): boolean
			return not flight:IsWalking()
		end
		local function readout(): (string, string, string, boolean, boolean, boolean)
			return flight:GetReadout()
		end
		local function meters(): string
			local _, value = readout()
			return value
		end
		local function target(): string
			local _, _, value = readout()
			return value
		end
		local function routed(): boolean
			local _, _, _, value = readout()
			return value
		end
		local function cruising(): boolean
			local _, _, _, _, value = readout()
			return value
		end
		local function boosting(): boolean
			local _, _, _, _, _, value = readout()
			return value
		end
		local function touch(): boolean
			return device() == "Touch"
		end
		local function keyGlyph(key: Enum.KeyCode): () -> Input.Glyph?
			return function()
				return if device() == "Keyboard" then Input.KeyGlyph(key) else nil
			end
		end
		return create("Frame")({
			Name = "FlightHud",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			[1] = {
				waypoint(context, 1),
				waypoint(context, 2),
				create("Frame")({
					Name = "Instruments",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 50),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundColor3 = Theme.Colors.Background,
					BackgroundTransparency = Theme.Transparency.Tile,
					BorderSizePixel = 0,
					Visible = aloft,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
						create("UIPadding")({
							PaddingLeft = UDim.new(0, Theme.Spacing.Large),
							PaddingRight = UDim.new(0, Theme.Spacing.Large),
							PaddingTop = UDim.new(0, Theme.Spacing.Small),
							PaddingBottom = UDim.new(0, Theme.Spacing.Small),
						}),
						create("UIListLayout")({
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						Label({
							Name = "Location",
							Text = function()
								local phase = readout()
								return phase
							end,
							Size = UDim2.fromOffset(0, 0),
							AutomaticSize = Enum.AutomaticSize.XY,
							TextSize = Theme.TextSize.Caption,
							Font = Theme.Fonts.Heavy,
							Color = Theme.Colors.Gold,
							Wrapped = false,
							LayoutOrder = 1,
						}),
						Label({
							Name = "AltitudeAndSpeed",
							Text = meters,
							Size = UDim2.fromOffset(0, 0),
							AutomaticSize = Enum.AutomaticSize.XY,
							TextSize = Theme.TextSize.Heading,
							Font = Theme.Fonts.Heavy,
							Wrapped = false,
							LayoutOrder = 2,
						}),
					},
				}),
				Label({
					Name = "Controls",
					Text = function()
						local phase = readout()
						return hint(device(), phase == "TUMBLING", context.Size().X < 780)
					end,
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -Theme.Spacing.Medium),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					TextSize = Theme.TextSize.Caption,
					Font = Theme.Fonts.Heavy,
					Outlined = true,
					Wrapped = false,
					Visible = aloft,
				}),
				create("Frame")({
					Name = "Course",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -Theme.Spacing.Medium - 26),
					Size = UDim2.fromOffset(0, 52),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundTransparency = 1,
					Visible = aloft,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							FillDirection = Enum.FillDirection.Horizontal,
							Padding = UDim.new(0, Theme.Spacing.Small),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						Button({
							Name = "Navigate",
							Text = function()
								return if routed() then "Cancel course" else `Fly to {target()}`
							end,
							Icon = "Route",
							Style = "Secondary",
							Size = UDim2.fromOffset(230, 52),
							TextSize = Theme.TextSize.Caption,
							LayoutOrder = 6,
							Visible = function()
								return aloft() and (routed() or not flight:IsHere())
							end,
							Activated = function()
								flight:Route()
							end,
						}),
						Button({
							Name = "Travel",
							Text = "Destinations",
							Icon = "Travel",
							Size = UDim2.fromOffset(230, 52),
							TextSize = Theme.TextSize.Caption,
							LayoutOrder = 7,
							Visible = aloft,
							Activated = function()
								context.Open("Travel")
							end,
						}),
					},
				}),
				create("Frame")({
					Name = "Actions",
					AnchorPoint = function()
						return if aloft() then Vector2.new(1, 0.5) else Vector2.new(1, 0)
					end,
					Position = function()
						if aloft() then
							return UDim2.new(1, -Theme.Spacing.Medium, 0.5, 0)
						end
						local corner = if context.Size().Y < 500 then 56 else 66
						return UDim2.new(
							1,
							-Theme.Spacing.Medium,
							0,
							Theme.Spacing.Small * 2 + corner * context.Scale()
						)
					end,
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							HorizontalAlignment = Enum.HorizontalAlignment.Right,
							Padding = UDim.new(0, Theme.Spacing.Small),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						create("Frame")({
							Name = "ModeRow",
							Size = UDim2.fromOffset(0, 66),
							AutomaticSize = Enum.AutomaticSize.X,
							BackgroundTransparency = 1,
							LayoutOrder = 1,
							[1] = {
								create("UIListLayout")({
									FillDirection = Enum.FillDirection.Horizontal,
									VerticalAlignment = Enum.VerticalAlignment.Center,
									Padding = UDim.new(0, Theme.Spacing.Small),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								KeyPill({ Glyph = keyGlyph(Enum.KeyCode.E), LayoutOrder = 1 }),
								RoundButton({
									Name = "Mode",
									Icon = function()
										return if aloft() then "Walk" else "Fly"
									end,
									Text = function()
										return if aloft() then "Walk" else "Fly"
									end,
									Diameter = 66,
									AnchorPoint = Vector2.new(0, 0),
									LayoutOrder = 2,
									Activated = function()
										flight:Switch()
									end,
								}),
							},
						}),
						create("Frame")({
							Name = "ShockRow",
							Size = UDim2.fromOffset(0, 66),
							AutomaticSize = Enum.AutomaticSize.X,
							BackgroundTransparency = 1,
							LayoutOrder = 2,
							Visible = aloft,
							[1] = {
								create("UIListLayout")({
									FillDirection = Enum.FillDirection.Horizontal,
									VerticalAlignment = Enum.VerticalAlignment.Center,
									Padding = UDim.new(0, Theme.Spacing.Small),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								KeyPill({ Glyph = keyGlyph(Enum.KeyCode.G), LayoutOrder = 1 }),
								RoundButton({
									Name = "Shockwave",
									Icon = "Shockwave",
									Text = "Shock",
									Diameter = 66,
									AnchorPoint = Vector2.new(0, 0),
									LayoutOrder = 2,
									Activated = function()
										flight:Shock()
									end,
								}),
							},
						}),
						RoundButton({
							Name = "Thrust",
							Icon = "Thrust",
							Text = function()
								return if cruising() then "Brake" else "Thrust"
							end,
							Active = cruising,
							Diameter = 66,
							AnchorPoint = Vector2.new(0, 0),
							LayoutOrder = 3,
							Visible = function()
								return touch() and aloft()
							end,
							Activated = function()
								flight:Cruise()
							end,
						}),
						RoundButton({
							Name = "Boost",
							Icon = "Boost",
							Text = "Boost",
							Active = boosting,
							Diameter = 66,
							AnchorPoint = Vector2.new(0, 0),
							LayoutOrder = 4,
							Visible = function()
								return touch() and aloft()
							end,
							Activated = function()
								flight:Boost()
							end,
						}),
						RoundButton({
							Name = "Tumble",
							Icon = "Tumble",
							Text = "Tumble",
							Diameter = 66,
							AnchorPoint = Vector2.new(0, 0),
							LayoutOrder = 5,
							Visible = function()
								return touch() and aloft()
							end,
							Activated = function()
								flight:Tumble()
							end,
						}),
					},
				}),
			},
		})
	end,
}

return FlightHud
