--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Controllers.UIController.Theme)
local Label = require(script.Parent.Parent.Controllers.UIController.Widgets.Label)
local Plaque = require(script.Parent.Parent.Controllers.UIController.Widgets.Plaque)
local Markers = require(script.Parent.Markers)

type News = {
	Instance: Instance,
	_stop: (() -> ())?,
}

local create = Vide.create
local paper = Theme.Colors.TextSoft
local ink = Theme.Colors.Border
local quiet = "Quiet day at the park"

local function face(headline: () -> string): { Instance }
	return {
		create("Frame")({
			Name = "Page",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = paper,
			BorderSizePixel = 0,
			[1] = {
				create("UIPadding")({
					PaddingTop = UDim.new(0, 4),
					PaddingBottom = UDim.new(0, 4),
					PaddingLeft = UDim.new(0, Theme.Spacing.Small),
					PaddingRight = UDim.new(0, Theme.Spacing.Small),
				}),
				create("UIListLayout")({
					Padding = UDim.new(0, 3),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Label({
					Name = "Masthead",
					Text = "PARK NEWS",
					TextSize = Theme.TextSize.Caption,
					Font = Theme.Fonts.Heavy,
					Color = ink,
					XAlignment = Enum.TextXAlignment.Center,
					LayoutOrder = 1,
				}),
				create("Frame")({
					Name = "Rule",
					Size = UDim2.new(1, 0, 0, 2),
					BackgroundColor3 = ink,
					BorderSizePixel = 0,
					LayoutOrder = 2,
				}),
				Label({
					Name = "Headline",
					Text = headline,
					TextSize = Theme.TextSize.Caption,
					Font = Theme.Fonts.Bold,
					Color = ink,
					XAlignment = Enum.TextXAlignment.Center,
					YAlignment = Enum.TextYAlignment.Top,
					LayoutOrder = 3,
				}),
			},
		}),
	}
end

return function(controllers: { [string]: any })
	local SandboxNews = Component.new({ Tag = "SandboxNews" }) :: any

	local function headline(): string
		local playground = controllers.PlaygroundController
		local text = if playground then playground:GetNews() else ""
		return if text ~= "" then text else quiet
	end

	function SandboxNews.Start(self: News)
		local model = self.Instance
		if not model:IsA("Model") then
			return
		end
		self._stop = Plaque({
			Name = "Front",
			Parent = model,
			CFrame = Markers.At(model, "Face"),
			Size = Markers.Face(Markers.Part(model, "Window"), Vector2.new(1.3, 1), 0.08),
			PixelsPerStud = 110,
			LightInfluence = 1,
			MaxDistance = 60,
			Render = function()
				return face(headline)
			end,
		})
	end

	function SandboxNews.Stop(self: News)
		if self._stop then
			self._stop()
			self._stop = nil
		end
	end

	return SandboxNews
end
