--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Phase: () -> number,
	Radius: number,
	Lead: number?,
	Sweep: number?,
	Visible: (boolean | () -> boolean)?,
}

local band = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.36, 1),
	NumberSequenceKeypoint.new(0.5, 0.7),
	NumberSequenceKeypoint.new(0.64, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local function Shine(props: Props): GuiObject
	local lead = props.Lead or 0
	local sweep = props.Sweep or 0.26
	return create("Frame")({
		Name = "Shine",
		Size = UDim2.fromScale(1, 1),
		Visible = props.Visible,
		BackgroundColor3 = Theme.Colors.Text,
		BorderSizePixel = 0,
		ZIndex = 5,
		Interactable = false,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, props.Radius) }),
			create("UIGradient")({
				Rotation = 20,
				Transparency = band,
				Offset = function()
					local at = (props.Phase() + lead) % 1
					return Vector2.new(-1 + 2 * math.clamp(at / sweep, 0, 1), 0)
				end,
			}),
		},
	})
end

return Shine
