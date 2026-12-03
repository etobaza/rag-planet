--!strict

export type Kind = "Primary" | "Secondary" | "Stop" | "Robux" | "Selected" | "Locked" | "Disabled"

local function gradient(top: Color3, bottom: Color3): ColorSequence
	return ColorSequence.new(top, bottom)
end

local Theme = {
	Colors = table.freeze({
		Background = Color3.fromRGB(0, 0, 0),
		Surface = Color3.fromRGB(48, 53, 60),
		Border = Color3.fromRGB(10, 11, 14),
		Text = Color3.fromRGB(255, 255, 255),
		TextSoft = Color3.fromRGB(217, 221, 226),
		TextMuted = Color3.fromRGB(163, 170, 178),
		Accent = Color3.fromRGB(30, 132, 73),
		AccentText = Color3.fromRGB(255, 255, 255),
		Disabled = Color3.fromRGB(28, 31, 35),
		DisabledText = Color3.fromRGB(125, 132, 139),
		Positive = Color3.fromRGB(63, 214, 122),
		Negative = Color3.fromRGB(239, 91, 75),
		Gold = Color3.fromRGB(232, 188, 74),
		HitLine = Color3.fromRGB(244, 196, 106),
		Robux = Color3.fromRGB(106, 63, 214),
		Selected = Color3.fromRGB(237, 239, 242),
		SelectedText = Color3.fromRGB(20, 23, 28),
		Locked = Color3.fromRGB(58, 63, 69),
		LockedText = Color3.fromRGB(174, 180, 186),
		LockedTint = Color3.fromRGB(108, 113, 118),
		KeyPill = Color3.fromRGB(43, 47, 53),
		New = Color3.fromRGB(30, 133, 83),
		Ring = Color3.fromRGB(213, 216, 220),
		Stat = Color3.fromRGB(241, 221, 224),
		Hurt = Color3.fromRGB(40, 22, 70),
		Backdrop = Color3.new(0, 0, 0),
		Outline = Color3.new(0, 0, 0),
	}),
	Gradients = table.freeze({
		Primary = gradient(Color3.fromRGB(30, 132, 73), Color3.fromRGB(26, 122, 66)),
		Secondary = gradient(Color3.fromRGB(48, 53, 60), Color3.fromRGB(39, 43, 49)),
		Stop = gradient(Color3.fromRGB(212, 57, 44), Color3.fromRGB(190, 48, 37)),
		Robux = gradient(Color3.fromRGB(106, 63, 214), Color3.fromRGB(91, 50, 192)),
	}),
	Transparency = table.freeze({
		Window = 0.16,
		Tile = 0.24,
		Card = 0.42,
		Tooltip = 0.08,
		Toast = 0.2,
		Track = 0.86,
		Round = 0.55,
		Ring = 0.25,
		Selection = 0.86,
	}),
	Fonts = table.freeze({
		Body = Font.fromEnum(Enum.Font.BuilderSansMedium),
		Bold = Font.fromEnum(Enum.Font.BuilderSansBold),
		Heavy = Font.fromEnum(Enum.Font.BuilderSansExtraBold),
	}),
	TextSize = table.freeze({
		Caption = 16,
		Body = 20,
		Heading = 24,
		Title = 28,
		Display = 40,
	}),
	Spacing = table.freeze({
		Small = 6,
		Medium = 12,
		Large = 20,
	}),
	Radius = table.freeze({
		Small = 5,
		Medium = 8,
		Large = 12,
	}),
	StrokeThickness = 1.5,
	ButtonSize = Vector2.new(200, 60),
	HeaderHeight = 72,
	BackdropTransparency = 0.8,
	BlurSize = 10,
	SafeAreaBleed = 200,
	DisplayOrder = table.freeze({
		World = -1,
		Hud = 0,
		Modal = 10,
		Overlay = 20,
	}),
	Insets = table.freeze({
		World = Enum.ScreenInsets.None,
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
		OpenSeconds = 0.24,
		CloseSeconds = 0.12,
		ModalSlide = 0.03,
		HoverScale = 1.03,
		PressScale = 0.975,
		PressFrequency = 6,
		PressDamping = 0.7,
		Sheen = 0.9,
		BarSeconds = 0.18,
		CardStagger = 0.016,
		CacheSeconds = 120,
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
