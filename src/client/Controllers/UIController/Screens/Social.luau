--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Button = require(script.Parent.Parent.Widgets.Button)
local Label = require(script.Parent.Parent.Widgets.Label)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Row = require(script.Parent.Parent.Widgets.Row)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(31, 111, 139), Color3.fromRGB(23, 86, 108))

type Entry = { Player: Player, Pvp: boolean }

local function useRoster(): () -> { Entry }
	local roster = Vide.source({} :: { Entry })
	local watched: { [Player]: RBXScriptConnection } = {}
	local function rebuild()
		local list: { Entry } = {}
		for _, player in Players:GetPlayers() do
			table.insert(list, { Player = player, Pvp = player:GetAttribute("Pvp") == true })
		end
		table.sort(list, function(a, b)
			return a.Player.DisplayName < b.Player.DisplayName
		end)
		roster(list)
	end
	local function watch(player: Player)
		watched[player] = player:GetAttributeChangedSignal("Pvp"):Connect(rebuild)
		rebuild()
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Vide.cleanup(Players.PlayerAdded:Connect(watch))
	Vide.cleanup(Players.PlayerRemoving:Connect(function(player: Player)
		local connection = watched[player]
		if connection then
			connection:Disconnect()
			watched[player] = nil
		end
		task.defer(rebuild)
	end))
	Vide.cleanup(function()
		for _, connection in watched do
			connection:Disconnect()
		end
	end)
	return function()
		return roster()
	end
end

local Social: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local ui = context.Controllers.UIController
		local roster = useRoster()
		local localPlayer = Players.LocalPlayer
		local function mine(): boolean
			for _, entry in roster() do
				if entry.Player == localPlayer then
					return entry.Pvp
				end
			end
			return false
		end
		return Modal({
			Context = context,
			Title = "Multiplayer",
			Icon = "Social",
			Tint = tint,
			Size = Vector2.new(640, 400),
			Stat = function()
				return `{#roster()} in server`
			end,
			Children = {
				create("UIListLayout")({
					Padding = UDim.new(0, Theme.Spacing.Small),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Row({
					Name = "Pvp",
					Text = "Player fights",
					Icon = "Pvp",
					Detail = "Only players who both opt in can hurt each other",
					LayoutOrder = 1,
					Children = {
						Button({
							Name = "Toggle",
							Size = UDim2.fromScale(1, 1),
							TextSize = Theme.TextSize.Caption,
							Sound = "Toggle",
							Text = function()
								return if mine() then "On" else "Off"
							end,
							Style = function()
								return if mine() then "Primary" else "Stop"
							end,
							Activated = function()
								Requests.Pvp(not Vide.untrack(mine))
							end,
						}),
					},
				}),
				Row({
					Name = "Invite",
					Text = "Play with friends",
					Icon = "Social",
					LayoutOrder = 2,
					Children = {
						Button({
							Name = "InviteButton",
							Text = "Invite",
							Size = UDim2.fromScale(1, 1),
							TextSize = Theme.TextSize.Caption,
							Activated = function()
								local ok = pcall(function()
									SocialService:PromptGameInvite(localPlayer)
								end)
								if not ok then
									ui:Toast("Invites aren't available right now.", "Bad")
								end
							end,
						}),
					},
				}),
				Label({
					Name = "Heading",
					Text = "IN THIS SERVER",
					TextSize = Theme.TextSize.Caption,
					Font = Theme.Fonts.Heavy,
					Color = Theme.Colors.TextMuted,
					LayoutOrder = 3,
				}),
				create("ScrollingFrame")({
					Name = "Players",
					Size = UDim2.new(1, 0, 1, -190),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageTransparency = 0.45,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					LayoutOrder = 4,
					[1] = {
						create("UIGridLayout")({
							CellSize = UDim2.new(0.5, -6, 0, 44),
							CellPadding = UDim2.fromOffset(6, 6),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						Vide.indexes(roster, function(entry: () -> Entry, index: number)
							return create("Frame")({
								Name = "Player",
								LayoutOrder = index,
								BackgroundColor3 = function()
									return if entry().Player == localPlayer
										then Color3.fromRGB(42, 44, 49)
										else Theme.Colors.Background
								end,
								BackgroundTransparency = Theme.Transparency.Card,
								BorderSizePixel = 0,
								[1] = {
									create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
									Label({
										Name = "Name",
										Text = function()
											return entry().Player.DisplayName
										end,
										Position = UDim2.fromOffset(12, 0),
										Size = UDim2.new(1, -70, 1, 0),
										AutomaticSize = Enum.AutomaticSize.None,
										Font = Theme.Fonts.Heavy,
										Wrapped = false,
									}),
									Label({
										Name = "PvpTag",
										Text = "PVP",
										AnchorPoint = Vector2.new(1, 0.5),
										Position = UDim2.new(1, -10, 0.5, 0),
										Size = UDim2.fromOffset(48, 24),
										AutomaticSize = Enum.AutomaticSize.None,
										TextSize = Theme.TextSize.Caption,
										Font = Theme.Fonts.Heavy,
										Color = Theme.Colors.Negative,
										XAlignment = Enum.TextXAlignment.Right,
										Visible = function()
											return entry().Pvp
										end,
									}),
								},
							})
						end),
					},
				}),
			},
		})
	end,
}

return Social
