--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Flight = require(ReplicatedStorage.World.Flight)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Label = require(script.Parent.Parent.Widgets.Label)
local create = Vide.create

local function command(
	name: string,
	title: () -> string,
	width: number,
	primary: boolean,
	order: number,
	press: () -> (),
	shown: (() -> boolean)?
): GuiObject
	return create("TextButton")({
		Name = name,
		Text = title,
		Visible = shown or true,
		LayoutOrder = order,
		Size = UDim2.fromOffset(width, 60),
		FontFace = Theme.Fonts.Bold,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = if primary then Theme.Colors.AccentText else Theme.Colors.Text,
		BackgroundColor3 = if primary then Theme.Colors.Accent else Theme.Colors.Background,
		BackgroundTransparency = if primary then 0 else 0.12,
		BorderSizePixel = 0,
		Activated = press,
		[1] = { create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Small) }) },
	})
end

local function waypoint(context: Types.Context, slot: number): GuiObject
	local function pin()
		return context.Controllers.FlightController:GetMarker(slot)
	end
	local color = if slot == 1 then Theme.Colors.Accent else Theme.Colors.Text
	return create("Frame")({
		Name = if slot == 1 then "PrimaryWaypoint" else "SecondaryWaypoint",
		Visible = function()
			return pin() ~= nil
		end,
		Position = function()
			local p = pin()
			return if p then UDim2.fromScale(p.X, p.Y) else UDim2.fromScale(0.5, 0.5)
		end,
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		[1] = {
			create("UIScale")({ Scale = context.Scale }),
			create("TextLabel")({
				Name = "Bearing",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(23, 23),
				BackgroundTransparency = 1,
				FontFace = Theme.Fonts.Bold,
				TextSize = Theme.TextSize.Body,
				TextColor3 = color,
				Text = function()
					local p = pin()
					return if p and p.Edge then "▲" else "◇"
				end,
				Rotation = function()
					local p = pin()
					return if p and p.Edge then p.Angle else 0
				end,
				[1] = { create("UIStroke")({ Color = Theme.Colors.Outline, Thickness = 1.5 }) },
			}),
			Label({
				Name = "Range",
				Text = function()
					local p = pin()
					return if p then p.Text else ""
				end,
				Position = UDim2.fromOffset(0, 11),
				AnchorPoint = Vector2.new(0.5, 0),
				Size = UDim2.fromOffset(192, 22),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Bold,
				Color = color,
				XAlignment = Enum.TextXAlignment.Center,
				Wrapped = false,
				Outlined = true,
			}),
		},
	})
end

local FlightDeck: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local flight = context.Controllers.FlightController
		local touch = UserInputService.TouchEnabled
		local chart = Vide.source(false)
		local choices: { Instance } = { create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }) }
		for id = 1, Flight.Destinations do
			table.insert(
				choices,
				command(
					"Destination" .. id,
					function()
						return Flight.Name(id)
					end,
					184,
					false,
					id,
					function()
						flight:Select(id)
						chart(false)
					end
				)
			)
		end
		local function status(): string
			local value = flight:GetReadout()
			return value
		end
		local function meters(): string
			local _, value = flight:GetReadout()
			return value
		end
		local function target(): string
			local _, _, value = flight:GetReadout()
			return value .. "   ›"
		end
		local function aloft(): boolean
			return not flight:IsWalking()
		end
		local function route(): string
			local _, _, _, active = flight:GetReadout()
			return if active then "Cancel" else "Set course"
		end
		return create("Frame")({
			Name = "FlightDeck",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			[1] = {
				waypoint(context, 1),
				waypoint(context, 2),
				create("Frame")({
					Name = "Instruments",
					Position = UDim2.fromOffset(20, 14),
					Size = UDim2.fromOffset(310, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 2),
						}),
						Label({
							Name = "Location",
							Text = status,
							Color = Theme.Colors.Accent,
							TextSize = Theme.TextSize.Caption,
							Font = Theme.Fonts.Heavy,
							Outlined = true,
							LayoutOrder = 1,
						}),
						Label({
							Name = "AltitudeAndSpeed",
							Text = meters,
							Font = Theme.Fonts.Bold,
							TextSize = Theme.TextSize.Title,
							Outlined = true,
							LayoutOrder = 2,
						}),
					},
				}),
				create("Frame")({
					Name = "Navigation",
					AnchorPoint = function()
						return Vector2.new(if touch and not aloft() then 0.5 else 0, 1)
					end,
					Position = function()
						return if touch and not aloft()
							then UDim2.new(0.5, 0, 1, -18)
							else UDim2.new(0, 20, 1, -18)
					end,
					Size = UDim2.fromOffset(500, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 7),
						}),
						create("ScrollingFrame")({
							Name = "FlightChart",
							Visible = function()
								return chart() and aloft()
							end,
							LayoutOrder = 0,
							Size = UDim2.fromOffset(194, 154),
							AutomaticCanvasSize = Enum.AutomaticSize.Y,
							CanvasSize = UDim2.new(),
							ScrollBarThickness = 3,
							BackgroundColor3 = Theme.Colors.Background,
							BorderSizePixel = 0,
							[1] = choices,
						}),
						Label({
							Name = "Controls",
							Visible = function()
								return aloft() or not touch
							end,
							Text = function()
								if not aloft() then
									return if UserInputService.PreferredInput
											== Enum.PreferredInput.Gamepad
										then "Stick  Walk     A  Jump     RT  Sprint     D-pad up  Fly"
										else "WASD  Walk    Space  Jump    Hold Shift  Sprint    E  Fly"
								end
								if status() == "TUMBLING" then
									return if touch
										then "Tap Tumble to recover"
										elseif
											UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
										then "Hold RB to recover"
										else "Hold Space to recover"
								end
								if touch then
									return "Drag to aim"
								end
								if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
									return "Sticks  Fly / aim     RT  Boost     LT  Shockwave"
								end
								return if context.Size().X < 780
									then "Mouse  Look    Q  Cursor    Hold Shift  Boost    E  Walk"
									else "WASD  Fly    Mouse  Look    Q  Cursor    F  Ragdoll    Hold Shift  Boost    E  Walk"
							end,
							TextSize = Theme.TextSize.Caption,
							Outlined = true,
							LayoutOrder = 1,
						}),
						create("Frame")({
							Name = "Destinations",
							Size = UDim2.fromOffset(0, 60),
							AutomaticSize = Enum.AutomaticSize.X,
							BackgroundTransparency = 1,
							LayoutOrder = 2,
							[1] = {
								create("UIListLayout")({
									FillDirection = Enum.FillDirection.Horizontal,
									SortOrder = Enum.SortOrder.LayoutOrder,
									Padding = UDim.new(0, 8),
								}),
								command(
									"Shockwave",
									function()
										return if touch then "Shockwave" else "G  Shockwave"
									end,
									112,
									true,
									3,
									function()
										flight:Shock()
									end
								),
								command("Destination", target, 139, false, 1, function()
									chart(not chart())
								end, aloft),
								command("Navigate", route, 108, false, 2, function()
									flight:Route()
								end, aloft),
								command(
									"Mode",
									function()
										return if aloft() then "Walk" else "Fly"
									end,
									76,
									false,
									4,
									function()
										flight:Switch()
									end
								),
							},
						}),
						create("Frame")({
							Name = "TouchFlight",
							Size = UDim2.fromOffset(330, 60),
							Visible = function()
								return touch and aloft()
							end,
							BackgroundTransparency = 1,
							LayoutOrder = 3,
							[1] = {
								create("UIListLayout")({
									FillDirection = Enum.FillDirection.Horizontal,
									SortOrder = Enum.SortOrder.LayoutOrder,
									Padding = UDim.new(0, 8),
								}),
								command(
									"Thrust",
									function()
										local _, _, _, _, on = flight:GetReadout()
										return if on then "Brake" else "Thrust"
									end,
									88,
									false,
									1,
									function()
										flight:Cruise()
									end
								),
								command(
									"Boost",
									function()
										local _, _, _, _, _, on = flight:GetReadout()
										return if on then "Slow" else "Boost"
									end,
									84,
									false,
									2,
									function()
										flight:Boost()
									end
								),
								command(
									"Tumble",
									function()
										return "Tumble"
									end,
									91,
									false,
									3,
									function()
										flight:Tumble()
									end
								),
							},
						}),
					},
				}),
			},
		})
	end,
}
return FlightDeck
