--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Images = require(ReplicatedStorage.Assets.Images)
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Input = require(script.Parent.Parent.Input)
local Prices = require(script.Parent.Parent.Prices)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local UsePasses = require(script.Parent.Parent.UsePasses)
local Icon = require(script.Parent.Parent.Widgets.Icon)
local KeyPill = require(script.Parent.Parent.Widgets.KeyPill)
local Label = require(script.Parent.Parent.Widgets.Label)
local RoundButton = require(script.Parent.Parent.Widgets.RoundButton)

local create = Vide.create

local bar = Vector2.new(264, 16)
local side = 84
local redline = 0.85
local hotbarClear = 68
local heat = Color3.fromRGB(255, 120, 40)
local ramp: { { At: number, Color: Color3 } } = {
	{ At = 0, Color = Color3.fromRGB(110, 220, 255) },
	{ At = 0.45, Color = Color3.fromRGB(235, 248, 255) },
	{ At = 0.8, Color = Color3.fromRGB(255, 176, 66) },
	{ At = 1, Color = Color3.fromRGB(255, 70, 30) },
}
local art = {
	Cell = Vector2.new(960, 58),
	Origin = Vector2.new(32, 7),
	Pitch = 72,
	Inner = Rect.new(22, 9, 939, 49),
	Shift = 31,
	Period = 80,
}
local unit = bar / art.Cell
local shift = art.Shift * unit.X
local track = Vector2.new(art.Inner.Min.X * unit.X + shift, art.Inner.Min.Y * unit.Y)
local span = Vector2.new(art.Inner.Width * unit.X - shift * 2, art.Inner.Height * unit.Y)
local period = art.Period * unit.X
local glint = 40
local lean = math.deg(math.atan2(shift, span.Y))

local function shade(at: number): Color3
	for index = 2, #ramp do
		local from, to = ramp[index - 1], ramp[index]
		if at <= to.At then
			return from.Color:Lerp(to.Color, (at - from.At) / (to.At - from.At))
		end
	end
	return ramp[#ramp].Color
end

local function blend(): ColorSequence
	local points = {}
	for _, stop in ramp do
		table.insert(points, ColorSequenceKeypoint.new(stop.At, stop.Color))
	end
	return ColorSequence.new(points)
end

local function sprite(row: number, props: { [any]: any }): ImageLabel
	props.BackgroundTransparency = 1
	props.Image = Images.Flight.DashBar
	props.ImageRectOffset = props.ImageRectOffset or art.Origin + Vector2.new(0, row * art.Pitch)
	props.ImageRectSize = props.ImageRectSize or art.Cell
	props.Size = props.Size or UDim2.fromOffset(bar.X, bar.Y)
	return create("ImageLabel")(props)
end

local function waypoint(context: Types.Context, slot: number): GuiObject
	local flight = context.Controllers.FlightController
	local function pin(): any
		return flight:GetMarker(slot)
	end
	local color = if slot == 1 then Theme.Colors.Gold else Theme.Colors.Text
	return create("Frame")({
		Name = if slot == 1 then "PrimaryWaypoint" else "SecondaryWaypoint",
		Visible = function()
			return pin() ~= nil and flight:IsFlying()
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

local function hint(device: Input.Device): string
	return if device == "Touch"
		then "Tap Up to recover"
		elseif device == "Gamepad" then "Hold RB to recover"
		else "Hold Space to recover"
end

local function gauge(context: Types.Context, flight: any): GuiObject
	local function power(): number
		local value = flight:GetDash()
		return value
	end
	local function reach(): number
		return track.X + math.clamp(power(), 0, 1) * span.X
	end
	local function tint(): Color3
		return Theme.Colors.Text:Lerp(heat, math.clamp((power() - redline) / (1 - redline), 0, 1))
	end
	local function mach(): string
		local _, speed = flight:GetDash()
		local value = speed / Flight.Mach
		return if value >= 1 then string.format("MACH %.1f", value) else `{math.round(speed)} M/S`
	end
	local function limit(): number
		return Planet.DashGears[flight:GetGear()] or 1
	end
	local shown = Vide.derive(function()
		return flight:IsFlying() and power() > 0.005
	end)
	local pop, popSpring = VideRipple.useSpring(1, { frequency = 4, dampingRatio = 0.6 })
	local flow, flowTween = VideRipple.useTween(0, { duration = 0.45, easing = "linear" })
	Vide.effect(function()
		if shown() then
			popSpring:setPosition(0.85)
			flowTween:configure({ repeats = math.huge })
			flowTween:setPosition(0)
			flowTween:setGoal(1)
		else
			flowTween:configure({ repeats = 1 })
		end
	end)
	local hot = track.X + redline * span.X
	return create("Frame")({
		Name = "DashGauge",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			return UDim2.new(0.5, 0, 1, -Theme.Spacing.Medium - hotbarClear * context.Scale())
		end,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Interactable = false,
		Visible = shown,
		[1] = {
			create("UIScale")({
				Scale = function()
					return context.Scale() * pop()
				end,
			}),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("Frame")({
				Name = "Lead",
				Size = UDim2.fromOffset(side, 20),
				BackgroundTransparency = 1,
				LayoutOrder = 1,
				[1] = Icon({
					Icon = "Boost",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.fromOffset(20, 20),
					Color = tint,
				}),
			}),
			create("Frame")({
				Name = "Bar",
				Size = UDim2.fromOffset(bar.X, bar.Y),
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				[1] = {
					sprite(0, {
						Name = "Plate",
						ImageColor3 = Theme.Colors.Background,
						ImageTransparency = 0.35,
					}),
					create("Frame")({
						Name = "Redline",
						Position = UDim2.fromOffset(hot, 0),
						Size = UDim2.fromOffset(bar.X - hot, bar.Y),
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						[1] = sprite(2, {
							Name = "Zone",
							Position = UDim2.fromOffset(-hot, 0),
							ImageColor3 = heat,
							ImageTransparency = 0.72,
						}),
					}),
					create("Frame")({
						Name = "Fill",
						Size = function()
							return UDim2.fromOffset(reach(), bar.Y)
						end,
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						[1] = {
							sprite(2, {
								Name = "Ramp",
								[1] = create("UIGradient")({ Color = blend() }),
							}),
							create("Frame")({
								Name = "Flow",
								Position = UDim2.fromOffset(track.X, track.Y),
								Size = UDim2.fromOffset(span.X, span.Y),
								BackgroundTransparency = 1,
								ClipsDescendants = true,
								[1] = {
									sprite(3, {
										Name = "Chevrons",
										Position = function()
											return UDim2.fromOffset((flow() - 1) * period, -track.Y)
										end,
										ImageColor3 = Theme.Colors.Background,
										ImageTransparency = 0.8,
									}),
									create("Frame")({
										Name = "Glint",
										AnchorPoint = Vector2.new(1, 0),
										Position = function()
											return UDim2.fromOffset(reach() - track.X, 0)
										end,
										Size = UDim2.new(0, glint, 1, 0),
										BackgroundColor3 = Theme.Colors.Text,
										BorderSizePixel = 0,
										[1] = create("UIGradient")({
											Transparency = NumberSequence.new({
												NumberSequenceKeypoint.new(0, 1),
												NumberSequenceKeypoint.new(0.6, 0.85),
												NumberSequenceKeypoint.new(1, 0.5),
											}),
										}),
									}),
								},
							}),
						},
					}),
					sprite(2, {
						Name = "Cap",
						Position = function()
							return UDim2.fromOffset(reach(), 0)
						end,
						Size = UDim2.fromOffset(shift, bar.Y),
						ImageRectOffset = art.Origin
							+ Vector2.new(art.Inner.Max.X - art.Shift, 2 * art.Pitch),
						ImageRectSize = Vector2.new(art.Shift, art.Cell.Y),
						ImageColor3 = function()
							return shade((reach() + shift / 2) / bar.X):Lerp(Theme.Colors.Text, 0.35)
						end,
					}),
					create("Frame")({
						Name = "Limit",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = function()
							return UDim2.fromOffset(track.X + limit() * span.X + shift / 2, bar.Y / 2)
						end,
						Size = UDim2.fromOffset(2, span.Y / math.cos(math.rad(lean))),
						Rotation = lean,
						BackgroundColor3 = Theme.Colors.Gold,
						BorderSizePixel = 0,
						Visible = function()
							return limit() < 1
						end,
					}),
					sprite(1, {
						Name = "Frame",
						ImageColor3 = tint,
					}),
				},
			}),
			Label({
				Name = "Speed",
				Text = mach,
				Size = UDim2.fromOffset(side, 20),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Heavy,
				Color = tint,
				Outlined = true,
				Wrapped = false,
				LayoutOrder = 3,
			}),
		},
	})
end

local FlightHud: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local flight = context.Controllers.FlightController
		local passes = UsePasses()
		local device = Input.UseDevice()
		local function aloft(): boolean
			return flight:IsFlying()
		end
		local function high(): boolean
			return not flight:IsWalking()
		end
		local function readout(): (string, string, string, boolean)
			return flight:GetReadout()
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
				gauge(context, flight),
				Label({
					Name = "Controls",
					Text = function()
						return hint(device())
					end,
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -Theme.Spacing.Medium),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					TextSize = Theme.TextSize.Caption,
					Font = Theme.Fonts.Heavy,
					Outlined = true,
					Wrapped = false,
					Visible = function()
						local phase = readout()
						return high() and phase == "TUMBLING"
					end,
				}),
				create("Frame")({
					Name = "Actions",
					Visible = function()
						return not context.Controllers.VehicleController:IsRiding()
					end,
					AnchorPoint = function()
						return if aloft() and device() ~= "Touch"
							then Vector2.new(1, 0.5)
							else Vector2.new(1, 0)
					end,
					Position = function()
						if device() == "Touch" then
							return UDim2.new(1, -Theme.Spacing.Medium, 0, Theme.Spacing.Small)
						end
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
							Size = UDim2.fromOffset(0, 80),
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
										return if aloft() then "Land" else "Fly"
									end,
									Diameter = 80,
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
								KeyPill({ Glyph = keyGlyph(Enum.KeyCode.Q), LayoutOrder = 1 }),
								RoundButton({
									Name = "Shockwave",
									Icon = "Shockwave",
									Text = function()
										return if Ladder.Perks(passes()).Shockwave
											then "Shock"
											else Prices.Text("Pass", "Shockwave")
									end,
									Diameter = 66,
									AnchorPoint = Vector2.new(0, 0),
									LayoutOrder = 2,
									Activated = function()
										flight:Shock()
									end,
								}),
							},
						}),
					},
				}),
			},
		})
	end,
}

return FlightHud
