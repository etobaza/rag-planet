--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Progress = require(ReplicatedStorage.Config.Progress)
local Store = require(ReplicatedStorage.Config.Store)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Icons = require(script.Parent.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Bar = require(script.Parent.Parent.Parent.Widgets.Bar)
local Button = require(script.Parent.Parent.Parent.Widgets.Button)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)
local Preview = require(script.Parent.Preview)

local create = Vide.create

export type Actions = {
	Kos: () -> number,
	Owned: (key: string) -> boolean,
	Slot: (key: string) -> number?,
	Equip: (tool: Tools.Tool) -> (),
	Unequip: (tool: Tools.Tool) -> (),
	Move: (tool: Tools.Tool, step: number) -> (),
	Buy: (tool: Tools.Tool) -> (),
	Active: () -> boolean,
	Gamepad: () -> boolean,
	Visible: (frame: GuiObject) -> () -> boolean,
	Appear: () -> number,
}

local edges: { [string]: Color3 } = {
	Guns = Color3.fromRGB(62, 95, 128),
	Melee = Color3.fromRGB(122, 82, 54),
	Throw = Color3.fromRGB(91, 107, 52),
	Power = Color3.fromRGB(92, 66, 144),
	Medic = Color3.fromRGB(46, 110, 102),
	Paid = Color3.fromRGB(106, 63, 214),
}

local kindNames: { [number]: string } = {}
for _, name in { "Blunt", "Sharp", "Bullet", "Blast", "Fire", "Cold", "Shock", "Poison" } do
	local value = (Body :: any)[name]
	if type(value) == "number" then
		kindNames[value] = name
	end
end
local robux = utf8.char(0xE002)

local Card = {}

function Card.Tab(tool: Tools.Tool): string
	if Progress.RobuxOnly[tool.Key] ~= nil then
		return "Paid"
	end
	return Store.Families[tool.Family] or "Power"
end

local function hint(tool: Tools.Tool): string
	local kind = kindNames[tool.Kind]
	if tool.Family == "Medic" then
		return "Treats dummies"
	elseif tool.Damage <= 0 and tool.Impulse <= 0 then
		return "Gadget"
	end
	return `{if tool.Auto then "Auto" else "Single"} · {kind or tool.Family}`
end

local function stats(tool: Tools.Tool): { number }
	return {
		math.clamp(math.max(tool.Damage / 120, tool.Impulse / 15000), 0.05, 1),
		math.clamp((1 / math.max(tool.Cooldown, 0.04)) / 12, 0.05, 1),
		math.clamp(math.log(math.max(tool.Range, 2)) / math.log(1200), 0.05, 1),
	}
end

local function statRow(name: string, value: number, order: number): GuiObject
	return create("Frame")({
		Name = name,
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		[1] = {
			create("TextLabel")({
				Name = "Name",
				Size = UDim2.new(0, 52, 1, 0),
				BackgroundTransparency = 1,
				Text = string.upper(name),
				TextSize = Theme.TextSize.Caption,
				FontFace = Theme.Fonts.Heavy,
				TextColor3 = Theme.Colors.TextMuted,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			Bar({
				Name = "Meter",
				Value = function()
					return value
				end,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 54, 0.5, 0),
				Size = UDim2.new(1, -54, 0, 6),
			}),
		},
	})
end

function Card.Render(tool: Tools.Tool, actions: Actions, order: number): GuiObject
	local hovered = Vide.source(false)
	local state = Vide.source(Enum.GuiState.Idle)
	Vide.effect(function()
		hovered(state() == Enum.GuiState.Hover)
	end)
	local unlock = Progress.Unlocks[tool.Key]
	local tab = Card.Tab(tool)
	local values = stats(tool)
	local slide, slideTween = VideRipple.useTween(1, { duration = 0.2, easing = "quintOut" })
	Vide.effect(function()
		local at = actions.Appear()
		slideTween:setPosition(0)
		task.delay(order * Theme.Motion.CardStagger, function()
			if actions.Appear() == at then
				slideTween:setGoal(1)
			end
		end)
	end)

	local function owned(): boolean
		return actions.Owned(tool.Key)
	end
	local function equipped(): boolean
		return actions.Slot(tool.Key) ~= nil
	end

	local root: GuiObject
	local visible: () -> boolean = function()
		return false
	end

	root = create("TextButton")({
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Card,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ClipsDescendants = true,
		[1] = {
			Vide.changed("GuiState", state),
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			create("Frame")({
				Name = "Edge",
				Size = UDim2.new(1, 0, 0, 4),
				BackgroundColor3 = edges[tab],
				BorderSizePixel = 0,
			}),
			create("Frame")({
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				Position = function()
					return UDim2.fromOffset(0, (1 - slide()) * 10)
				end,
				BackgroundTransparency = 1,
				[1] = {
					create("UIPadding")({
						PaddingTop = UDim.new(0, 8),
						PaddingLeft = UDim.new(0, 8),
						PaddingRight = UDim.new(0, 8),
						PaddingBottom = UDim.new(0, 8),
					}),
					create("UIListLayout")({
						Padding = UDim.new(0, 4),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Label({
						Name = "Title",
						Text = string.upper(tool.Name),
						Size = UDim2.new(1, 0, 0, 20),
						AutomaticSize = Enum.AutomaticSize.None,
						TextSize = Theme.TextSize.Caption,
						Font = Theme.Fonts.Heavy,
						Color = function()
							return if owned() then Theme.Colors.Text else Theme.Colors.TextMuted
						end,
						Wrapped = false,
						LayoutOrder = 1,
					}),
					create("Frame")({
						Name = "Model",
						Size = UDim2.new(1, 0, 0, 62),
						BackgroundTransparency = 1,
						LayoutOrder = 2,
						[1] = {
							Preview({
								Key = tool.Key,
								Fallback = if Icons.Has(tool.Key) then tool.Key else "Tools",
								Shown = function()
									return visible()
								end,
								Active = actions.Active,
								Locked = function()
									return not owned()
								end,
								Hovered = function()
									return hovered()
								end,
							}),
						},
					}),
					Label({
						Name = "Hint",
						Text = hint(tool),
						Size = UDim2.new(1, 0, 0, 16),
						AutomaticSize = Enum.AutomaticSize.None,
						TextSize = Theme.TextSize.Caption,
						Color = Theme.Colors.TextSoft,
						Wrapped = false,
						LayoutOrder = 3,
					}),
					statRow("Power", values[1], 4),
					statRow("Rate", values[2], 5),
					statRow("Reach", values[3], 6),
					create("Frame")({
						Name = "Progress",
						Size = UDim2.new(1, 0, 0, 16),
						BackgroundTransparency = 1,
						LayoutOrder = 7,
						Visible = function()
							return not owned() and unlock ~= nil
						end,
						[1] = {
							create("TextLabel")({
								Name = "Count",
								Size = UDim2.new(0, 78, 1, 0),
								BackgroundTransparency = 1,
								Text = function()
									return `{math.min(actions.Kos(), unlock or 0)}/{unlock or 0} KO`
								end,
								TextSize = Theme.TextSize.Caption,
								FontFace = Theme.Fonts.Heavy,
								TextColor3 = Theme.Colors.LockedText,
								TextXAlignment = Enum.TextXAlignment.Left,
							}),
							Bar({
								Name = "KoBar",
								Value = function()
									return if unlock and unlock > 0 then actions.Kos() / unlock else 0
								end,
								AnchorPoint = Vector2.new(0, 0.5),
								Position = UDim2.new(0, 80, 0.5, 0),
								Size = UDim2.new(1, -80, 0, 6),
							}),
						},
					}),
					create("Frame")({
						Name = "Actions",
						Size = UDim2.new(1, 0, 0, 40),
						BackgroundTransparency = 1,
						LayoutOrder = 8,
						[1] = {
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								Padding = UDim.new(0, 4),
								SortOrder = Enum.SortOrder.LayoutOrder,
							}),
							Button({
								Name = "Left",
								Icon = "Back",
								Style = "Secondary",
								Size = UDim2.fromOffset(32, 40),
								LayoutOrder = 1,
								Visible = function()
									return actions.Gamepad() and equipped()
								end,
								Activated = function()
									actions.Move(tool, -1)
								end,
							}),
							Button({
								Name = "Main",
								Text = function()
									if owned() then
										return if equipped() then "Unequip" else "Equip"
									end
									local skip = if unlock then Store.SkipPrice(unlock) else nil
									return if skip then `{robux} {skip}` else "Buy"
								end,
								Style = function()
									if owned() then
										return if equipped() then "Secondary" else "Primary"
									end
									return "Robux"
								end,
								Size = function()
									return if actions.Gamepad() and equipped()
										then UDim2.new(1, -72, 1, 0)
										else UDim2.fromScale(1, 1)
								end,
								TextSize = Theme.TextSize.Caption,
								LayoutOrder = 2,
								Sound = "Equip",
								Activated = function()
									if not owned() then
										actions.Buy(tool)
									elseif equipped() then
										actions.Unequip(tool)
									else
										actions.Equip(tool)
									end
								end,
							}),
							Button({
								Name = "Right",
								Icon = "Forward",
								Style = "Secondary",
								Size = UDim2.fromOffset(32, 40),
								LayoutOrder = 3,
								Visible = function()
									return actions.Gamepad() and equipped()
								end,
								Activated = function()
									actions.Move(tool, 1)
								end,
							}),
						},
					}),
				},
			}),
		},
	}) :: GuiObject
	visible = actions.Visible(root)
	return root
end

return Card
