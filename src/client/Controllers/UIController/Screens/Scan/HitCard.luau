--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)
local Figure = require(script.Parent.Figure)

local create = Vide.create

export type Reading = {
	Name: string,
	State: string,
	Tone: string,
	Note: string,
	Alive: boolean,
	Awake: boolean,
	Blood: number,
	Pulse: number,
	Parts: { [string]: string },
	Lost: { [string]: boolean },
	Anatomy: string,
	Injuries: { { Text: string } },
}

export type Props = {
	Reading: () -> Reading?,
	Ping: () -> Figure.Ping?,
	Narrow: () -> boolean,
	Active: () -> boolean,
}

local palette = {
	Panel = Color3.fromRGB(10, 16, 14),
	Text = Color3.fromRGB(232, 234, 236),
	Muted = Color3.fromRGB(160, 168, 176),
	Good = Color3.fromRGB(111, 232, 146),
	Warn = Color3.fromRGB(245, 184, 67),
	Bad = Color3.fromRGB(247, 112, 70),
	Blood = Color3.fromRGB(160, 128, 240),
	Plate = Color3.fromRGB(14, 30, 28),
	PlateTop = Color3.fromRGB(24, 48, 44),
	Grid = Color3.fromRGB(111, 232, 146),
}

local stateWords: { [string]: string } = {
	Fine = "Fine",
	Injured = "Injured",
	Dying = "Critical",
	Out = "Out cold",
	Dead = "Dead",
	Zombie = "Zombie",
	Frozen = "Frozen",
}

local function toneColor(tone: string?): Color3
	return if tone == "Good" then palette.Good elseif tone == "Warn" then palette.Warn else palette.Bad
end

local function HitCard(props: Props): GuiObject
	local reading = props.Reading
	local pulse = Vide.derive(function()
		local current = reading()
		return if current and current.Alive then math.round(current.Pulse / 10) * 10 else 0
	end)
	local beat, beatTween = VideRipple.useTween(0, { duration = 0.4, easing = "quadOut" })
	Vide.effect(function()
		local bpm = pulse()
		if props.Active() and bpm > 0 then
			beatTween:configure({ duration = 30 / bpm, repeats = math.huge, reverses = true })
			beatTween:setPosition(0)
			beatTween:setGoal(1)
		else
			beatTween:configure({ repeats = 1, reverses = false })
			beatTween:setGoal(0)
		end
	end)

	local function field<T>(pick: (Reading) -> T, fallback: T): () -> T
		return function()
			local current = reading()
			return if current then pick(current) else fallback
		end
	end
	local tone = field(function(current: Reading)
		return toneColor(current.Tone)
	end, palette.Muted)
	local function wide(): boolean
		return not props.Narrow()
	end
	local gridLines: { GuiObject } = {}
	for index = 1, 7 do
		table.insert(
			gridLines,
			create("Frame")({
				Name = "Line",
				Position = UDim2.fromScale(0, index / 8),
				Size = UDim2.new(1, 0, 0, 1),
				BackgroundColor3 = palette.Grid,
				BackgroundTransparency = 0.9,
				BorderSizePixel = 0,
			})
		)
	end

	return create("Frame")({
		Name = "HitCard",
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = palette.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Interactable = false,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
			create("UIStroke")({
				Color = tone,
				Thickness = 1.5,
				Transparency = 0.45,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			create("UIGradient")({
				Rotation = 90,
				Transparency = NumberSequence.new(0, 0.18),
			}),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 12),
				PaddingTop = UDim.new(0, 10),
				PaddingBottom = UDim.new(0, 10),
			}),
			create("UIListLayout")({
				FillDirection = function()
					return if wide() then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
				end,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = function()
					return UDim.new(0, if wide() then 12 else 4)
				end,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("Frame")({
				Name = "Figure",
				Size = function()
					return if wide() then UDim2.fromOffset(132, 150) else UDim2.fromOffset(96, 108)
				end,
				BackgroundTransparency = 1,
				LayoutOrder = 1,
				[1] = {
					create("Frame")({
						Name = "Plate",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.new(1, 8, 1, 8),
						BackgroundColor3 = palette.Plate,
						BackgroundTransparency = 0.15,
						BorderSizePixel = 0,
						ZIndex = 0,
						[1] = {
							create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
							create("UIGradient")({
								Rotation = 90,
								Color = ColorSequence.new(palette.PlateTop, palette.Plate),
							}),
							gridLines,
						},
					}),
					Figure({ Reading = reading, Size = UDim2.fromScale(1, 1), Ping = props.Ping }),
				},
			}),
			create("Frame")({
				Name = "Info",
				Size = function()
					return UDim2.fromOffset(if wide() then 176 else 118, 0)
				end,
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				[1] = {
					create("UIListLayout")({
						Padding = UDim.new(0, 2),
						HorizontalAlignment = function()
							return if wide()
								then Enum.HorizontalAlignment.Left
								else Enum.HorizontalAlignment.Center
						end,
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Label({
						Name = "Who",
						Text = field(function(current: Reading)
							return string.upper(
								`{current.Name} · {stateWords[current.State] or current.State}`
							)
						end, ""),
						TextSize = Theme.TextSize.Caption,
						Font = Theme.Fonts.Heavy,
						Color = palette.Muted,
						Wrapped = false,
						Visible = wide,
						LayoutOrder = 1,
					}),
					Label({
						Name = "Headline",
						Text = field(function(current: Reading)
							return current.Note
						end, ""),
						TextSize = function()
							return if wide() then Theme.TextSize.Body else Theme.TextSize.Caption
						end,
						Font = Theme.Fonts.Heavy,
						Color = tone,
						XAlignment = Enum.TextXAlignment.Left,
						Wrapped = true,
						LayoutOrder = 2,
					}),
					Label({
						Name = "More",
						Text = field(function(current: Reading)
							local extra = #current.Injuries - 1
							return if extra > 0 then `+{extra} more` else ""
						end, ""),
						TextSize = Theme.TextSize.Caption,
						Color = palette.Muted,
						Wrapped = false,
						Visible = function()
							local current = reading()
							return wide() and current ~= nil and #current.Injuries > 1
						end,
						LayoutOrder = 3,
					}),
					create("Frame")({
						Name = "Vitals",
						Size = UDim2.new(1, 0, 0, 26),
						BackgroundTransparency = 1,
						LayoutOrder = 4,
						[1] = {
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								HorizontalAlignment = function()
									return if wide()
										then Enum.HorizontalAlignment.Left
										else Enum.HorizontalAlignment.Center
								end,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								Padding = UDim.new(0, 4),
								SortOrder = Enum.SortOrder.LayoutOrder,
							}),
							create("Frame")({
								Name = "Heart",
								Size = UDim2.fromOffset(22, 22),
								BackgroundTransparency = 1,
								LayoutOrder = 1,
								[1] = {
									Icon({
										Icon = "Heart",
										AnchorPoint = Vector2.new(0.5, 0.5),
										Position = UDim2.fromScale(0.5, 0.5),
										Size = function()
											local size = 18 + 4 * beat()
											return UDim2.fromOffset(size, size)
										end,
										Color = field(function(current: Reading)
											return if current.Pulse <= 0
												then palette.Bad
												elseif
													current.Pulse >= 110 or current.Pulse < 50
												then palette.Warn
												else palette.Good
										end, palette.Muted),
									}),
								},
							}),
							Label({
								Name = "Bpm",
								Text = field(function(current: Reading)
									return tostring(math.round(current.Pulse))
								end, "--"),
								Size = UDim2.fromOffset(0, 22),
								AutomaticSize = Enum.AutomaticSize.X,
								TextSize = Theme.TextSize.Caption,
								Font = Theme.Fonts.Heavy,
								Color = palette.Text,
								Wrapped = false,
								LayoutOrder = 2,
							}),
							create("Frame")({
								Name = "Gap",
								Size = UDim2.fromOffset(6, 1),
								BackgroundTransparency = 1,
								LayoutOrder = 3,
							}),
							Icon({
								Name = "Drop",
								Icon = "Drop",
								Size = UDim2.fromOffset(18, 18),
								Color = palette.Blood,
								LayoutOrder = 4,
							}),
							Label({
								Name = "Blood",
								Text = field(function(current: Reading)
									return `{math.round(current.Blood)}%`
								end, "--"),
								Size = UDim2.fromOffset(0, 22),
								AutomaticSize = Enum.AutomaticSize.X,
								TextSize = Theme.TextSize.Caption,
								Font = Theme.Fonts.Heavy,
								Color = field(function(current: Reading)
									return if current.Blood <= 60
										then palette.Bad
										elseif current.Blood <= 85 then palette.Warn
										else palette.Text
								end, palette.Text),
								Wrapped = false,
								LayoutOrder = 5,
							}),
						},
					}),
				},
			}),
		},
	})
end

return HitCard
