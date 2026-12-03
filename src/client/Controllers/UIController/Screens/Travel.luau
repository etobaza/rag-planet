--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Flight = require(ReplicatedStorage.World.Flight)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Button = require(script.Parent.Parent.Widgets.Button)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Row = require(script.Parent.Parent.Widgets.Row)
local Setting = require(script.Parent.Parent.Widgets.Setting)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(110, 106, 28), Color3.fromRGB(86, 83, 20))

local Travel: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local flight = context.Controllers.FlightController
		local sandbox = context.Controllers.SandboxController
		local saved = context.Data({ "Settings" })
		local function readout(): (string, string, string, boolean)
			local phase, meters, target, active = flight:GetReadout()
			return phase, meters, target, active
		end
		local function heading(name: string): boolean
			local _, _, target, active = readout()
			return active and target == name
		end
		local function after(ready: () -> boolean, run: () -> ())
			task.spawn(function()
				task.wait(0.3)
				local deadline = os.clock() + 3
				while not ready() and os.clock() < deadline do
					task.wait(0.1)
				end
				if ready() then
					run()
				end
			end)
		end
		local function go(id: number)
			local _, _, target, active = readout()
			flight:Select(id)
			context.Close(context.Name)
			if active and target == Flight.Name(id) then
				return
			end
			if flight:IsWalking() then
				flight:Switch()
				after(function()
					return not flight:IsWalking()
				end, function()
					flight:Route()
				end)
			elseif active then
				flight:Route()
				after(function()
					local _, _, _, routed = readout()
					return not routed
				end, function()
					flight:Route()
				end)
			else
				flight:Route()
			end
		end
		local rows: { any } = {
			create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		}
		for id = 1, Flight.Destinations do
			local name = Flight.Name(id)
			table.insert(
				rows,
				Row({
					Name = `Destination{id}`,
					Text = name,
					Icon = if id == Flight.OrbitId then "Launch" else "Waypoint",
					Height = 60,
					Detail = function()
						return if heading(name)
							then "On course"
							elseif flight:IsHere(id) then "You are here"
							else ""
					end,
					LayoutOrder = id,
					Children = {
						Button({
							Name = "Go",
							Text = function()
								return if heading(name)
									then "Cancel"
									elseif flight:IsHere(id) then "Here"
									else "Fly"
							end,
							Style = function()
								return if heading(name) or flight:IsHere(id) then "Secondary" else "Primary"
							end,
							Size = UDim2.fromScale(1, 1),
							TextSize = Theme.TextSize.Caption,
							Activated = function()
								if heading(name) then
									flight:Route()
								elseif not flight:IsHere(id) then
									go(id)
								end
							end,
						}),
					},
				})
			)
		end
		return Modal({
			Context = context,
			Title = "Travel",
			Icon = "Travel",
			Tint = tint,
			Size = Vector2.new(640, 400),
			Stat = function()
				local phase = readout()
				return phase
			end,
			Children = {
				create("ScrollingFrame")({
					Name = "Destinations",
					Size = UDim2.new(1, 0, 1, -128),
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
				create("Frame")({
					Name = "Footer",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, 120),
					BackgroundTransparency = 1,
					[1] = {
						create("UIListLayout")({
							Padding = UDim.new(0, Theme.Spacing.Small),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						create("Frame")({
							Name = "Buttons",
							Size = UDim2.new(1, 0, 0, 52),
							BackgroundTransparency = 1,
							LayoutOrder = 1,
							[1] = {
								create("UIListLayout")({
									FillDirection = Enum.FillDirection.Horizontal,
									Padding = UDim.new(0, Theme.Spacing.Small),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								Button({
									Name = "Revive",
									Text = "Revive all",
									Icon = "Revive",
									Style = "Secondary",
									Size = UDim2.new(0.5, -4, 1, 0),
									TextSize = Theme.TextSize.Caption,
									LayoutOrder = 1,
									Disabled = function()
										return not flight:IsWalking()
									end,
									Activated = function()
										sandbox:Revive()
									end,
								}),
								Button({
									Name = "Home",
									Text = "Back to spawn",
									Icon = "Home",
									Style = "Secondary",
									Size = UDim2.new(0.5, -4, 1, 0),
									TextSize = Theme.TextSize.Caption,
									LayoutOrder = 2,
									Disabled = function()
										return not flight:IsWalking()
									end,
									Activated = function()
										context.Close(context.Name)
										sandbox:Home()
									end,
								}),
							},
						}),
						Setting({
							Setting = "AlwaysRevive",
							Text = "Always revive",
							Saved = saved,
							LayoutOrder = 2,
						}),
					},
				}),
			},
		})
	end,
}

return Travel
