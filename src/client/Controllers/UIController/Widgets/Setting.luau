--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Progress = require(ReplicatedStorage.Config.Progress)
local Store = require(ReplicatedStorage.Config.Store)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Cue = require(script.Parent.Parent.Cue)
local Icons = require(script.Parent.Parent.Icons)
local Prices = require(script.Parent.Parent.Prices)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local UsePasses = require(script.Parent.Parent.UsePasses)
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
	ChoiceIcons: { string }?,
	Swatches: { Color3 }?,
	Format: ((value: number) -> string)?,
	Locked: (() -> boolean)?,
	Allowed: ((value: number) -> boolean)?,
	Applied: ((value: number | boolean) -> ())?,
}

local function pack(color: Color3): number
	return math.round(color.R * 255) * 65536 + math.round(color.G * 255) * 256 + math.round(color.B * 255)
end

local function passFor(perk: string): Store.Pass?
	for _, pass in Store.Passes do
		if table.find(pass.Perks, perk) then
			return pass
		end
	end
	return nil
end

local function Setting(props: Props): GuiObject
	local definition = Progress.SettingByName[props.Setting]
	local perk = definition.Perk
	local passes = if perk then UsePasses() else nil
	local needs = if perk then passFor(perk) else nil
	local function value(): number | boolean
		return Requests.SettingValue(props.Saved(), props.Setting)
	end
	local function paywalled(): boolean
		return passes ~= nil and perk ~= nil and Ladder.Perks(passes())[perk] ~= true
	end
	local function locked(): boolean
		return (props.Locked ~= nil and props.Locked()) or paywalled()
	end
	local function lockText(): string
		return if needs and paywalled() then Prices.Text("Pass", needs.Key) else "Locked"
	end
	local function lockStyle(): Theme.Kind
		return if needs and paywalled() then "Robux" else "Locked"
	end
	local function refuse()
		local offered = Vide.untrack(function(): boolean
			return needs ~= nil and paywalled() and Requests.Buy("Pass", needs.Key)
		end)
		if not offered then
			Cue.Play("Toast")
		end
	end
	local control: any
	local width = 132
	if definition.Kind == "Bool" then
		control = Button({
			Name = "Toggle",
			Size = UDim2.fromScale(1, 1),
			Text = function()
				return if locked() then lockText() elseif value() == true then "On" else "Off"
			end,
			Style = function()
				return if locked() then lockStyle() elseif value() == true then "Primary" else "Stop"
			end,
			Sound = "Toggle",
			TextSize = Theme.TextSize.Caption,
			Activated = function()
				if Vide.untrack(locked) then
					refuse()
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
		local choiceIcons = props.ChoiceIcons
		control = Button({
			Name = "Cycle",
			Size = UDim2.fromScale(1, 1),
			Icon = if choiceIcons
				then function()
					return if locked()
						then "Lock"
						else choiceIcons[(value() :: number) - definition.Min + 1] or "Lock"
				end
				else nil,
			Style = function()
				return if locked() then lockStyle() else "Secondary"
			end,
			TextSize = Theme.TextSize.Caption,
			Text = function()
				local current = value() :: number
				return if locked()
					then lockText()
					else choices[current - definition.Min + 1] or tostring(current)
			end,
			Activated = function()
				if Vide.untrack(locked) then
					refuse()
					return
				end
				local allowed = props.Allowed
				local next = Vide.untrack(value) :: number
				for _ = definition.Min, definition.Max do
					next = if next >= definition.Max then definition.Min else next + 1
					if not allowed or Vide.untrack(function()
						return allowed(next)
					end) then
						break
					end
				end
				Requests.Setting(props.Setting, next)
			end,
		})
		width = 170
	end
	return Row({
		Name = props.Name or props.Setting,
		Text = props.Text,
		Icon = props.Icon or (if Icons.Has(props.Setting) then props.Setting else nil),
		Detail = if needs
			then function()
				return if locked() then `Needs the {needs.Name} pass` else ""
			end
			else nil,
		LayoutOrder = props.LayoutOrder,
		ControlWidth = width,
		Children = if type(control) == "table" then control else { control },
	})
end

return Setting
