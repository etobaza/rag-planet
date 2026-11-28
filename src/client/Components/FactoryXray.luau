--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Component = require(ReplicatedStorage.Packages.Component)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Controllers.UIController.Theme)
local Label = require(script.Parent.Parent.Controllers.UIController.Widgets.Label)
local Plaque = require(script.Parent.Parent.Controllers.UIController.Widgets.Plaque)
local Markers = require(script.Parent.Markers)

type State = {
	Instance: Model,
	Changed: RBXScriptConnection?,
	Close: (() -> ())?,
}

local create = Vide.create
local regions = {
	{ 0.50, 0.15, 0.12, 0.19, 0 },
	{ 0.50, 0.43, 0.15, 0.29, 0 },
	{ 0.62, 0.44, 0.042, 0.36, -16 },
	{ 0.38, 0.44, 0.042, 0.36, 16 },
	{ 0.55, 0.75, 0.046, 0.37, -8 },
	{ 0.45, 0.75, 0.046, 0.37, 8 },
}

local function panel(enabled: () -> boolean, mask: () -> number, summary: () -> string): { Instance }
	local bones: { Instance } = {}
	for index, bounds in regions do
		local function severity(): number
			local value = mask()
			return if enabled() and value >= 0 then bit32.extract(value, (index - 1) * 2, 2) else -1
		end
		table.insert(
			bones,
			create("Frame")({
				Name = Body.Limbs[index],
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(bounds[1], bounds[2]),
				Size = UDim2.fromScale(bounds[3], bounds[4]),
				Rotation = bounds[5],
				BorderSizePixel = 0,
				BackgroundColor3 = function()
					local state = severity()
					if state == -1 then
						return Theme.Colors.TextMuted
					end
					return if state == 0
						then Theme.Colors.Positive
						elseif state == 1 then Theme.Colors.Gold
						else Theme.Colors.Negative
				end,
				BackgroundTransparency = function()
					local state = severity()
					return if state == -1 then 0.79 elseif state == 2 then 0.66 else 0.12
				end,
				[1] = { create("UICorner")({ CornerRadius = UDim.new(0.4, 0) }) },
			})
		)
	end
	return {
		create("Frame")({
			Name = "ScanReadout",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Colors.Disabled,
			BorderSizePixel = 0,
			[1] = {
				create("Frame")({
					Name = "Skeleton",
					Size = UDim2.fromScale(1, 0.80),
					BackgroundTransparency = 1,
					[1] = bones,
				}),
				Label({
					Name = "ScanSummary",
					Text = function()
						return if enabled() then summary() else "X-RAY BYPASSED"
					end,
					Position = UDim2.fromScale(0, 0.81),
					Size = UDim2.fromScale(1, 0.17),
					AutomaticSize = Enum.AutomaticSize.None,
					XAlignment = Enum.TextXAlignment.Center,
					TextSize = Theme.TextSize.Caption,
					Font = Theme.Fonts.Bold,
					Color = Theme.Colors.TextSoft,
				}),
			},
		}),
	}
end

return function(_controllers: { [string]: any })
	local FactoryXray = Component.new({ Tag = "FactoryXray" }) :: any
	function FactoryXray.Start(self: State)
		local model = self.Instance
		local enabled = Vide.source(model:GetAttribute("ScanEnabled") == true)
		local mask = Vide.source(model:GetAttribute("ScanMask") :: number? or -1)
		local summary = Vide.source(tostring(model:GetAttribute("ScanSummary") or "X-RAY READY"))
		self.Changed = model.AttributeChanged:Connect(function(attribute)
			if attribute == "ScanEnabled" then
				enabled(model:GetAttribute(attribute) == true)
			elseif attribute == "ScanMask" then
				mask(model:GetAttribute(attribute) :: number? or -1)
			elseif attribute == "ScanSummary" then
				summary(tostring(model:GetAttribute(attribute) or "X-RAY READY"))
			end
		end)
		self.Close = Plaque({
			Name = "FactoryXrayReadout",
			Parent = model,
			CFrame = Markers.At(model, "Screen"),
			Size = Vector2.new(6.13, 4.24),
			PixelsPerStud = 43,
			MaxDistance = 85,
			Render = function()
				return panel(enabled, mask, summary)
			end,
		})
	end

	function FactoryXray.Stop(self: State)
		if self.Changed then
			self.Changed:Disconnect()
		end
		if self.Close then
			self.Close()
		end
	end
	return FactoryXray
end
