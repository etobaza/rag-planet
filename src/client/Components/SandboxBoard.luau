--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Controllers.UIController.Theme)
local Label = require(script.Parent.Parent.Controllers.UIController.Widgets.Label)
local Plaque = require(script.Parent.Parent.Controllers.UIController.Widgets.Plaque)
local Markers = require(script.Parent.Markers)

type Board = {
	Instance: Instance,
	_stop: (() -> ())?,
	_connection: RBXScriptConnection?,
}

local create = Vide.create
local titles: { [string]: string } = {
	Height = "Highest launch",
	Distance = "Longest flight",
	Chain = "Biggest chain",
	Bones = "Most bones broken",
}
local units: { [string]: string } =
	{ Height = "studs", Distance = "studs", Chain = "dummies", Bones = "bones" }
local rowHeight = 30

local function split(raw: any): (string, string)
	if type(raw) ~= "string" or raw == "" then
		return "", ""
	end
	local name, value = string.match(raw, "^(.-)%s%s+(%S+)$")
	if name and value then
		return name, value
	end
	return raw, ""
end

local function read(model: Model): { string }
	local list = table.create(5, "")
	for index = 1, 5 do
		local raw = model:GetAttribute("Top" .. index)
		list[index] = if type(raw) == "string" then raw else ""
	end
	return list
end

local function row(index: number, entries: () -> { string }): Instance
	local function part(): (string, string)
		return split(entries()[index])
	end
	local function empty(): boolean
		return (part()) == ""
	end
	local function amount(): string
		local _, value = part()
		return value
	end
	local tone = if index == 1 then Theme.Colors.Gold else Theme.Colors.TextSoft
	return create("Frame")({
		Name = `Row{index}`,
		Size = UDim2.new(1, 0, 0, rowHeight),
		BackgroundColor3 = Theme.Colors.Surface,
		BackgroundTransparency = if index % 2 == 1 then Theme.Transparency.Card else 1,
		BorderSizePixel = 0,
		LayoutOrder = index + 1,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Small) }),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, Theme.Spacing.Medium),
				PaddingRight = UDim.new(0, Theme.Spacing.Medium),
			}),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Label({
				Name = "Rank",
				Text = tostring(index),
				Size = UDim2.new(0, 36, 1, 0),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Heading,
				Font = Theme.Fonts.Heavy,
				Color = tone,
				LayoutOrder = 1,
			}),
			Label({
				Name = "Player",
				Text = function()
					local name = part()
					return if name == "" then "—" else name
				end,
				Size = UDim2.new(1, -156, 1, 0),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Heading,
				Font = Theme.Fonts.Bold,
				Color = function()
					return if empty() then Theme.Colors.TextMuted else tone
				end,
				Wrapped = false,
				LayoutOrder = 2,
			}),
			Label({
				Name = "Value",
				Text = amount,
				Size = UDim2.new(0, 120, 1, 0),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Heading,
				Font = Theme.Fonts.Heavy,
				Color = tone,
				XAlignment = Enum.TextXAlignment.Right,
				Wrapped = false,
				LayoutOrder = 3,
			}),
		},
	})
end

local function face(kind: () -> string, entries: () -> { string }): { Instance }
	local rows: { Instance } = {}
	for index = 1, 5 do
		table.insert(rows, row(index, entries))
	end
	return {
		create("Frame")({
			Name = "Board",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			[1] = {
				create("UIPadding")({
					PaddingTop = UDim.new(0, Theme.Spacing.Medium),
					PaddingBottom = UDim.new(0, Theme.Spacing.Medium),
					PaddingLeft = UDim.new(0, Theme.Spacing.Medium),
					PaddingRight = UDim.new(0, Theme.Spacing.Medium),
				}),
				create("UIListLayout")({
					Padding = UDim.new(0, Theme.Spacing.Small),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				create("Frame")({
					Name = "Header",
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = 0,
					[1] = {
						create("UIListLayout")({
							FillDirection = Enum.FillDirection.Horizontal,
							VerticalAlignment = Enum.VerticalAlignment.Bottom,
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						Label({
							Name = "Title",
							Text = function()
								return titles[kind()] or kind()
							end,
							Size = UDim2.new(1, -120, 0, 0),
							TextSize = Theme.TextSize.Title,
							Font = Theme.Fonts.Heavy,
							Color = Theme.Colors.Text,
							Wrapped = false,
							LayoutOrder = 1,
						}),
						Label({
							Name = "Unit",
							Text = function()
								return units[kind()] or ""
							end,
							Size = UDim2.fromOffset(120, 0),
							TextSize = Theme.TextSize.Caption,
							Font = Theme.Fonts.Bold,
							Color = Theme.Colors.TextMuted,
							XAlignment = Enum.TextXAlignment.Right,
							LayoutOrder = 2,
						}),
					},
				}),
				create("Frame")({
					Name = "Rule",
					Size = UDim2.new(1, 0, 0, 3),
					BackgroundColor3 = Theme.Colors.Gold,
					BorderSizePixel = 0,
					LayoutOrder = 1,
				}),
				rows,
			},
		}),
	}
end

return function(_controllers: { [string]: any })
	local SandboxBoard = Component.new({ Tag = "SandboxBoard" }) :: any

	function SandboxBoard.Start(self: Board)
		local model = self.Instance
		if not model:IsA("Model") then
			return
		end
		local entries = Vide.source(read(model))
		local kind = Vide.source(tostring(model:GetAttribute("Board") or ""))
		self._connection = model.AttributeChanged:Connect(function(name: string)
			if name == "Board" then
				kind(tostring(model:GetAttribute("Board") or ""))
			elseif string.sub(name, 1, 3) == "Top" then
				entries(read(model))
			end
		end)
		self._stop = Plaque({
			Name = "BoardFace",
			Parent = model,
			CFrame = Markers.At(model, "Screen"),
			Size = Markers.Face(Markers.Part(model, "Screen"), Vector2.new(13.6, 8.4), 0.8),
			PixelsPerStud = 30,
			MaxDistance = 220,
			Render = function()
				return face(kind, entries)
			end,
		})
	end

	function SandboxBoard.Stop(self: Board)
		if self._connection then
			self._connection:Disconnect()
			self._connection = nil
		end
		if self._stop then
			self._stop()
			self._stop = nil
		end
	end

	return SandboxBoard
end
