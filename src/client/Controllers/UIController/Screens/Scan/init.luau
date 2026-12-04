--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Input = require(script.Parent.Parent.Input)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Bar = require(script.Parent.Parent.Widgets.Bar)
local Button = require(script.Parent.Parent.Widgets.Button)
local Icon = require(script.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Widgets.Label)
local Figure = require(script.Figure)
local HitCard = require(script.HitCard)

local create = Vide.create

type Injury = { Kind: string, Level: string, Count: number, Text: string }
type Event = { Time: number, Text: string, By: string? }
type Summary = {
	Name: string,
	State: string,
	Tone: string,
	Note: string,
	Alive: boolean,
	Awake: boolean,
	Blood: number,
	Oxygen: number,
	Pain: number,
	Shock: string,
	Pulse: number,
	Systolic: number,
	Diastolic: number,
	Limbs: { [string]: string },
	Parts: { [string]: string },
	Lost: { [string]: boolean },
	Anatomy: string,
	Injuries: { Injury },
	Events: { Event },
}

local monitor = {
	Text = Color3.fromRGB(230, 232, 235),
	Muted = Color3.fromRGB(162, 168, 175),
	Green = Color3.fromRGB(111, 232, 146),
	Amber = Color3.fromRGB(245, 184, 67),
	Orange = Color3.fromRGB(247, 140, 76),
	Blood = Color3.fromRGB(146, 115, 232),
	Oxygen = Color3.fromRGB(79, 184, 232),
	Grey = Color3.fromRGB(150, 156, 164),
	Panel = Color3.fromRGB(10, 18, 13),
	Header = ColorSequence.new(Color3.fromRGB(16, 26, 20), Color3.fromRGB(10, 18, 13)),
}

local levelColors: { [string]: Color3 } = {
	Ok = monitor.Green,
	Hurt = monitor.Amber,
	Bad = monitor.Orange,
	Gone = monitor.Orange,
}

local width = 420
local touchWidth = 360
local touchRow = 62
local headerHeight = 56
local roomy = { Figure = 180, Body = 250, Rows = 10 }
local tight = { Figure = 108, Body = 150, Rows = 6 }
local roomyHeight = 640
local briefSeconds = 4
local hitWait = 1
local hitLead = 0.3
local cardWide = Vector2.new(360, 172)
local cardNarrow = Vector2.new(226, 82)
local flyButton = 66

local function toneColor(tone: string): Color3
	return if tone == "Good" then monitor.Green elseif tone == "Warn" then monitor.Amber else monitor.Orange
end

local function vitalRow(
	name: string,
	text: () -> string,
	color: () -> Color3,
	order: number,
	bar: (() -> number)?,
	barColor: Color3?
): GuiObject
	return create("Frame")({
		Name = name,
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		[1] = {
			Label({
				Name = "Name",
				Text = string.upper(name),
				Size = UDim2.new(0, 84, 1, 0),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Heavy,
				Color = monitor.Muted,
				Wrapped = false,
			}),
			Label({
				Name = "Value",
				Text = text,
				Position = UDim2.fromOffset(84, 0),
				Size = UDim2.new(0, 86, 1, 0),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Heavy,
				Color = color,
				Wrapped = false,
			}),
			Bar({
				Name = "Meter",
				Value = bar or function()
					return 0
				end,
				Color = barColor,
				Visible = bar ~= nil,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 176, 0.5, 0),
				Size = UDim2.new(1, -176, 0, 8),
			}),
		},
	})
end

local function ecg(summary: () -> Summary?, running: () -> boolean): GuiObject
	local points: { Vector2 } = {}
	for index = 0, 48 do
		local t = index / 48
		local beat = (t * 2) % 1
		local y = 0.5
		if beat > 0.3 and beat < 0.34 then
			y = 0.62
		elseif beat >= 0.34 and beat < 0.38 then
			y = 0.08
		elseif beat >= 0.38 and beat < 0.42 then
			y = 0.82
		elseif beat > 0.55 and beat < 0.65 then
			y = 0.4
		end
		table.insert(points, Vector2.new(t, y))
	end
	local segments: { GuiObject } = {}
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local w, h = 840, 52
		local dx, dy = (b.X - a.X) * w, (b.Y - a.Y) * h
		local length = math.sqrt(dx * dx + dy * dy)
		table.insert(
			segments,
			create("Frame")({
				Name = "Trace",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale((a.X + b.X) / 2, (a.Y + b.Y) / 2),
				Size = UDim2.fromOffset(length + 1, 2),
				Rotation = math.deg(math.atan2(dy, dx)),
				BackgroundColor3 = monitor.Green,
				BorderSizePixel = 0,
			})
		)
	end
	local pulse = Vide.derive(function()
		local current = summary()
		return if current then math.round(current.Pulse / 10) * 10 else 0
	end)
	local scroll, tween = VideRipple.useTween(0, { duration = 1, easing = "linear" })
	Vide.effect(function()
		local bpm = pulse()
		if running() and bpm > 0 then
			tween:configure({ duration = 120 / bpm, repeats = math.huge })
			tween:setPosition(0)
			tween:setGoal(1)
		else
			tween:configure({ repeats = 1 })
			tween:setPosition(0)
			tween:setGoal(0)
		end
	end)
	local function flat(): boolean
		return pulse() <= 0
	end
	return create("Frame")({
		Name = "Ecg",
		Size = UDim2.new(1, 0, 0, 52),
		Visible = running,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = 2,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Small) }),
			create("Frame")({
				Name = "Strip",
				Size = UDim2.fromScale(2, 1),
				Position = function()
					return UDim2.fromScale(-scroll(), 0)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					return not flat()
				end,
				[1] = segments,
			}),
			create("Frame")({
				Name = "Flat",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.new(1, 0, 0, 2),
				BackgroundColor3 = monitor.Orange,
				BorderSizePixel = 0,
				Visible = flat,
			}),
		},
	})
end

local function panel(
	context: Types.Context,
	summary: () -> Summary?,
	shown: () -> number,
	ping: () -> Figure.Ping?,
	dismiss: () -> (),
	touch: () -> boolean
): GuiObject
	local tab = Vide.source("Injuries")
	local folded = Vide.source(false)
	Vide.effect(function()
		if touch() then
			folded(true)
		end
	end)
	local offset = Vide.source(Vector2.zero)
	local dragging: InputObject? = nil
	local dragStart = Vector2.zero
	local dragFrom = Vector2.zero

	Vide.cleanup(UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging) then
			offset(dragFrom + (Vector2.new(input.Position.X, input.Position.Y) - dragStart) / context.Scale())
		end
	end))
	Vide.cleanup(UserInputService.InputEnded:Connect(function(input: InputObject)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end))

	local monitorContent = Vide.source(Vector2.zero)
	local function top(): number
		return Theme.Spacing.Small + (touchRow + Theme.Spacing.Medium) * context.Scale()
	end
	local function monitorMax(): number
		local margin = if touch() then top() + Theme.Spacing.Medium else Theme.Spacing.Medium * 2
		return (context.Size().Y - margin) / context.Scale() - headerHeight
	end
	local function room(): typeof(roomy)
		return if context.Size().Y / context.Scale() >= roomyHeight then roomy else tight
	end
	local function listSize(): UDim2
		return UDim2.new(1, -room().Figure - 8, 1, 0)
	end
	local function listPosition(): UDim2
		return UDim2.fromOffset(room().Figure + 8, 0)
	end
	local function value(read: (Summary) -> string): () -> string
		return function()
			local current = summary()
			return if current then read(current) else "--"
		end
	end
	local function threshold(
		read: (Summary) -> number,
		amber: number,
		orange: number,
		low: boolean
	): () -> Color3
		return function()
			local current = summary()
			if not current then
				return monitor.Muted
			end
			local v = read(current)
			if if low then v <= orange else v >= orange then
				return monitor.Orange
			elseif if low then v <= amber else v >= amber then
				return monitor.Amber
			end
			return monitor.Green
		end
	end
	local function visible(): boolean
		return shown() > 0.01
	end

	local injuries = create("Frame")({
		Name = "Injuries",
		Size = listSize,
		Position = listPosition,
		BackgroundTransparency = 1,
		Visible = function()
			return tab() == "Injuries"
		end,
		[1] = {
			create("UIListLayout")({ Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
			Vide.indexes(function()
				local current = summary()
				local list = if current then current.Injuries else {}
				local shownList = {}
				for index = 1, math.min(room().Rows, #list) do
					shownList[index] = list[index]
				end
				return shownList
			end, function(injury: () -> Injury, index: number)
				return Label({
					Name = "Injury",
					Text = function()
						local entry = injury()
						return if entry.Count > 1 then `{entry.Count} {entry.Text}` else entry.Text
					end,
					Size = UDim2.new(1, 0, 0, 20),
					AutomaticSize = Enum.AutomaticSize.None,
					TextSize = Theme.TextSize.Caption,
					Color = function()
						return levelColors[injury().Level] or monitor.Text
					end,
					Wrapped = false,
					LayoutOrder = index,
				})
			end),
			Label({
				Name = "More",
				Text = function()
					local current = summary()
					local extra = if current then #current.Injuries - room().Rows else 0
					return if extra > 0 then `+{extra} more` else ""
				end,
				Size = UDim2.new(1, 0, 0, 20),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Color = monitor.Muted,
				LayoutOrder = 99,
			}),
		},
	})
	local log = create("Frame")({
		Name = "Log",
		Size = listSize,
		Position = listPosition,
		BackgroundTransparency = 1,
		Visible = function()
			return tab() == "Log"
		end,
		[1] = {
			create("UIListLayout")({ Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
			Vide.indexes(function()
				local current = summary()
				local list = if current then current.Events else {}
				local recent = {}
				for index = #list, math.max(1, #list - room().Rows + 1), -1 do
					table.insert(recent, list[index])
				end
				return recent
			end, function(event: () -> Event, index: number)
				return Label({
					Name = "Event",
					Text = function()
						local entry = event()
						return if entry.By then `{entry.Text} ({entry.By})` else entry.Text
					end,
					Size = UDim2.new(1, 0, 0, 20),
					AutomaticSize = Enum.AutomaticSize.None,
					TextSize = Theme.TextSize.Caption,
					Color = monitor.Text,
					Wrapped = false,
					LayoutOrder = index,
				})
			end),
		},
	})

	return create("Frame")({
		Name = "Panel",
		AnchorPoint = function()
			return if touch() then Vector2.zero else Vector2.new(1, 0.5)
		end,
		Position = function()
			local scale = context.Scale()
			local drag = offset() * scale
			local across = if touch() then touchWidth else width
			local hide = (1 - shown()) * (across * scale + Theme.Spacing.Medium + Theme.SafeAreaBleed)
			if not touch() then
				return UDim2.new(1, -Theme.Spacing.Medium + hide + drag.X, 0.5, drag.Y)
			end
			return UDim2.fromOffset(Theme.Spacing.Medium - hide + drag.X, top() + drag.Y)
		end,
		Size = function()
			return UDim2.fromOffset(if touch() then touchWidth else width, 0)
		end,
		Active = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = monitor.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Visible = visible,
		[1] = {
			create("UIScale")({ Scale = context.Scale }),
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
			create("UIStroke")({
				Color = function()
					local current = summary()
					return if current then toneColor(current.Tone) else monitor.Green
				end,
				Thickness = 1.5,
				Transparency = 0.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
			create("TextButton")({
				Name = "Header",
				Size = UDim2.new(1, 0, 0, headerHeight),
				BackgroundColor3 = Theme.Colors.Text,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				LayoutOrder = 1,
				InputBegan = function(input: InputObject)
					if
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					then
						dragging = input
						dragStart = Vector2.new(input.Position.X, input.Position.Y)
						dragFrom = Vide.untrack(offset)
					end
				end,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
					create("UIGradient")({ Color = monitor.Header, Rotation = 90 }),
					Icon({
						Icon = "Vitals",
						Position = UDim2.fromOffset(12, 10),
						Size = UDim2.fromOffset(36, 36),
						Color = monitor.Green,
					}),
					Label({
						Name = "Title",
						Text = function()
							local current = summary()
							return if current
								then string.upper(`{current.Name} · {current.State}`)
								else "BODY SCAN"
						end,
						Position = UDim2.fromOffset(56, 6),
						Size = UDim2.new(1, -170, 0, 24),
						AutomaticSize = Enum.AutomaticSize.None,
						Font = Theme.Fonts.Heavy,
						Color = function()
							local current = summary()
							return if current then toneColor(current.Tone) else monitor.Green
						end,
						Wrapped = false,
					}),
					Label({
						Name = "Note",
						Text = value(function(current: Summary)
							return current.Note
						end),
						Position = UDim2.fromOffset(56, 30),
						Size = UDim2.new(1, -170, 0, 20),
						AutomaticSize = Enum.AutomaticSize.None,
						TextSize = Theme.TextSize.Caption,
						Color = monitor.Muted,
						Wrapped = false,
					}),
					Button({
						Name = "Fold",
						Icon = function()
							return if folded() then "Plus" else "Minus"
						end,
						Style = "Secondary",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -60, 0.5, 0),
						Size = UDim2.fromOffset(46, 46),
						Activated = function()
							folded(not Vide.untrack(folded))
						end,
					}),
					Button({
						Name = "Close",
						Icon = "Close",
						Style = "Secondary",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -8, 0.5, 0),
						Size = UDim2.fromOffset(46, 46),
						Activated = dismiss,
					}),
				},
			}),
			create("ScrollingFrame")({
				Name = "Monitor",
				Size = function()
					local content = monitorContent().Y / context.Scale()
						+ Theme.Spacing.Small
						+ Theme.Spacing.Medium
					return UDim2.new(1, 0, 0, math.min(content, math.max(monitorMax(), 80)))
				end,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarThickness = 4,
				ScrollBarImageTransparency = 0.45,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				LayoutOrder = 2,
				[1] = {
					create("UIPadding")({
						PaddingLeft = UDim.new(0, Theme.Spacing.Medium),
						PaddingRight = UDim.new(0, Theme.Spacing.Medium),
						PaddingTop = UDim.new(0, Theme.Spacing.Small),
						PaddingBottom = UDim.new(0, Theme.Spacing.Medium),
					}),
					create("UIListLayout")({
						Padding = UDim.new(0, Theme.Spacing.Small),
						SortOrder = Enum.SortOrder.LayoutOrder,
						[1] = Vide.changed("AbsoluteContentSize", monitorContent),
					}),
					ecg(summary, function()
						return visible() and not (touch() and folded())
					end),
					vitalRow(
						"Blood",
						value(function(current: Summary)
							return `{math.round(current.Blood)}%`
						end),
						threshold(function(current: Summary)
							return current.Blood
						end, 85, 60, true),
						3,
						function()
							local current = summary()
							return if current then current.Blood / 100 else 0
						end,
						monitor.Blood
					),
					vitalRow(
						"Oxygen",
						value(function(current: Summary)
							return `{math.round(current.Oxygen)}%`
						end),
						threshold(function(current: Summary)
							return current.Oxygen
						end, 80, 60, true),
						4,
						function()
							local current = summary()
							return if current then current.Oxygen / 100 else 0
						end,
						monitor.Oxygen
					),
					vitalRow(
						"Pain",
						value(function(current: Summary)
							return `{math.round(current.Pain)}%`
						end),
						threshold(function(current: Summary)
							return current.Pain
						end, 30, 70, false),
						5,
						function()
							local current = summary()
							return if current then current.Pain / 100 else 0
						end,
						monitor.Grey
					),
					create("Frame")({
						Name = "Details",
						Size = UDim2.fromScale(1, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						LayoutOrder = 6,
						Visible = function()
							return not folded()
						end,
						[1] = {
							create("UIListLayout")({
								Padding = UDim.new(0, Theme.Spacing.Small),
								SortOrder = Enum.SortOrder.LayoutOrder,
							}),
							vitalRow(
								"Shock",
								value(function(current: Summary)
									return current.Shock
								end),
								function()
									local current = summary()
									local shock = if current then current.Shock else "None"
									return if shock == "None"
										then monitor.Green
										elseif shock == "Mild" then monitor.Amber
										else monitor.Orange
								end,
								1
							),
							vitalRow(
								"Pressure",
								value(function(current: Summary)
									return `{math.round(current.Systolic)}/{math.round(current.Diastolic)}`
								end),
								threshold(function(current: Summary)
									return current.Systolic
								end, 89, 69, true),
								2
							),
							vitalRow(
								"Heart",
								value(function(current: Summary)
									return `{math.round(current.Pulse)} bpm`
								end),
								function()
									local current = summary()
									if not current then
										return monitor.Muted
									end
									local bpm = current.Pulse
									return if bpm <= 0 or bpm >= 170
										then monitor.Orange
										elseif bpm >= 110 or bpm < 50 then monitor.Amber
										else monitor.Green
								end,
								3
							),
							create("Frame")({
								Name = "Tabs",
								Size = UDim2.new(1, 0, 0, 44),
								BackgroundTransparency = 1,
								LayoutOrder = 4,
								[1] = {
									create("UIListLayout")({
										FillDirection = Enum.FillDirection.Horizontal,
										Padding = UDim.new(0, Theme.Spacing.Small),
										SortOrder = Enum.SortOrder.LayoutOrder,
									}),
									Button({
										Name = "InjuriesTab",
										Text = "Injuries",
										Style = function()
											return if tab() == "Injuries" then "Selected" else "Secondary"
										end,
										Size = UDim2.fromOffset(130, 44),
										TextSize = Theme.TextSize.Caption,
										LayoutOrder = 1,
										Sound = "Tab",
										Activated = function()
											tab("Injuries")
										end,
									}),
									Button({
										Name = "LogTab",
										Text = "What happened",
										Style = function()
											return if tab() == "Log" then "Selected" else "Secondary"
										end,
										Size = UDim2.fromOffset(170, 44),
										TextSize = Theme.TextSize.Caption,
										LayoutOrder = 2,
										Sound = "Tab",
										Activated = function()
											tab("Log")
										end,
									}),
								},
							}),
							create("Frame")({
								Name = "Body",
								Size = function()
									return UDim2.new(1, 0, 0, room().Body)
								end,
								BackgroundTransparency = 1,
								LayoutOrder = 5,
								[1] = {
									create("Frame")({
										Name = "Anatomy",
										Size = function()
											return UDim2.new(0, room().Figure, 1, 0)
										end,
										BackgroundTransparency = 1,
										[1] = {
											Figure({
												Reading = summary,
												Size = UDim2.fromScale(1, 1),
												Ping = ping,
											}),
										},
									}),
									injuries,
									log,
								},
							}),
						},
					}),
				},
			}),
		},
	})
end

local Scan: Types.Screen = {
	Layer = "Hud",
	Order = 2,
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local sandbox = context.Controllers.SandboxController
		local npcs = context.Controllers.NpcController
		local device = Input.UseDevice()
		local miniSetting = context.Data({ "Settings", "MiniScan" })
		local summary = Vide.source(nil :: Summary?)
		local brief = Vide.source(nil :: Model?)
		local dismissed = Vide.source(nil :: Model?)
		local ping = Vide.source(nil :: Figure.Ping?)
		local panelShown, panelTween = VideRipple.useTween(0, { duration = 0.2, easing = "quadOut" })
		local cardShown, cardTween = VideRipple.useTween(0, { duration = 0.22, easing = "quadOut" })
		local seenMarker = 0
		local seenHit = Vide.untrack(function()
			return npcs:HitStamp()
		end)
		local markerAt = -math.huge
		local hitAt = -math.huge
		local briefTimer: thread? = nil

		local function scanned(): Model?
			local model = sandbox:GetScan()
			return if model and model ~= dismissed() then model else nil
		end
		local function mini(): boolean
			return scanned() == nil and brief() ~= nil and sandbox:IsWalking()
		end
		local function target(): Model?
			return scanned() or brief()
		end
		local function narrow(): boolean
			return device() == "Touch"
		end

		local function open()
			local model = npcs:LastHit()
			if not model or Vide.untrack(miniSetting) == false then
				return
			end
			brief(model)
			if briefTimer then
				task.cancel(briefTimer)
			end
			briefTimer = task.delay(briefSeconds, function()
				briefTimer = nil
				brief(nil)
			end)
		end
		Vide.effect(function()
			local marker = sandbox:GetMarker()
			if marker.Stamp == seenMarker or marker.Stamp == 0 then
				return
			end
			seenMarker = marker.Stamp
			markerAt = os.clock()
			if markerAt - hitAt <= hitLead then
				open()
			end
		end)
		Vide.effect(function()
			local stamp = npcs:HitStamp()
			if stamp == seenHit then
				return
			end
			seenHit = stamp
			hitAt = os.clock()
			if hitAt - markerAt <= hitWait then
				open()
			end
		end)
		Vide.effect(function()
			local model = sandbox:GetScan()
			if model ~= Vide.untrack(dismissed) then
				dismissed(nil)
			end
		end)
		Vide.effect(function()
			npcs:Xray(scanned())
		end)
		Vide.effect(function()
			panelTween:setGoal(if scanned() ~= nil then 1 else 0)
		end)
		Vide.effect(function()
			cardTween:setGoal(if mini() then 1 else 0)
		end)

		local refresh: thread? = nil
		local hits: RBXScriptConnection? = nil
		Vide.effect(function()
			local model = target()
			if refresh then
				task.cancel(refresh)
				refresh = nil
			end
			if hits then
				hits:Disconnect()
				hits = nil
			end
			if not model then
				return
			end
			local function pingPart()
				local part = model:GetAttribute("HitPart")
				if type(part) == "string" then
					ping({ Part = part, Stamp = os.clock() })
				end
			end
			pingPart()
			hits = model:GetAttributeChangedSignal("Hit"):Connect(pingPart)
			refresh = task.spawn(function()
				while true do
					summary(npcs:Scan(model))
					task.wait(0.1)
				end
			end)
		end)
		Vide.cleanup(function()
			if refresh then
				task.cancel(refresh)
			end
			if hits then
				hits:Disconnect()
			end
			if briefTimer then
				task.cancel(briefTimer)
			end
			npcs:Xray(nil)
		end)

		local function cardSize(): Vector2
			return (if narrow() then cardNarrow else cardWide) * context.Scale()
		end

		return create("Frame")({
			Name = "Scan",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			[1] = {
				panel(context, summary, panelShown, ping, function()
					dismissed(Vide.untrack(scanned))
					brief(nil)
				end, narrow),
				create("Frame")({
					Name = "Brief",
					AnchorPoint = function()
						return if narrow() then Vector2.new(1, 0) else Vector2.new(1, 0.5)
					end,
					Position = function()
						local hide = 1 - cardShown()
						local size = cardSize()
						if narrow() then
							return UDim2.new(
								1,
								-Theme.Spacing.Medium - (flyButton + Theme.Spacing.Small) * context.Scale(),
								0,
								Theme.Spacing.Small
									- hide * (size.Y + Theme.Spacing.Small + Theme.SafeAreaBleed)
							)
						end
						return UDim2.new(
							1,
							-Theme.Spacing.Medium
								+ hide * (size.X + Theme.Spacing.Medium + Theme.SafeAreaBleed),
							0.5,
							0
						)
					end,
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					Interactable = false,
					Visible = function()
						return cardShown() > 0.01
					end,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						HitCard({
							Reading = function()
								return summary() :: any
							end,
							Ping = ping,
							Narrow = narrow,
							Active = mini,
						}),
					},
				}),
			},
		})
	end,
}

return Scan
