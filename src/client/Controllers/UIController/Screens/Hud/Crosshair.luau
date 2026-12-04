--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)
local State = require(script.Parent.State)

local create = Vide.create

local Crosshair = {}

local function unpackColor(value: any): Color3
	if type(value) ~= "number" then
		return Theme.Colors.Text
	end
	return Color3.fromRGB(value // 65536 % 256, value // 256 % 256, value % 256)
end

local function bar(
	name: string,
	color: () -> Color3,
	size: () -> UDim2,
	position: () -> UDim2,
	visible: () -> boolean
): GuiObject
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundColor3 = color,
		BorderColor3 = Theme.Colors.Outline,
		BorderSizePixel = 1,
		Visible = visible,
	})
end

function Crosshair.Render(state: State.State): GuiObject
	local context = state.Context
	local enabled = context.Data({ "Settings", "Marker" })
	local style = context.Data({ "Settings", "MarkerStyle" })
	local colorSetting = context.Data({ "Settings", "MarkerColor" })
	local sizeSetting = context.Data({ "Settings", "MarkerSize" })

	local pop, popTween = VideRipple.useTween(1, { duration = 0.14, easing = "quadOut" })
	local fade, fadeTween = VideRipple.useTween(1, { duration = 0.22, easing = "quadIn" })
	local koPop, koTween = VideRipple.useTween(1, { duration = 0.3, easing = "backOut" })
	local koFade, koFadeTween = VideRipple.useTween(1, { duration = 0.45, easing = "quadIn" })
	local decisive = Vide.source(false)
	local seenMarker = 0
	local seenKo = -1

	local kos = context.Data({ "Kos" })
	Vide.effect(function()
		local marker = state.Sandbox:GetMarker()
		if marker.Stamp == seenMarker or marker.Stamp == 0 then
			return
		end
		seenMarker = marker.Stamp
		decisive(marker.Decisive)
		popTween:setPosition(if marker.Decisive then 1.45 else 1.2)
		popTween:setGoal(1)
		fadeTween:setPosition(0)
		fadeTween:setGoal(1)
	end)
	Vide.effect(function()
		local value = kos()
		local count = if type(value) == "number" then value else 0
		if count <= seenKo then
			seenKo = count
			return
		end
		local first = seenKo == -1
		seenKo = count
		if first then
			return
		end
		koTween:setPosition(0.4)
		koTween:setGoal(1)
		koFadeTween:setPosition(0)
		koFadeTween:setGoal(1)
	end)

	local scoped = Vide.source(false)
	local player = Players.LocalPlayer
	if player then
		local function read()
			local value = player:GetAttribute("Scoped")
			scoped(value == true or (type(value) == "number" and value > 0))
		end
		read()
		Vide.cleanup(player:GetAttributeChangedSignal("Scoped"):Connect(read))
	end

	local function kind(): number
		local value = style()
		return if type(value) == "number" then value else 1
	end
	local function color(): Color3
		return unpackColor(colorSetting())
	end
	local function span(): number
		local percent = sizeSetting()
		local factor = if type(percent) == "number" then percent / 50 else 1
		local height = context.Size().Y
		return height * (if state.Compact() then 0.07 else 0.045) * 0.5 * factor
	end
	local function lines(): boolean
		return kind() <= 2 and not scoped()
	end
	local function aiming(): number
		return if state.Sandbox:GetReticle() ~= "None" then 0.75 else 1
	end
	local function arm(x: number, y: number): () -> UDim2
		return function()
			local reach = span() * aiming()
			return UDim2.new(0.5, x * reach * 0.6, 0.5, y * reach * 0.6)
		end
	end
	local function armSize(horizontal: boolean): () -> UDim2
		return function()
			local length = math.max(4, span() * 0.55)
			return if horizontal then UDim2.fromOffset(length, 2) else UDim2.fromOffset(2, length)
		end
	end
	local function markArm(rotation: number): GuiObject
		return create("Frame")({
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local radians = math.rad(rotation)
				local reach = span() * 0.55
				return UDim2.new(0.5, math.cos(radians) * reach, 0.5, math.sin(radians) * reach)
			end,
			Size = function()
				return UDim2.fromOffset(math.max(6, span() * 0.5), 3)
			end,
			Rotation = rotation,
			BackgroundColor3 = function()
				return if decisive() then Theme.Colors.Gold else Theme.Colors.Text
			end,
			BackgroundTransparency = fade,
			BorderSizePixel = 0,
		})
	end

	return create("Frame")({
		Name = "Crosshair",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			if state.Centered() then
				return UDim2.fromScale(0.5, 0.5)
			end
			local at = state.Sandbox:GetPointer()
			return UDim2.fromOffset(at.X, at.Y)
		end,
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Interactable = false,
		Visible = function()
			return state.Sandbox:IsPointing() and enabled() ~= false and not state.Clean()
		end,
		[1] = {
			bar("Up", color, armSize(false), arm(0, -1), lines),
			bar("Down", color, armSize(false), arm(0, 1), lines),
			bar("Left", color, armSize(true), arm(-1, 0), lines),
			bar("Right", color, armSize(true), arm(1, 0), lines),
			create("Frame")({
				Name = "Dot",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(5, 5),
				BackgroundColor3 = color,
				BorderColor3 = Theme.Colors.Outline,
				BorderSizePixel = 1,
				Visible = function()
					return kind() >= 3 and not scoped()
				end,
			}),
			create("Frame")({
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = function()
					local size = span() * 1.4
					return UDim2.fromOffset(size, size)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					return kind() == 4 and not scoped()
				end,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					create("UIStroke")({ Color = color, Thickness = 2 }),
				},
			}),
			create("Frame")({
				Name = "HitMarker",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(0, 0),
				BackgroundTransparency = 1,
				Visible = function()
					return fade() < 1
				end,
				[1] = {
					create("UIScale")({ Scale = pop }),
					markArm(45),
					markArm(135),
					markArm(225),
					markArm(315),
				},
			}),
			Icon({
				Name = "KoMark",
				Icon = "Ko",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = function()
					local size = span() * 2.6 * koPop()
					return UDim2.fromOffset(size, size)
				end,
				Color = Theme.Colors.Gold,
				Transparency = koFade,
				Visible = function()
					return koFade() < 1
				end,
			}),
		},
	})
end

return Crosshair
