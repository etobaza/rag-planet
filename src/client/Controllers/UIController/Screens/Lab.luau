--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Progress = require(ReplicatedStorage.Config.Progress)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Prices = require(script.Parent.Parent.Prices)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local UsePasses = require(script.Parent.Parent.UsePasses)
local Button = require(script.Parent.Parent.Widgets.Button)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Row = require(script.Parent.Parent.Widgets.Row)
local Setting = require(script.Parent.Parent.Widgets.Setting)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(17, 117, 122), Color3.fromRGB(12, 90, 94))

local modes = {
	{ "Spawn", "Summon", "Spawn 3 dummies" },
	{ "Launch", "Fling", "Launch a dummy" },
	{ "Explode", "Explode", "Explode at a point" },
	{ "Heal", "Heal", "Heal a dummy" },
	{ "Delete", "Clear", "Delete a dummy" },
	{ "Barrel", "Barrel", "Place barrels" },
}

local Lab: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local gadgets = context.Controllers.GadgetController
		local sandbox = context.Controllers.SandboxController
		local flight = context.Controllers.FlightController
		local saved = context.Data({ "Settings" })
		local passes = UsePasses()
		local mode = Vide.source(0)
		local slow = Vide.source(false)
		local frozen = Vide.source(false)
		local function refresh()
			local current = gadgets:GetMode()
			local isSlow, _, isFrozen = gadgets:GetTime()
			mode(current)
			slow(isSlow)
			frozen(isFrozen)
		end
		Vide.effect(function()
			if context.IsOpen() then
				task.defer(refresh)
			end
		end)
		local function locked(name: string?): boolean
			local perks = Ladder.Perks(passes())
			return perks.Lab ~= true and not (name == "Barrel" and perks.Barrels == true)
		end
		local function unlock(name: string): string
			return if name == "Barrel" then "Rocket" else "Lab"
		end
		local function slowScale(): number
			local value = Requests.SettingValue(Vide.untrack(saved), "SlowSpeed")
			return (if type(value) == "number" then value else 25) / 100
		end
		local function toggle(
			name: string,
			text: string,
			icon: string,
			on: () -> boolean,
			flip: () -> (),
			order: number,
			gated: boolean
		): GuiObject
			return Row({
				Name = name,
				Text = text,
				Icon = icon,
				LayoutOrder = order,
				Detail = if gated
					then function()
						return if not locked(name)
							then ""
							elseif name == "Barrel" then "Needs the Admin Panel or Rocket Launcher pass"
							else "Needs the Admin Panel pass"
					end
					else nil,
				Children = {
					Button({
						Name = "Toggle",
						Size = UDim2.fromScale(1, 1),
						TextSize = Theme.TextSize.Caption,
						Sound = "Toggle",
						Text = function()
							return if gated and locked(name)
								then Prices.Text("Pass", unlock(name))
								elseif on() then "On"
								else "Off"
						end,
						Style = function()
							return if gated and locked(name)
								then "Robux"
								elseif on() then "Primary"
								else "Stop"
						end,
						Activated = function()
							local shut = Vide.untrack(function(): boolean
								return locked(name)
							end)
							if gated and shut then
								if not Requests.Buy("Pass", unlock(name)) then
									context.Open("Shop")
								end
								return
							end
							flip()
						end,
					}),
				},
			})
		end
		local rows: { any } = {
			create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			toggle("Slow", "Slow time", "Slow", function()
				return slow()
			end, function()
				gadgets:SetSlow(not Vide.untrack(slow), slowScale())
				refresh()
			end, 1, false),
			Setting({
				Setting = "SlowSpeed",
				Text = "Slow speed",
				Saved = saved,
				Format = function(value: number): string
					return `{value}%`
				end,
				LayoutOrder = 2,
				Applied = function(value: number | boolean)
					if Vide.untrack(slow) and type(value) == "number" then
						gadgets:SetSlow(true, value / 100)
					end
				end,
			}),
			toggle("Freeze", "Stop time", "Freeze", function()
				return frozen()
			end, function()
				gadgets:SetFreeze(not Vide.untrack(frozen))
				refresh()
			end, 3, true),
			toggle("FreeCam", "Free camera", "Camera", function()
				return sandbox:IsFreeCam()
			end, function()
				context.Close(context.Name)
				sandbox:FreeCam()
			end, 4, false),
			toggle("Fly", "Fly", "Fly", function()
				return not flight:IsWalking()
			end, function()
				flight:Switch()
			end, 5, false),
		}
		for index, entry in modes do
			local id = (Gadgets.Lab :: { [string]: number })[entry[1]]
			table.insert(
				rows,
				toggle(entry[1], entry[3], entry[2], function()
					return mode() == id
				end, function()
					local current = Vide.untrack(mode)
					gadgets:SetMode(if current == id then 0 else id)
					refresh()
					if current ~= id then
						context.Close(context.Name)
					end
				end, 5 + index, true)
			)
		end
		local extras: { { any } } = {
			{ "Gravity", "Gravity", nil },
			{ "Shake", "Camera shake", "%" },
			{ "Fov", "Field of view", "°" },
			{ "LowMode", "Low effects", nil },
		}
		for index, extra in extras do
			local unit = extra[3]
			table.insert(
				rows,
				Setting({
					Setting = extra[1],
					Text = extra[2],
					Saved = saved,
					Applied = if extra[1] == "Gravity"
						then function(value: number | boolean)
							if type(value) == "number" then
								gadgets:SetGravity(value)
							end
						end
						else nil,
					Format = if unit
						then function(value: number): string
							return `{value}{unit}`
						end
						else nil,
					LayoutOrder = 20 + index,
				})
			)
		end
		table.insert(
			rows,
			Setting({
				Setting = "GooColor",
				Text = "Goo colour",
				Saved = saved,
				Swatches = Progress.GooSwatches,
				LayoutOrder = 30,
			})
		)
		return Modal({
			Context = context,
			Title = "Sandbox",
			Icon = "Lab",
			Tint = tint,
			Size = Vector2.new(620, 400),
			Stat = function()
				return if locked() then "Admin Panel: locked" else "Admin Panel: owned"
			end,
			Children = {
				create("ScrollingFrame")({
					Name = "Rows",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageTransparency = 0.45,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					[1] = {
						create("UIPadding")({ PaddingRight = UDim.new(0, 10) }),
						rows,
					},
				}),
			},
		})
	end,
}

return Lab
