--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Cue = require(script.Parent.Parent.Parent.Cue)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)
local Shine = require(script.Parent.Parent.Parent.Widgets.Shine)
local Prize = require(script.Parent.Prize)

local create = Vide.create

export type State = "Claimed" | "Today" | "Next" | "Ahead"
export type Props = {
	Name: string,
	Size: UDim2,
	LayoutOrder: number,
	Day: () -> number,
	Prize: () -> Prize.Prize,
	State: () -> State,
	Phase: () -> number,
	Claim: () -> (),
}

type Look = { Plate: ColorSequence, Accent: Color3 }

local function look(top: Color3, bottom: Color3, accent: Color3): Look
	return table.freeze({ Plate = ColorSequence.new(top, bottom), Accent = accent })
end

local jackpotLook = look(Color3.fromRGB(214, 158, 44), Color3.fromRGB(104, 62, 14), Theme.Colors.Gold)
local looks: { [Prize.Tone]: Look } = {
	Kos = look(Color3.fromRGB(164, 122, 40), Color3.fromRGB(82, 54, 20), Theme.Colors.Gold),
	Event = look(Color3.fromRGB(176, 58, 50), Color3.fromRGB(88, 24, 32), Theme.Colors.Negative),
	Trial = look(Color3.fromRGB(40, 164, 204), Color3.fromRGB(20, 66, 118), Color3.fromRGB(74, 200, 240)),
	Tool = look(Color3.fromRGB(44, 132, 84), Color3.fromRGB(22, 64, 48), Theme.Colors.Positive),
	Jackpot = jackpotLook,
}
local rim = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.5, Color3.new(0.45, 0.45, 0.45)),
	ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
})
local ink = Theme.Colors.SelectedText
local checkSize = 24
local artInset = 10
local wideArt = 0.4

local Day = {}

local function chipText(props: Props): string
	local state = props.State()
	return if state == "Today" then "TODAY" elseif state == "Next" then "TOMORROW" else `DAY {props.Day()}`
end

local function chip(props: Props, order: number?): GuiObject
	local function today(): boolean
		return props.State() == "Today"
	end
	return create("TextLabel")({
		Name = "Chip",
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		BackgroundColor3 = function()
			return if today() then Theme.Colors.Gold else Theme.Colors.Background
		end,
		BackgroundTransparency = function()
			return if today() then 0 else 0.35
		end,
		BorderSizePixel = 0,
		ZIndex = 4,
		Interactable = false,
		Text = function()
			return chipText(props)
		end,
		TextSize = Theme.TextSize.Caption,
		FontFace = Theme.Fonts.Heavy,
		TextColor3 = function()
			return if today() then ink else Theme.Colors.Text
		end,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Small) }),
			create("UIPadding")({ PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
		},
	})
end

local function check(props: Props): GuiObject
	return create("Frame")({
		Name = "Check",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(checkSize, checkSize),
		BackgroundColor3 = Theme.Colors.Accent,
		BorderSizePixel = 0,
		ZIndex = 4,
		Visible = function()
			return props.State() == "Claimed"
		end,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			Icon({
				Icon = "Check",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.7, 0.7),
			}),
		},
	})
end

type Picture = {
	Name: string,
	Art: () -> Prize.Art,
	Size: UDim2,
	Position: (UDim2 | () -> UDim2)?,
	AnchorPoint: Vector2?,
	Transparency: (() -> number)?,
	Visible: (() -> boolean)?,
	LayoutOrder: number?,
	ZIndex: number?,
}

local function picture(props: Picture): GuiObject
	local art = props.Art
	return create("ImageLabel")({
		Name = props.Name,
		AnchorPoint = props.AnchorPoint,
		Position = props.Position,
		Size = props.Size,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Visible = props.Visible,
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Interactable = false,
		Image = function()
			return art().Image
		end,
		ImageRectOffset = function()
			return art().Offset
		end,
		ImageRectSize = function()
			return art().Size
		end,
		ImageTransparency = props.Transparency,
	})
end

local function usePop(props: Props): () -> number
	local pop, spring = VideRipple.useSpring(1, { frequency = 3.2, dampingRatio = 0.42 })
	local last: State? = nil
	Vide.effect(function()
		local state: State = props.State()
		local before = last
		last = state
		if before == "Today" and state == "Claimed" then
			spring:setPosition(1.14)
			spring:setGoal(1)
		end
	end)
	return pop
end

local function shell(props: Props, body: GuiObject): GuiObject
	return create("TextButton")({
		Name = props.Name,
		Size = props.Size,
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Interactable = function()
			return props.State() == "Today"
		end,
		Activated = function()
			Cue.Play("Click")
			props.Claim()
		end,
		[1] = { body },
	})
end

function Day.Card(props: Props): GuiObject
	local pop = usePop(props)
	local function claimed(): boolean
		return props.State() == "Claimed"
	end
	local function today(): boolean
		return props.State() == "Today"
	end
	local function tone(): Look
		return looks[props.Prize().Tone]
	end
	return shell(
		props,
		create("Frame")({
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Colors.Background,
			BackgroundTransparency = Theme.Transparency.Card,
			BorderSizePixel = 0,
			[1] = {
				create("UIScale")({ Scale = pop }),
				create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
				create("UIStroke")({
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Color = function()
						return if today() then Theme.Colors.Gold else tone().Accent
					end,
					Thickness = function()
						return if today() then 2 else Theme.StrokeThickness
					end,
					Transparency = function()
						local state = props.State()
						return if state == "Today"
							then 0
							elseif state == "Next" then 0.4
							elseif state == "Claimed" then 1
							else 0.82
					end,
				}),
				create("Frame")({
					Name = "Plate",
					Position = UDim2.fromOffset(5, 5),
					Size = UDim2.new(1, -10, 1, -34),
					BackgroundColor3 = Theme.Colors.Text,
					BackgroundTransparency = function()
						return if claimed() then 0.65 else 0
					end,
					BorderSizePixel = 0,
					[1] = {
						create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
						create("UIGradient")({
							Rotation = 90,
							Color = function()
								return tone().Plate
							end,
						}),
						picture({
							Name = "Art",
							Art = function()
								return props.Prize().Art
							end,
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = function()
								local bob = if today() then math.sin(props.Phase() * math.pi * 2) * 2 else 0
								return UDim2.new(0.5, 0, 0.5, bob)
							end,
							Size = UDim2.new(1, -artInset, 1, -6),
							Transparency = function()
								return if claimed() then 0.55 else 0
							end,
							ZIndex = 2,
						}),
						create("TextLabel")({
							Name = "Tag",
							AnchorPoint = Vector2.new(1, 1),
							Position = UDim2.new(1, -4, 1, -4),
							Size = UDim2.fromOffset(0, 20),
							AutomaticSize = Enum.AutomaticSize.X,
							BackgroundColor3 = Theme.Colors.Background,
							BackgroundTransparency = 0.25,
							BorderSizePixel = 0,
							ZIndex = 3,
							Interactable = false,
							Visible = function()
								return props.Prize().Tag ~= "" and not claimed()
							end,
							Text = function()
								return props.Prize().Tag
							end,
							TextSize = Theme.TextSize.Caption,
							FontFace = Theme.Fonts.Heavy,
							TextColor3 = Theme.Colors.Text,
							[1] = {
								create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Small) }),
								create("UIPadding")({
									PaddingLeft = UDim.new(0, 5),
									PaddingRight = UDim.new(0, 5),
								}),
							},
						}),
					},
				}),
				create("Frame")({
					Name = "Top",
					Position = UDim2.fromOffset(8, 8),
					Size = UDim2.new(1, -16, 0, 22),
					BackgroundTransparency = 1,
					ZIndex = 4,
					[1] = { chip(props) },
				}),
				check(props),
				create("TextLabel")({
					Name = "Prize",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 4, 1, -4),
					Size = UDim2.new(1, -8, 0, 22),
					BackgroundTransparency = 1,
					Interactable = false,
					Text = function()
						return string.upper(props.Prize().Name)
					end,
					TextSize = Theme.TextSize.Caption,
					FontFace = Theme.Fonts.Heavy,
					TextColor3 = function()
						return if claimed()
							then Theme.Colors.TextMuted
							elseif today() then Theme.Colors.Gold
							else Theme.Colors.Text
					end,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
				Shine({ Phase = props.Phase, Radius = Theme.Radius.Medium, Visible = today }),
			},
		})
	)
end

local function bonusText(prize: Prize.Prize): string
	local parts: { string } = {}
	for _, extra in prize.Extras do
		table.insert(parts, extra.Label)
	end
	return if #parts > 0 then "+ " .. table.concat(parts, " + ") else ""
end

function Day.Jackpot(props: Props): GuiObject
	local pop = usePop(props)
	local function claimed(): boolean
		return props.State() == "Claimed"
	end
	local function extra(slot: number): Prize.Art?
		local found = props.Prize().Extras[slot]
		return found and found.Art
	end
	local extras: { any } = {
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 2),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for slot = 1, 2 do
		table.insert(
			extras,
			picture({
				Name = `Extra{slot}`,
				Art = function()
					return extra(slot) or props.Prize().Art
				end,
				Size = UDim2.fromOffset(34, 34),
				LayoutOrder = slot,
				Visible = function()
					return extra(slot) ~= nil
				end,
			})
		)
	end
	return shell(
		props,
		create("Frame")({
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Colors.Text,
			BackgroundTransparency = function()
				return if claimed() then 0.65 else 0
			end,
			BorderSizePixel = 0,
			[1] = {
				create("UIScale")({ Scale = pop }),
				create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
				create("UIGradient")({ Color = jackpotLook.Plate }),
				create("UIStroke")({
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Color = Theme.Colors.Gold,
					Thickness = 2,
					Transparency = function()
						return if claimed() then 1 else 0
					end,
					[1] = {
						create("UIGradient")({
							Color = rim,
							Rotation = function()
								return props.Phase() * 360
							end,
						}),
					},
				}),
				picture({
					Name = "Art",
					Art = function()
						return props.Prize().Art
					end,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function()
						local bob = if claimed() then 0 else math.sin(props.Phase() * math.pi * 2) * 2
						return UDim2.new(0, 6, 0.5, bob)
					end,
					Size = UDim2.new(wideArt, 0, 1, -12),
					Transparency = function()
						return if claimed() then 0.55 else 0
					end,
					ZIndex = 2,
				}),
				create("Frame")({
					Name = "Extras",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 4, 1, -3),
					Size = UDim2.new(wideArt, 0, 0, 34),
					BackgroundTransparency = 1,
					ZIndex = 3,
					Visible = function()
						return not claimed()
					end,
					[1] = extras,
				}),
				create("Frame")({
					Name = "Copy",
					Position = UDim2.new(wideArt, 14, 0, 0),
					Size = UDim2.new(1 - wideArt, -22, 1, 0),
					BackgroundTransparency = 1,
					ZIndex = 2,
					[1] = {
						create("UIListLayout")({
							VerticalAlignment = Enum.VerticalAlignment.Center,
							Padding = UDim.new(0, 1),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						chip(props, 1),
						create("TextLabel")({
							Name = "Prize",
							Size = UDim2.new(1, 0, 0, 24),
							LayoutOrder = 2,
							BackgroundTransparency = 1,
							Interactable = false,
							Text = function()
								return string.upper(props.Prize().Name)
							end,
							TextSize = Theme.TextSize.Body,
							FontFace = Theme.Fonts.Heavy,
							TextColor3 = Theme.Colors.Text,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTruncate = Enum.TextTruncate.AtEnd,
						}),
						create("TextLabel")({
							Name = "Note",
							Size = UDim2.new(1, 0, 0, 18),
							LayoutOrder = 3,
							BackgroundTransparency = 1,
							Interactable = false,
							Text = function()
								return if props.Prize().Tag == "KEEP" then "YOURS TO KEEP" else "JACKPOT"
							end,
							TextSize = Theme.TextSize.Caption,
							FontFace = Theme.Fonts.Heavy,
							TextColor3 = Theme.Colors.TextSoft,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTruncate = Enum.TextTruncate.AtEnd,
						}),
						create("TextLabel")({
							Name = "Bonus",
							Size = UDim2.new(1, 0, 0, 18),
							LayoutOrder = 4,
							BackgroundTransparency = 1,
							Interactable = false,
							Visible = function()
								return #props.Prize().Extras > 0
							end,
							Text = function()
								return bonusText(props.Prize())
							end,
							TextSize = Theme.TextSize.Caption,
							FontFace = Theme.Fonts.Heavy,
							TextColor3 = Theme.Colors.Text,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTruncate = Enum.TextTruncate.AtEnd,
						}),
					},
				}),
				check(props),
				Shine({
					Phase = props.Phase,
					Lead = 0.5,
					Radius = Theme.Radius.Medium,
					Visible = function()
						return not claimed()
					end,
				}),
			} :: { any },
		})
	)
end

return Day
