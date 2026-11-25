--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Progress = require(ReplicatedStorage.Config.Progress)
local Cue = require(script.Parent.Parent.Cue)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Button = require(script.Parent.Button)
local Label = require(script.Parent.Label)
local Row = require(script.Parent.Row)
local Slider = require(script.Parent.Slider)

local create = Vide.create

export type Props = {
	Setting: string,
	Text: string,
	Saved: () -> any,
	Name: string?,
	Icon: string?,
	LayoutOrder: number?,
	Choices: { string }?,
	Swatches: { Color3 }?,
	Format: ((value: number) -> string)?,
	Locked: (() -> boolean)?,
	Applied: ((value: number | boolean) -> ())?,
}

local function pack(color: Color3): number
	return math.round(color.R * 255) * 65536 + math.round(color.G * 255) * 256 + math.round(color.B * 255)
end

local function Setting(props: Props): GuiObject
	local definition = Progress.SettingByName[props.Setting]
	local function value(): number | boolean
		return Requests.SettingValue(props.Saved(), props.Setting)
	end
	local function locked(): boolean
		return props.Locked ~= nil and props.Locked()
	end
	local control: any
	local width = 132
	if definition.Kind == "Bool" then
		control = Button({
			Name = "Toggle",
			Size = UDim2.fromScale(1, 1),
			Text = function()
				return if locked() then "Locked" elseif value() == true then "On" else "Off"
			end,
			Style = function()
				return if locked() then "Locked" elseif value() == true then "Primary" else "Stop"
			end,
			Sound = "Toggle",
			TextSize = Theme.TextSize.Caption,
			Activated = function()
				if Vide.untrack(locked) then
					Cue.Play("Error")
					return
				end
				Requests.Setting(props.Setting, Vide.untrack(value) ~= true)
			end,
		})
	elseif definition.Kind == "Number" then
		width = 300
		control = {
			Slider({
				Name = "Slider",
				Size = UDim2.new(1, -70, 1, 0),
				Value = function()
					return value() :: number
				end,
				Min = definition.Min,
				Max = definition.Max,
				Step = definition.Step,
				Disabled = locked,
				Changed = function(next: number)
					Requests.Setting(props.Setting, next)
					if props.Applied then
						props.Applied(next)
					end
				end,
			}),
			Label({
				Name = "Value",
				Text = function()
					local current = value() :: number
					return if props.Format then props.Format(current) else tostring(current)
				end,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.fromOffset(62, 24),
				AutomaticSize = Enum.AutomaticSize.None,
				Font = Theme.Fonts.Heavy,
				XAlignment = Enum.TextXAlignment.Right,
				Wrapped = false,
			}),
		}
	elseif definition.Kind == "Color" and props.Swatches then
		width = 300
		local swatches: { any } = {
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 4),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		}
		for index, color in props.Swatches do
			local packed = pack(color)
			table.insert(
				swatches,
				create("TextButton")({
					Name = `Swatch{index}`,
					Size = UDim2.fromOffset(32, 32),
					LayoutOrder = index,
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Text = "",
					Activated = function()
						Cue.Play("Click")
						Requests.Setting(props.Setting, packed)
					end,
					[1] = {
						create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
						create("UIStroke")({
							ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
							Color = Theme.Colors.Text,
							Thickness = 3,
							Enabled = function()
								return value() == packed
							end,
						}),
					},
				})
			)
		end
		control = swatches
	else
		local choices = props.Choices or {}
		control = Button({
			Name = "Cycle",
			Size = UDim2.fromScale(1, 1),
			Style = "Secondary",
			TextSize = Theme.TextSize.Caption,
			Text = function()
				local current = value() :: number
				return choices[current - definition.Min + 1] or tostring(current)
			end,
			Activated = function()
				local current = Vide.untrack(value) :: number
				local next = if current >= definition.Max then definition.Min else current + 1
				Requests.Setting(props.Setting, next)
			end,
		})
		width = 170
	end
	return Row({
		Name = props.Name or props.Setting,
		Text = props.Text,
		Icon = props.Icon,
		LayoutOrder = props.LayoutOrder,
		ControlWidth = width,
		Children = if type(control) == "table" then control else { control },
	})
end

return Setting
