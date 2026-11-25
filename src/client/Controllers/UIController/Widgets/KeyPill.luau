--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Input = require(script.Parent.Parent.Input)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Glyph: () -> Input.Glyph?,
	Name: string?,
	Height: number?,
	LayoutOrder: number?,
	Visible: (boolean | () -> boolean)?,
}

local function KeyPill(props: Props): GuiObject
	local height = props.Height or 26
	local function text(): string?
		local glyph = props.Glyph()
		return glyph and glyph.Text
	end
	local function image(): string?
		local glyph = props.Glyph()
		return glyph and glyph.Image
	end
	return create("Frame")({
		Name = props.Name or "Key",
		Size = UDim2.fromOffset(height, height),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = props.LayoutOrder,
		Visible = function()
			local visible = props.Visible
			local shown = if type(visible) == "function"
				then visible()
				elseif visible == nil then true
				else visible
			return shown and props.Glyph() ~= nil
		end,
		BackgroundColor3 = Theme.Colors.KeyPill,
		BackgroundTransparency = function()
			return if image() then 1 else 0
		end,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Small) }),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 6),
			}),
			create("TextLabel")({
				Name = "Text",
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Visible = function()
					return text() ~= nil
				end,
				Text = function()
					return text() or ""
				end,
				TextSize = Theme.TextSize.Caption,
				FontFace = Theme.Fonts.Heavy,
				TextColor3 = Theme.Colors.Text,
			}),
			create("ImageLabel")({
				Name = "Glyph",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(height, height),
				BackgroundTransparency = 1,
				Visible = function()
					return image() ~= nil
				end,
				Image = function()
					return image() or ""
				end,
			}),
		},
	})
end

return KeyPill
