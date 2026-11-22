--!strict

local Theme = {
	Colors = table.freeze({
		Background = Color3.fromRGB(22, 24, 31),
		Surface = Color3.fromRGB(38, 41, 52),
		Border = Color3.fromRGB(72, 78, 96),
		Text = Color3.fromRGB(242, 244, 248),
		TextMuted = Color3.fromRGB(162, 168, 184),
		Accent = Color3.fromRGB(255, 194, 51),
		AccentText = Color3.fromRGB(33, 24, 4),
		Disabled = Color3.fromRGB(78, 82, 94),
		Positive = Color3.fromRGB(86, 211, 135),
		Negative = Color3.fromRGB(239, 83, 80),
		Backdrop = Color3.new(0, 0, 0),
		Outline = Color3.new(0, 0, 0),
	}),
	Fonts = table.freeze({
		Body = Font.fromEnum(Enum.Font.BuilderSansMedium),
		Bold = Font.fromEnum(Enum.Font.BuilderSansBold),
		Heavy = Font.fromEnum(Enum.Font.BuilderSansExtraBold),
	}),
	TextSize = table.freeze({
		Caption = 16,
		Body = 20,
		Title = 28,
		Display = 40,
	}),
	Spacing = table.freeze({
		Small = 8,
		Medium = 16,
		Large = 24,
	}),
	Radius = table.freeze({
		Small = 8,
		Medium = 12,
		Large = 18,
	}),
	StrokeThickness = 2,
	ButtonSize = Vector2.new(200, 60),
	HeaderHeight = 76,
	BackdropTransparency = 0.45,
	SafeAreaBleed = 200,
	DisplayOrder = table.freeze({
		Hud = 0,
		Modal = 10,
		Overlay = 20,
	}),
	Insets = table.freeze({
		Hud = Enum.ScreenInsets.CoreUISafeInsets,
		Modal = Enum.ScreenInsets.DeviceSafeInsets,
		Overlay = Enum.ScreenInsets.CoreUISafeInsets,
	}),
	Scale = table.freeze({
		Reference = Vector2.new(1280, 720),
		Minimum = 0.75,
		Maximum = 1.25,
		Margin = 16,
	}),
	Motion = table.freeze({
		ScreenSeconds = 0.18,
		ModalSlide = 24,
		HoverScale = 1.04,
		PressScale = 0.95,
		PressFrequency = 4,
		PressDamping = 0.65,
	}),
}

function Theme.ContentScale(size: Vector2): number
	local scale = Theme.Scale
	return math.clamp(
		math.min(size.X / scale.Reference.X, size.Y / scale.Reference.Y),
		scale.Minimum,
		scale.Maximum
	)
end

return table.freeze(Theme)
