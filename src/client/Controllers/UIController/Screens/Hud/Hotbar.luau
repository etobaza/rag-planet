--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Cue = require(script.Parent.Parent.Parent.Cue)
local Icons = require(script.Parent.Parent.Parent.Icons)
local Input = require(script.Parent.Parent.Parent.Input)
local Requests = require(script.Parent.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)
local KeyPill = require(script.Parent.Parent.Parent.Widgets.KeyPill)
local State = require(script.Parent.State)

local create = Vide.create

local slotSize = 60
local gap = 6
local edge = 4
local headroom = 10
local scrollBar = 6

local Hotbar = {}

local function iconFor(slot: number, id: number): string
	if slot == 1 then
		return "Grab"
	end
	local tool = Tools.Get(id)
	return if tool and Icons.Has(tool.Key) then tool.Key else "Tools"
end

local function slotView(state: State.State, id: () -> number, slot: number): GuiObject
	local context = state.Context
	local fresh = context.Data({ "Tools", "Fresh" })
	local trials = context.Data({ "Tools", "Trials" })
	local press = Vide.source(Enum.GuiState.Idle)
	local scale, spring = VideRipple.useSpring(1, {
		frequency = Theme.Motion.PressFrequency,
		dampingRatio = Theme.Motion.PressDamping,
	})
	local function selected(): boolean
		return state.Slot() == slot
	end
	Vide.effect(function()
		spring:setGoal(if press() == Enum.GuiState.Press then 0.9 elseif selected() then 1.06 else 1)
	end)
	local function key(): string?
		local tool = Tools.Get(id())
		return tool and tool.Key
	end
	local function flagged(map: any): boolean
		local name = key()
		return name ~= nil
			and type(map) == "table"
			and map[name] ~= nil
			and map[name] ~= false
			and map[name] ~= 0
	end
	return create("TextButton")({
		Name = `Slot{slot}`,
		Size = UDim2.fromOffset(slotSize, slotSize),
		LayoutOrder = slot,
		BackgroundTransparency = 1,
		Text = "",
		Visible = function()
			return slot == 1 or id() ~= 0
		end,
		Activated = function()
			Cue.Play("Equip")
			state.Sandbox:Select(slot)
		end,
		[1] = {
			Vide.changed("GuiState", press),
			create("Frame")({
				Name = "Body",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				BorderSizePixel = 0,
				BackgroundColor3 = function()
					return if selected() then Theme.Colors.Text else Theme.Colors.Background
				end,
				BackgroundTransparency = function()
					return if selected() then Theme.Transparency.Selection else Theme.Transparency.Tile
				end,
				[1] = {
					create("UIScale")({ Scale = scale }),
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					create("UIStroke")({
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Thickness = 2,
						Color = function()
							return if selected() then Theme.Colors.Text else Theme.Colors.Positive
						end,
						Enabled = function()
							return selected() or flagged(fresh())
						end,
					}),
					Icon({
						Icon = function()
							return iconFor(slot, id())
						end,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.52),
						Size = UDim2.fromScale(0.68, 0.68),
					}),
					create("TextLabel")({
						Name = "Number",
						Position = UDim2.fromOffset(4, 1),
						Size = UDim2.fromOffset(14, 16),
						BackgroundTransparency = 1,
						Visible = function()
							return state.Device() == "Keyboard" and slot <= 10
						end,
						Text = tostring(slot % 10),
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = Theme.Colors.TextSoft,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextStrokeTransparency = 0.5,
					}),
					create("TextLabel")({
						Name = "New",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, 3, 0, -6),
						Size = UDim2.fromOffset(32, 16),
						BackgroundColor3 = Theme.Colors.New,
						BorderSizePixel = 0,
						ZIndex = 4,
						Visible = function()
							return flagged(fresh())
						end,
						Text = "NEW",
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = Theme.Colors.Text,
						[1] = { create("UICorner")({ CornerRadius = UDim.new(0, 4) }) },
					}),
					create("TextLabel")({
						Name = "Trial",
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.new(0.5, 0, 1, 4),
						Size = UDim2.fromOffset(42, 16),
						BackgroundColor3 = Theme.Colors.KeyPill,
						BorderSizePixel = 0,
						ZIndex = 4,
						Visible = function()
							return flagged(trials())
						end,
						Text = "TRIAL",
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = Theme.Colors.Gold,
						[1] = { create("UICorner")({ CornerRadius = UDim.new(0, 4) }) },
					}),
				},
			}),
		},
	})
end

function Hotbar.Render(state: State.State): GuiObject
	local context = state.Context
	local fresh = context.Data({ "Tools", "Fresh" })
	local seen: { [string]: boolean } = {}
	Vide.effect(function()
		local tool = state.Tool()
		local map = fresh()
		if tool and type(map) == "table" and map[tool.Key] and not seen[tool.Key] then
			seen[tool.Key] = true
			task.spawn(Requests.Progress, "Seen", tool.Id)
		end
	end)
	local function filled(): number
		local total = 0
		for slot, id in state.Loadout() do
			if slot == 1 or id ~= 0 then
				total += 1
			end
		end
		return math.max(total, 1)
	end
	local function room(): number
		local reserve = if state.Device() == "Touch" then 470 else 420
		return math.max(slotSize * 4, context.Size().X / context.Scale() - reserve)
	end
	local function overflowing(): boolean
		return filled() * (slotSize + gap) - gap + edge * 2 > room()
	end
	local function width(): number
		return math.min(filled() * (slotSize + gap) - gap + edge * 2, room())
	end
	local function height(): number
		return slotSize + headroom + edge + (if overflowing() then scrollBar else 0)
	end
	local function bumper(action: string, order: number): GuiObject
		return KeyPill({
			Name = action,
			Glyph = function()
				return Input.ActionGlyph(action, state.Device())
			end,
			Visible = function()
				return state.Device() == "Gamepad"
			end,
			Height = 34,
			LayoutOrder = order,
		})
	end
	return create("Frame")({
		Name = "Hotbar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Theme.Spacing.Medium),
		Size = function()
			return UDim2.fromOffset(0, height())
		end,
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Visible = state.Walking,
		[1] = {
			create("UIScale")({ Scale = context.Scale }),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, gap),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			bumper("Previous", 1),
			create("ScrollingFrame")({
				Name = "Slots",
				Size = function()
					return UDim2.fromOffset(width(), height())
				end,
				LayoutOrder = 2,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollingDirection = Enum.ScrollingDirection.X,
				AutomaticCanvasSize = Enum.AutomaticSize.X,
				CanvasSize = UDim2.new(),
				ScrollBarThickness = function()
					return if overflowing() then scrollBar else 0
				end,
				ScrollBarImageTransparency = 0.45,
				ElasticBehavior = Enum.ElasticBehavior.Never,
				[1] = {
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Top,
						Padding = UDim.new(0, gap),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					create("UIPadding")({
						PaddingTop = UDim.new(0, headroom),
						PaddingLeft = UDim.new(0, edge),
						PaddingRight = UDim.new(0, edge),
					}),
					Vide.indexes(state.Loadout, function(id: () -> number, slot: number)
						return slotView(state, id, slot)
					end),
				},
			}),
			bumper("Next", 3),
		},
	})
end

return Hotbar
