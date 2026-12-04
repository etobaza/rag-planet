--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Code = require(ReplicatedStorage.Multiplayer.Code)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Button = require(script.Parent.Parent.Parent.Widgets.Button)
local State = require(script.Parent.State)

local create = Vide.create

local JoinCode = {}

local width = 340
local typedLength = 9

function JoinCode.Render(state: State.State): GuiObject
	local draft = Vide.source("")
	local function code(): string?
		return Code.Normalize(draft())
	end
	local function join()
		local typed = Vide.untrack(code)
		if typed then
			state.Run("Join", 0, typed)
		end
	end
	return create("Frame")({
		Name = "JoinCode",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[1] = {
			create("UIListLayout")({
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Theme.Spacing.Medium),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("TextBox")({
				Name = "Entry",
				Size = UDim2.fromOffset(width, 76),
				BackgroundColor3 = Theme.Colors.Background,
				BackgroundTransparency = Theme.Transparency.Card,
				BorderSizePixel = 0,
				ClearTextOnFocus = false,
				PlaceholderText = "ABC DEF",
				PlaceholderColor3 = Theme.Colors.TextMuted,
				Text = draft,
				TextSize = Theme.TextSize.Display,
				FontFace = Theme.Fonts.Heavy,
				TextColor3 = Theme.Colors.Text,
				LayoutOrder = 1,
				FocusLost = function(enter: boolean)
					if enter then
						join()
					end
				end,
				[1] = {
					Vide.changed("Text", function(text: string)
						draft(string.upper(string.sub(text, 1, typedLength)))
					end),
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
				},
			}),
			Button({
				Name = "Join",
				Text = "Join",
				Size = UDim2.fromOffset(width, Theme.ButtonSize.Y),
				LayoutOrder = 2,
				Disabled = function()
					return code() == nil or state.Busy()
				end,
				Activated = join,
			}),
		},
	})
end

return JoinCode
