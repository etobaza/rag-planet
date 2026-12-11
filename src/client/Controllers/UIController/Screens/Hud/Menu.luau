--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Tile = require(script.Parent.Parent.Parent.Widgets.Tile)
local State = require(script.Parent.State)

local create = Vide.create

local Menu = {}

local entries = {
	{ "Tools", "Tools", "Tools" },
	{ "Lab", "Lab", "Sandbox" },
	{ "Dummies", "Dummies", "Dummies" },
	{ "Travel", "Travel", "Travel" },
	{ "Multiplayer", "Multiplayer", "Online" },
	{ "Shop", "Shop", "Shop" },
}
local offTouch: { [string]: boolean } = { Dummies = true, Travel = true }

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
	local function cell(): Vector2
		return if state.Device() == "Touch" then Vector2.new(70, 60) else Vector2.new(84, 76)
	end
	local function columns(): number
		return if state.Device() ~= "Touch" and context.Size().Y / context.Scale() < 640 then 3 else 2
	end
	local children: { any } = {
		create("UIGridLayout")({
			CellSize = function()
				local size = cell()
				return UDim2.fromOffset(size.X, size.Y)
			end,
			CellPadding = UDim2.fromOffset(Theme.Spacing.Small, Theme.Spacing.Small),
			FillDirectionMaxCells = columns,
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
				Text = entry[3],
				LayoutOrder = index,
				Size = UDim2.fromOffset(84, 76),
				Visible = function()
					return state.Device() ~= "Touch" or not offTouch[screen]
				end,
				Selected = function()
					return context.Modal() == screen
				end,
				Fresh = if screen == "Tools"
					then function()
						return count(fresh()) > 0
					end
					else nil,
				Badge = badges[screen],
				Promo = if screen == "Shop"
					then function()
						return context.Modal() == nil and not state.Clean()
					end
					else nil,
				Activated = function()
					state.Ui:Toggle(screen)
				end,
			})
		)
	end
	return create("Frame")({
		Name = "Menu",
		Size = function()
			local across = columns()
			return UDim2.fromOffset(cell().X * across + Theme.Spacing.Small * (across - 1), 0)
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
		return if state.Compact() then UDim2.fromOffset(72, 56) else UDim2.fromOffset(72, 66)
	end
	local tiles: { GuiObject } = {}
	for index, screen in { "Progress", "Events", "Settings" } do
		table.insert(
			tiles,
			Tile({
				Name = screen,
				Icon = screen,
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
