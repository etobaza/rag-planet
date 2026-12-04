--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Directory = require(ReplicatedStorage.Multiplayer.Directory)
local Requests = require(script.Parent.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Button = require(script.Parent.Parent.Parent.Widgets.Button)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)
local Entry = require(script.Parent.Entry)
local State = require(script.Parent.State)

local create = Vide.create

local Games = {}

local pageRows = 4
local barHeight = 48
local refreshSeconds = 3

function Games.Render(state: State.State, visible: () -> boolean): GuiObject
	local rows = Vide.source({} :: { Directory.Row })
	local note = Vide.source("Loading games...")
	local query = Vide.source("")
	local sort = Vide.source(1)
	local page = Vide.source(1)
	local loading = false
	local fetchedAt = -math.huge

	local function load(force: boolean)
		local age = os.clock() - fetchedAt
		if loading or age < refreshSeconds or (not force and age < Multiplayer.ListSeconds) then
			return
		end
		loading = true
		task.spawn(function()
			local result, list = Requests.Games()
			loading = false
			fetchedAt = os.clock()
			if result == Multiplayer.Results.Ok then
				rows(list)
				note("")
			else
				note(Multiplayer.ResultText[result] or "")
			end
		end)
	end
	Vide.effect(function()
		if visible() then
			task.defer(load, false)
		end
	end)

	local function shown(): { Directory.Row }
		return Directory.Sort(Directory.Search(rows(), query()), Multiplayer.Sorts[sort()], state.Region())
	end
	local function pages(): number
		return math.max(1, math.ceil(#shown() / pageRows))
	end
	local function current(): number
		return math.clamp(page(), 1, pages())
	end
	local function slice(): { Directory.Row }
		local list, first = shown(), (current() - 1) * pageRows
		local out: { Directory.Row } = {}
		for index = first + 1, math.min(first + pageRows, #list) do
			table.insert(out, list[index])
		end
		return out
	end
	local function empty(): string
		if #slice() > 0 then
			return ""
		elseif note() ~= "" then
			return note()
		end
		return if #rows() > 0 then "No games match." else "No open games right now."
	end
	local function turn(step: number)
		page(math.clamp(Vide.untrack(current) + step, 1, Vide.untrack(pages)))
	end

	local search = create("TextBox")({
		Name = "Search",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Card,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		PlaceholderText = "Name or code",
		PlaceholderColor3 = Theme.Colors.TextMuted,
		Text = query,
		TextSize = Theme.TextSize.Body,
		FontFace = Theme.Fonts.Bold,
		TextColor3 = Theme.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		[1] = {
			Vide.changed("Text", function(text: string)
				query(text)
				page(1)
			end),
			create("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }),
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			create("UIPadding")({ PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
		},
	})

	return create("Frame")({
		Name = "Games",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[1] = {
			create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("Frame")({
				Name = "Bar",
				Size = UDim2.new(1, 0, 0, barHeight),
				BackgroundTransparency = 1,
				LayoutOrder = 1,
				[1] = {
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, Theme.Spacing.Small),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					search,
					Button({
						Name = "Sort",
						Text = function()
							return Multiplayer.Sorts[sort()]
						end,
						Style = "Secondary",
						Size = UDim2.new(0, 112, 1, 0),
						TextSize = Theme.TextSize.Caption,
						LayoutOrder = 2,
						Activated = function()
							sort(Vide.untrack(sort) % #Multiplayer.Sorts + 1)
							page(1)
						end,
					}),
					Button({
						Name = "Refresh",
						Icon = "Reroll",
						Style = "Secondary",
						Size = UDim2.fromOffset(barHeight, barHeight),
						LayoutOrder = 3,
						Activated = function()
							load(true)
						end,
					}),
					Button({
						Name = "Back",
						Icon = "Back",
						Style = "Secondary",
						Size = UDim2.fromOffset(barHeight, barHeight),
						LayoutOrder = 4,
						Disabled = function()
							return current() <= 1
						end,
						Activated = function()
							turn(-1)
						end,
					}),
					Label({
						Name = "Page",
						Text = function()
							return `{current()}/{pages()}`
						end,
						Size = UDim2.new(0, 44, 1, 0),
						AutomaticSize = Enum.AutomaticSize.None,
						TextSize = Theme.TextSize.Caption,
						Font = Theme.Fonts.Heavy,
						XAlignment = Enum.TextXAlignment.Center,
						Wrapped = false,
						LayoutOrder = 5,
					}),
					Button({
						Name = "Next",
						Icon = "Forward",
						Style = "Secondary",
						Size = UDim2.fromOffset(barHeight, barHeight),
						LayoutOrder = 6,
						Disabled = function()
							return current() >= pages()
						end,
						Activated = function()
							turn(1)
						end,
					}),
				},
			}),
			create("Frame")({
				Name = "List",
				Size = UDim2.fromScale(1, 0),
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				[1] = {
					create("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }),
					create("UIListLayout")({
						Padding = UDim.new(0, Theme.Spacing.Small),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Label({
						Name = "Empty",
						Text = empty,
						TextSize = Theme.TextSize.Caption,
						Color = Theme.Colors.TextMuted,
						LayoutOrder = 0,
						Visible = function()
							return empty() ~= ""
						end,
					}),
					Vide.indexes(slice, function(row: () -> Directory.Row, index: number)
						return Entry({
							Name = "Game",
							Row = row,
							Title = function()
								return row().HostName
							end,
							Here = function()
								return row().Code == state.Code()
							end,
							Busy = state.Busy,
							Join = function()
								state.Run("Join", 0, Vide.untrack(row).Code)
							end,
							LayoutOrder = index,
						})
					end),
				},
			}),
		},
	})
end

return Games
