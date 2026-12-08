--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Images = require(ReplicatedStorage.Assets.Images)
local Config = require(ReplicatedStorage.Config.Law)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Bar = require(script.Parent.Parent.Widgets.Bar)
local Input = require(script.Parent.Parent.Input)
local Label = require(script.Parent.Parent.Widgets.Label)

local create = Vide.create

local starSize, starGap = 26, 3
local rowWidth = Config.MaxStars * starSize + (Config.MaxStars - 1) * starGap
local bannerSeconds = 2.6
local banners = { [Config.Notices.Busted] = "BUSTED", [Config.Notices.Wasted] = "WASTED" }

local function star(law: any, index: number): GuiObject
	local function lit(): boolean
		return index <= law:GetStars()
	end
	return create("ImageLabel")({
		Name = `Star{index}`,
		Size = UDim2.fromOffset(starSize, starSize),
		LayoutOrder = index,
		BackgroundTransparency = 1,
		Image = Images.Law.Star,
		ImageColor3 = Theme.Colors.Background,
		ImageTransparency = 0.45,
		[1] = {
			create("ImageLabel")({
				Name = "Fill",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, -1),
				Size = UDim2.new(1, -4, 1, -4),
				BackgroundTransparency = 1,
				Image = Images.Law.Star,
				ImageColor3 = function()
					return if lit() then Theme.Colors.Gold else Theme.Colors.TextMuted
				end,
				ImageTransparency = function()
					if not lit() then
						return 0.55
					end
					return if law:GetPulse() and law:IsSearching() then 0.6 else 0
				end,
			}),
		},
	})
end

local function meter(
	name: string,
	order: number,
	icon: GuiObject,
	value: () -> number,
	shown: () -> boolean
): GuiObject
	return create("Frame")({
		Name = name,
		Size = UDim2.fromOffset(rowWidth, 18),
		LayoutOrder = order,
		BackgroundTransparency = 1,
		Visible = shown,
		[1] = {
			icon,
			Bar({
				Value = value,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.new(1, -24, 0, 6),
				Color = Theme.Colors.Negative,
			}),
		},
	})
end

local Wanted: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local law = context.Controllers.LawController
		local device = Input.UseDevice()
		local shown, tween = VideRipple.useTween(0, { duration = 0.2, easing = "quadOut" })
		local banner, bannerTween = VideRipple.useTween(0, { duration = 0.25, easing = "quadOut" })
		local title = Vide.source("")
		Vide.effect(function()
			tween:setGoal(if law:GetStars() > 0 then 1 else 0)
		end)
		Vide.effect(function()
			local flash = law:GetFlash()
			local text = banners[flash.Kind]
			if not text or os.clock() - flash.Stamp > bannerSeconds then
				return
			end
			title(text)
			bannerTween:setGoal(1)
			local thread = task.delay(bannerSeconds, function()
				bannerTween:setGoal(0)
			end)
			Vide.cleanup(function()
				task.cancel(thread)
			end)
		end)
		local stars: { any } = {
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, starGap),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		}
		for index = 1, Config.MaxStars do
			table.insert(stars, star(law, index))
		end
		return create("Frame")({
			Name = "Wanted",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Interactable = false,
			[1] = {
				create("Frame")({
					Name = "Dim",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.new(1, Theme.SafeAreaBleed * 2, 1, Theme.SafeAreaBleed * 2),
					BackgroundColor3 = Theme.Colors.Backdrop,
					BackgroundTransparency = function()
						return 1 - 0.45 * banner()
					end,
					BorderSizePixel = 0,
					Visible = function()
						return banner() > 0.01
					end,
				}),
				Label({
					Name = "Banner",
					Text = title,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.42),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					TextSize = Theme.TextSize.Display,
					Font = Theme.Fonts.Heavy,
					Color = Theme.Colors.Negative,
					Transparency = function()
						return 1 - banner()
					end,
					Wrapped = false,
					Outlined = true,
				}),
				create("Frame")({
					Name = "Corner",
					AnchorPoint = Vector2.new(1, 0),
					Position = function()
						local scale = context.Scale()
						local touch = device() == "Touch"
						local corner = if context.Size().Y < 500 then 56 else 66
						local top = if touch
							then Theme.Spacing.Small
							else Theme.Spacing.Small * 2 + corner * scale
						local inset = Theme.Spacing.Medium + (if touch then 92 else 134) * scale
						return UDim2.new(1, -inset + 24 * (1 - shown()), 0, top + 4 * scale)
					end,
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							HorizontalAlignment = Enum.HorizontalAlignment.Right,
							Padding = UDim.new(0, 4),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						create("CanvasGroup")({
							Name = "Stars",
							Size = UDim2.fromOffset(rowWidth, starSize),
							LayoutOrder = 1,
							BackgroundTransparency = 1,
							GroupTransparency = function()
								return 1 - shown()
							end,
							Visible = function()
								return shown() > 0.01
							end,
							[1] = stars,
						}),
						meter(
							"Arrest",
							2,
							create("ImageLabel")({
								Name = "Cuffs",
								AnchorPoint = Vector2.new(0, 0.5),
								Position = UDim2.fromScale(0, 0.5),
								Size = UDim2.fromOffset(18, 18),
								BackgroundTransparency = 1,
								Image = Images.Law.Cuffs,
								ImageColor3 = function()
									return if law:GetPulse() then Theme.Colors.Negative else Theme.Colors.Text
								end,
							}),
							function()
								return law:GetArrest()
							end,
							function()
								return law:GetArrest() > 0
							end
						),
					},
				}),
			},
		})
	end,
}

return Wanted
