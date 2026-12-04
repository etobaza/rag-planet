--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Types = require(script.Parent.Parent.Types)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Tabs = require(script.Parent.Parent.Widgets.Tabs)
local Games = require(script.Games)
local JoinCode = require(script.JoinCode)
local Play = require(script.Play)
local Room = require(script.Room)
local State = require(script.State)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(31, 111, 139), Color3.fromRGB(23, 86, 108))
local tabs = { "Play", "Games", "Room", "Code" }
local labels = { Play = "Play", Games = "Open games", Room = "Room", Code = "Join code" }
local icons = { Play = "Multiplayer", Games = "Group", Room = "Lock", Code = "Key" }
local tabWidth = 148
local pageInset = 160

local MultiplayerScreen: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local state = State.new(context)
		local tab = Vide.source("Play")
		local function visible(name: string): () -> boolean
			return function()
				return context.IsOpen() and tab() == name
			end
		end
		local function page(name: string, content: GuiObject): GuiObject
			return create("Frame")({
				Name = name,
				Position = UDim2.fromOffset(pageInset, 0),
				Size = UDim2.new(1, -pageInset, 1, 0),
				BackgroundTransparency = 1,
				Visible = function()
					return tab() == name
				end,
				[1] = content,
			})
		end
		return Modal({
			Context = context,
			Title = "Multiplayer",
			Icon = "Multiplayer",
			Tint = tint,
			Size = Vector2.new(720, 400),
			Stat = function()
				return `{State.Seats(state.Count())} here`
			end,
			Children = {
				Tabs({
					Tabs = tabs,
					Labels = labels,
					Icons = icons,
					Selected = function()
						return tab()
					end,
					Select = function(name: string)
						tab(name)
					end,
					Vertical = true,
					Size = UDim2.new(0, tabWidth, 1, 0),
				}),
				page("Play", Play.Render(state, visible("Play"))),
				page("Games", Games.Render(state, visible("Games"))),
				page("Room", Room.Render(state)),
				page("Code", JoinCode.Render(state)),
			},
		})
	end,
}

return MultiplayerScreen
