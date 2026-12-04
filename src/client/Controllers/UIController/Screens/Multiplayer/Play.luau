--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Code = require(ReplicatedStorage.Multiplayer.Code)
local Requests = require(script.Parent.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Button = require(script.Parent.Parent.Parent.Widgets.Button)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)
local Entry = require(script.Parent.Entry)
local State = require(script.Parent.State)

local create = Vide.create

local Play = {}

local cardHeight = 64
local controlHeight = 46

local function actions(state: State.State): GuiObject
	local ui = state.Context.Controllers.UIController
	return create("Frame")({
		Name = "Actions",
		Size = UDim2.new(1, 0, 0, Theme.ButtonSize.Y),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		[1] = {
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Button({
				Name = "Quick",
				Text = "Quick join",
				Icon = "Forward",
				Size = UDim2.new(0.5, -Theme.Spacing.Small / 2, 1, 0),
				LayoutOrder = 1,
				Disabled = state.Busy,
				Activated = function()
					state.Run("Quick")
				end,
			}),
			Button({
				Name = "Invite",
				Text = "Play with friends",
				Icon = "Invite",
				Style = "Secondary",
				Size = UDim2.new(0.5, -Theme.Spacing.Small / 2, 1, 0),
				LayoutOrder = 2,
				Activated = function()
					task.spawn(function()
						if not Requests.Invite() then
							ui:Toast("Invites aren't available right now.", "Bad")
						end
					end)
				end,
			}),
		},
	})
end

local function here(state: State.State): GuiObject
	local ui = state.Context.Controllers.UIController
	local pvp = State.Attribute(Players.LocalPlayer, "Pvp")
	local function forced(): boolean
		return state.Has("FriendlyFire")
	end
	local function fighting(): boolean
		return forced() or pvp() == true
	end
	local meta: { any } = {
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, Theme.Spacing.Small),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Label({
			Name = "Seats",
			Text = function()
				local text = `{State.Seats(state.Count())} here`
				return if state.Has("Room") then `{text} · Room` else text
			end,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			TextSize = Theme.TextSize.Caption,
			Color = Theme.Colors.TextMuted,
			Wrapped = false,
		}),
	}
	for _, option in Multiplayer.Options do
		if option.Name ~= "FriendsOnly" then
			table.insert(
				meta,
				Icon({
					Name = option.Name,
					Icon = option.Icon,
					Size = UDim2.fromOffset(18, 18),
					Color = Theme.Colors.TextSoft,
					LayoutOrder = option.Bit,
					Visible = function()
						return state.Has(option.Name)
					end,
				})
			)
		end
	end
	return create("Frame")({
		Name = "Here",
		Size = UDim2.new(1, 0, 0, cardHeight),
		LayoutOrder = 2,
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Card,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			Label({
				Name = "Code",
				Text = function()
					local code = state.Code()
					return if code then Code.Spaced(code) else "No code"
				end,
				Position = UDim2.fromOffset(Theme.Spacing.Medium, 6),
				Size = UDim2.new(0.5, 0, 0, 30),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Heading,
				Font = Theme.Fonts.Heavy,
				Wrapped = false,
			}),
			create("Frame")({
				Name = "Meta",
				Position = UDim2.fromOffset(Theme.Spacing.Medium, 36),
				Size = UDim2.new(0.5, 0, 0, 20),
				BackgroundTransparency = 1,
				[1] = meta,
			}),
			create("Frame")({
				Name = "Controls",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -Theme.Spacing.Small * 1.5, 0.5, 0),
				Size = UDim2.new(0.5, 0, 0, controlHeight),
				BackgroundTransparency = 1,
				[1] = {
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						Padding = UDim.new(0, Theme.Spacing.Small),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Button({
						Name = "Pvp",
						Icon = "Pvp",
						Text = function()
							return if fighting() then "PvP on" else "PvP off"
						end,
						Style = function()
							return if forced() then "Locked" elseif fighting() then "Primary" else "Stop"
						end,
						Sound = "Toggle",
						Size = UDim2.new(0, 132, 1, 0),
						TextSize = Theme.TextSize.Caption,
						LayoutOrder = 1,
						Activated = function()
							if Vide.untrack(forced) then
								ui:Toast("Friendly fire is a rule in this room.", "Info")
							else
								Requests.Pvp(not Vide.untrack(fighting))
							end
						end,
					}),
					Button({
						Name = "Leave",
						Text = "Leave",
						Style = "Secondary",
						Size = UDim2.new(0, 100, 1, 0),
						TextSize = Theme.TextSize.Caption,
						LayoutOrder = 2,
						Visible = function()
							return state.Count() > 1 or state.Has("Room")
						end,
						Disabled = state.Busy,
						Activated = function()
							state.Run("Leave")
						end,
					}),
				},
			}),
		},
	})
end

function Play.Render(state: State.State, visible: () -> boolean): GuiObject
	local friends = Vide.source({} :: { Requests.Friend })
	local note = Vide.source("Looking for friends...")
	local loading = false
	local fetchedAt = -math.huge

	local function refresh()
		if loading or os.clock() - fetchedAt < Multiplayer.FriendSeconds then
			return
		end
		loading = true
		task.spawn(function()
			local result, list = Requests.Friends()
			loading = false
			fetchedAt = os.clock()
			friends(list)
			note(
				if result ~= Multiplayer.Results.Ok
					then Multiplayer.ResultText[result] or ""
					else "No friends playing right now."
			)
		end)
	end
	Vide.effect(function()
		if visible() then
			task.defer(refresh)
		end
	end)

	return create("Frame")({
		Name = "Play",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[1] = {
			create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Medium),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			actions(state),
			here(state),
			Label({
				Name = "Heading",
				Text = "FRIENDS PLAYING",
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Heavy,
				Color = Theme.Colors.TextMuted,
				LayoutOrder = 3,
			}),
			create("ScrollingFrame")({
				Name = "Friends",
				Size = UDim2.fromScale(1, 0),
				LayoutOrder = 4,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 6,
				ScrollBarImageTransparency = 0.45,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				[1] = {
					create("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }),
					create("UIPadding")({ PaddingRight = UDim.new(0, 10) }),
					create("UIListLayout")({
						Padding = UDim.new(0, Theme.Spacing.Small),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Label({
						Name = "Empty",
						Text = function()
							return note()
						end,
						TextSize = Theme.TextSize.Caption,
						Color = Theme.Colors.TextMuted,
						LayoutOrder = 0,
						Visible = function()
							return #friends() == 0
						end,
					}),
					Vide.indexes(function()
						return friends()
					end, function(friend: () -> Requests.Friend, index: number)
						return Entry({
							Name = "Friend",
							Row = function()
								return friend().Row
							end,
							Title = function()
								return friend().Name
							end,
							Here = function()
								return friend().Row.Code == state.Code()
							end,
							Busy = state.Busy,
							Join = function()
								state.Run("Join", 0, Vide.untrack(friend).Row.Code)
							end,
							LayoutOrder = index,
						})
					end),
				},
			}),
		},
	})
end

return Play
