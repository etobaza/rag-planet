--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Tile = require(script.Parent.Parent.Parent.Widgets.Tile)
local State = require(script.Parent.State)

local create = Vide.create

local Menu = {}

local entries = {
	{ "Tools", "Tools" },
	{ "Lab", "Lab" },
	{ "Dummies", "Dummies" },
	{ "Travel", "Travel" },
	{ "Social", "Social" },
	{ "Shop", "Shop" },
}

local function count(map: any): number
	local total = 0
	if type(map) == "table" then
		for _, value in map do
			if value == true then
				total += 1
			end
		end
	end
	return total
end

function Menu.Grid(state: State.State, badges: { [string]: () -> string? }, layoutOrder: number): GuiObject
	local context = state.Context
	local fresh = context.Data({ "Tools", "Fresh" })
	local children: { any } = {
		create("UIGridLayout")({
			CellSize = function()
				return if state.Device() == "Touch"
					then UDim2.fromOffset(66, 60)
					else UDim2.fromOffset(84, 76)
			end,
			CellPadding = UDim2.fromOffset(Theme.Spacing.Small, Theme.Spacing.Small),
			FillDirectionMaxCells = function()
				return if state.Device() == "Touch" then 3 else 2
			end,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, entry in entries do
		local screen = entry[1]
		table.insert(
			children,
			Tile({
				Name = screen,
				Icon = entry[2],
				Text = screen,
				LayoutOrder = index,
				Size = UDim2.fromOffset(84, 76),
				Selected = function()
					return context.Modal() == screen
				end,
				Fresh = if screen == "Tools"
					then function()
						return count(fresh()) > 0
					end
					else nil,
				Badge = badges[screen],
				Activated = function()
					state.Ui:Toggle(screen)
				end,
			})
		)
	end
	return create("Frame")({
		Name = "Menu",
		Size = function()
			return if state.Device() == "Touch"
				then UDim2.fromOffset(66 * 3 + 12, 0)
				else UDim2.fromOffset(84 * 2 + 6, 0)
		end,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = layoutOrder,
		[1] = children,
	})
end

function Menu.Corner(state: State.State, badges: { [string]: () -> string? }): { GuiObject }
	local context = state.Context
	local function small(): UDim2
		return if state.Compact() then UDim2.fromOffset(60, 56) else UDim2.fromOffset(72, 66)
	end
	local tiles: { GuiObject } = {}
	for index, screen in { "Progress", "Events", "Settings" } do
		table.insert(
			tiles,
			Tile({
				Name = screen,
				Icon = if screen == "Progress" then "Gift" else screen,
				Text = if screen == "Progress" then "Log" else screen,
				LayoutOrder = 10 + index,
				Size = small,
				Badge = badges[screen],
				Selected = function()
					return context.Modal() == screen
				end,
				Activated = function()
					state.Ui:Toggle(screen)
				end,
			})
		)
	end
	return tiles
end

return Menu
