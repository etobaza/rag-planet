--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Progress = require(ReplicatedStorage.Config.Progress)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Setting = require(script.Parent.Parent.Widgets.Setting)
local Tabs = require(script.Parent.Parent.Widgets.Tabs)

local create = Vide.create

type Entry = { any }

local groups: { [string]: { Entry } } = {
	Tools = {
		{ "AutoAdd", "Auto-add new tools" },
		{ "Marker", "Aim marker" },
		{ "MarkerStyle", "Marker style", { "Thin", "Classic", "Dot", "Circle" } },
		{ "MarkerSize", "Marker size" },
		{ "BulletForce", "Bullet force", { "Low", "Normal", "High" } },
		{ "AimAssist", "Aim assist", { "Off", "Light", "Normal", "Strong" } },
		{ "ShoulderCam", "Shoulder camera" },
		{ "Shake", "Screen shake" },
		{ "Vibration", "Vibration" },
		{ "SprintZoom", "Sprint zoom" },
		{ "Fov", "Field of view" },
		{ "GoldTools", "Gold tools" },
	},
	Dummies = {
		{ "AlwaysRevive", "Always revive" },
		{ "Helpers", "Dummies help me" },
		{ "Goo", "Goo" },
		{ "XrayBones", "X-ray bones" },
		{ "Accidents", "City accidents" },
	},
	Sound = {
		{ "Music", "Music" },
		{ "Sfx", "Sounds" },
		{ "Ambient", "Ambience" },
		{ "Speech", "Dummy speech" },
		{ "Emoji", "Speech emoji" },
	},
	Screen = {
		{ "HitLines", "Hit lines" },
		{ "MiniScan", "Body card on hit" },
		{ "SlowButton", "Slow button" },
		{ "LowMode", "Low effects" },
		{ "AccidentPing", "Accident alerts" },
	},
	World = {
		{ "TimeOfDay", "Time of day", { "Morning", "Dusk", "Day", "Night" } },
		{ "SpiderFree", "No spiders" },
		{ "SnakeFree", "No snakes" },
	},
	Danger = {
		{ "HurtMe", "Dummies hurt me" },
		{ "FightBack", "Dummies fight back" },
		{ "AnimalsAttack", "Animals attack me" },
		{ "Untouchable", "Untouchable" },
		{ "Wanted", "Wanted level" },
	},
}

local order = { "Tools", "Dummies", "Sound", "Screen", "World", "Danger" }
local labels = { Tools = "Controls" }
local icons = {
	Tools = "SettingsTools",
	Dummies = "SettingsDummies",
	Sound = "Sound",
	Screen = "Screen",
	World = "World",
	Danger = "Danger",
}
local tint = ColorSequence.new(Color3.fromRGB(51, 101, 148), Color3.fromRGB(39, 79, 117))

local function percent(value: number): string
	return `{value}%`
end

local SettingsScreen: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local saved = context.Data({ "Settings" })
		local tab = Vide.source("Tools")
		local pages: { any } = {}
		for _, name in order do
			local rows: { any } = {
				create("UIListLayout")({
					Padding = UDim.new(0, Theme.Spacing.Small),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
			}
			for index, entry in groups[name] do
				local key = entry[1]
				if Progress.SettingByName[key] then
					local kind = Progress.SettingByName[key].Kind
					table.insert(
						rows,
						Setting({
							Setting = key,
							Text = entry[2],
							Saved = saved,
							Choices = entry[3],
							Format = if key == "Fov"
								then function(value: number): string
									return `{value}°`
								end
								elseif kind == "Number" then percent
								else nil,
							LayoutOrder = index,
						})
					)
				end
			end
			table.insert(
				pages,
				create("ScrollingFrame")({
					Name = name,
					Size = UDim2.new(1, -160, 1, 0),
					Position = UDim2.fromOffset(160, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageTransparency = 0.45,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					Visible = function()
						return tab() == name
					end,
					[1] = {
						create("UIPadding")({ PaddingRight = UDim.new(0, 10) }),
						rows,
					},
				})
			)
		end
		return Modal({
			Context = context,
			Title = "Settings",
			Icon = "Settings",
			Tint = tint,
			Size = Vector2.new(720, 400),
			Children = {
				Tabs({
					Tabs = order,
					Labels = labels,
					Icons = icons,
					Selected = function()
						return tab()
					end,
					Select = function(name: string)
						tab(name)
					end,
					Vertical = true,
					Size = UDim2.new(0, 148, 1, 0),
				}),
				pages,
			},
		})
	end,
}

return SettingsScreen
