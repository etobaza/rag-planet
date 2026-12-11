--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Catalog = require(script.Parent.Catalog)

local create = Vide.create

export type Tone = { Plate: ColorSequence, Accent: Color3, Ink: Color3, Shiny: boolean }
export type Board = {
	Phase: () -> number,
	Appear: () -> boolean,
	Size: () -> number,
	Countdown: () -> string,
	Gifting: () -> boolean,
	Owned: (item: Catalog.Item) -> boolean,
	Buy: (item: Catalog.Item) -> (),
}

local function tone(top: Color3, bottom: Color3, accent: Color3, ink: Color3, shiny: boolean): Tone
	return table.freeze({ Plate = ColorSequence.new(top, bottom), Accent = accent, Ink = ink, Shiny = shiny })
end

local dark = Color3.fromRGB(20, 23, 28)
local light = Theme.Colors.Text
local Look = {
	Robux = utf8.char(0xE002),
	Tones = table.freeze({
		Plain = tone(
			Color3.fromRGB(86, 58, 168),
			Color3.fromRGB(42, 30, 92),
			Theme.Colors.Robux,
			light,
			false
		),
		Gold = tone(Color3.fromRGB(214, 158, 44), Color3.fromRGB(104, 62, 14), Theme.Colors.Gold, dark, true),
		Hot = tone(
			Color3.fromRGB(226, 84, 58),
			Color3.fromRGB(112, 28, 38),
			Theme.Colors.Negative,
			light,
			true
		),
		Fresh = tone(
			Color3.fromRGB(40, 164, 204),
			Color3.fromRGB(20, 66, 118),
			Color3.fromRGB(74, 200, 240),
			dark,
			true
		),
		Cheap = tone(
			Color3.fromRGB(44, 132, 84),
			Color3.fromRGB(22, 64, 48),
			Theme.Colors.Positive,
			dark,
			false
		),
		Mid = tone(Color3.fromRGB(164, 122, 40), Color3.fromRGB(82, 54, 20), Theme.Colors.Gold, dark, false),
		Big = tone(
			Color3.fromRGB(176, 58, 50),
			Color3.fromRGB(88, 24, 32),
			Theme.Colors.Negative,
			light,
			false
		),
	}) :: { [Catalog.Tone]: Tone },
}

function Look.Clock(seconds: number): string
	return string.format("%02d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
end

function Look.Chip(text: () -> string, color: Color3, ink: Color3, order: number): GuiObject
	return create("TextLabel")({
		Name = "Chip",
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = 4,
		Interactable = false,
		Visible = function()
			return text() ~= ""
		end,
		Text = text,
		TextSize = Theme.TextSize.Caption,
		FontFace = Theme.Fonts.Heavy,
		TextColor3 = ink,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Small) }),
			create("UIPadding")({ PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
		},
	})
end

function Look.Pill(text: () -> string, owned: () -> boolean, lit: () -> boolean): GuiObject
	return create("Frame")({
		Name = "Price",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = function()
			return if owned() then Theme.Colors.Locked else Theme.Colors.Text
		end,
		BorderSizePixel = 0,
		Interactable = false,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			create("UIGradient")({
				Rotation = 90,
				Color = Theme.Gradients.Robux,
				Enabled = function()
					return not owned()
				end,
			}),
			create("Frame")({
				Name = "Sheen",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.Text,
				BackgroundTransparency = function()
					return if lit() and not owned() then Theme.Motion.Sheen else 1
				end,
				BorderSizePixel = 0,
				[1] = { create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }) },
			}),
			create("TextLabel")({
				Name = "Text",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 2,
				Text = text,
				TextSize = Theme.TextSize.Body,
				FontFace = Theme.Fonts.Heavy,
				TextColor3 = function()
					return if owned() then Theme.Colors.LockedText else Theme.Colors.Text
				end,
			}),
		},
	})
end

return table.freeze(Look)
