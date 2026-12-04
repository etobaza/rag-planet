--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Progress = require(ReplicatedStorage.Config.Progress)
local Theme = require(script.Parent.Parent.Controllers.UIController.Theme)
local Label = require(script.Parent.Parent.Controllers.UIController.Widgets.Label)
local BoardFeed = require(script.Parent.BoardFeed)
local Markers = require(script.Parent.Markers)

type Row = BoardFeed.Row
type Observer = { Disconnect: (self: any) -> () }
type Board = {
	Instance: Instance,
	_stop: (() -> ())?,
	_anchor: BasePart?,
	_observer: Observer?,
}
type Standing = { Rank: number?, Text: string, Value: number }
type Line = {
	Name: string,
	Entry: () -> Row?,
	Rank: () -> number?,
	RankText: () -> string,
	Mine: () -> boolean,
	Position: UDim2 | () -> UDim2,
	Width: number,
}

local create = Vide.create
local player = Players.LocalPlayer

local pixels = 48
local margin = 0.2
local fallback = Vector2.new(10, 15.5)
local padding = Theme.Spacing.Medium
local headerHeight = 84
local rowHeight = 64
local gap = 6
local step = rowHeight + gap
local bar = 6
local rankWidth = 48
local chipSize = 42
local avatarSize = 44
local valueWidth = 130
local inner = 10
local maxDistance = 140
local podium = { Theme.Colors.Gold, Color3.fromRGB(196, 205, 216), Color3.fromRGB(205, 128, 72) }
local world: { [string]: { string } } = Progress.Boards.World
local titles: { [string]: string } = {
	Kos = "Knockouts",
	Score = "Stunt points",
	Chain = "Chain record",
	Bones = "Bones broken",
}
local tints: { [string]: ColorSequence } = {
	Kos = ColorSequence.new(Color3.fromRGB(176, 52, 44), Color3.fromRGB(140, 40, 34)),
	Score = ColorSequence.new(Color3.fromRGB(92, 47, 163), Color3.fromRGB(71, 35, 128)),
	Chain = ColorSequence.new(Color3.fromRGB(17, 117, 122), Color3.fromRGB(12, 90, 94)),
	Bones = ColorSequence.new(Color3.fromRGB(181, 88, 30), Color3.fromRGB(146, 69, 23)),
}

local function amount(value: any): number
	local first = if type(value) == "table" then value[1] else value
	return if type(first) == "number" then first else 0
end

local function group(value: number): string
	local digits = string.reverse(tostring(math.floor(value)))
	local spaced = string.reverse((string.gsub(digits, "(%d%d%d)", "%1,")))
	return (string.gsub(spaced, "^,", ""))
end

local function standing(current: { Row }?, best: number): Standing
	local rows: { Row } = current or {}
	local value = best
	for _, row in rows do
		if row.UserId == player.UserId then
			value = math.max(value, row.Value)
			break
		end
	end
	if value <= 0 then
		return { Rank = nil, Text = "—", Value = 0 }
	end
	local rank = 1
	for _, row in rows do
		if row.UserId ~= player.UserId and row.Value > value then
			rank += 1
		end
	end
	if rank > Progress.Boards.WorldSize then
		return { Rank = nil, Text = `{Progress.Boards.WorldSize}+`, Value = value }
	end
	return { Rank = rank, Text = tostring(rank), Value = value }
end

local function shade(color: Color3): ColorSequence
	return ColorSequence.new(color, color:Lerp(Theme.Colors.Outline, 0.18))
end

local function rank(text: () -> string, tone: () -> Color3?): GuiObject
	return create("Frame")({
		Name = "Rank",
		Size = UDim2.fromOffset(rankWidth, rowHeight),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		[1] = {
			create("Frame")({
				Name = "Chip",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(chipSize, chipSize),
				BackgroundColor3 = Theme.Colors.Text,
				BorderSizePixel = 0,
				Visible = function()
					return tone() ~= nil
				end,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					create("UIGradient")({
						Rotation = 90,
						Color = function()
							return shade(tone() or Theme.Colors.Surface)
						end,
					}),
				},
			}),
			Label({
				Name = "Number",
				Text = text,
				Size = UDim2.fromScale(1, 1),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = function()
					return if #text() > 3 then Theme.TextSize.Body else Theme.TextSize.Heading
				end,
				Font = Theme.Fonts.Heavy,
				Color = function()
					return if tone() then Theme.Colors.SelectedText else Theme.Colors.TextMuted
				end,
				XAlignment = Enum.TextXAlignment.Center,
				YAlignment = Enum.TextYAlignment.Center,
				Wrapped = false,
			}),
		},
	})
end

local function avatar(entry: () -> Row?, tone: () -> Color3?): GuiObject
	return create("ImageLabel")({
		Name = "Avatar",
		Size = UDim2.fromOffset(avatarSize, avatarSize),
		BackgroundColor3 = Theme.Colors.Surface,
		BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Crop,
		Image = function()
			local row = entry()
			return if row and row.UserId > 0
				then `rbxthumb://type=AvatarHeadShot&id={row.UserId}&w=150&h=150`
				else ""
		end,
		LayoutOrder = 2,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
			create("UIStroke")({
				Color = function()
					return tone() or Theme.Colors.Border
				end,
				Thickness = 2,
				Enabled = function()
					return tone() ~= nil
				end,
			}),
		},
	})
end

local function line(props: Line): GuiObject
	local function tone(): Color3?
		local place = props.Rank()
		return if place then podium[place] else nil
	end
	local nameWidth = props.Width - inner * 2 - rankWidth - avatarSize - valueWidth - inner * 3
	return create("Frame")({
		Name = props.Name,
		Size = UDim2.fromOffset(props.Width, rowHeight),
		Position = props.Position,
		Visible = function()
			return props.Entry() ~= nil
		end,
		BackgroundColor3 = function()
			local color = tone()
			return if props.Mine()
				then Theme.Colors.Accent
				elseif color then color:Lerp(Theme.Colors.Background, 0.8)
				else Theme.Colors.Background
		end,
		BackgroundTransparency = function()
			return if props.Mine()
				then 0
				elseif tone() then Theme.Transparency.Tile
				else Theme.Transparency.Card
		end,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, inner),
				PaddingRight = UDim.new(0, inner),
			}),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, inner),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			rank(props.RankText, tone),
			avatar(props.Entry, tone),
			Label({
				Name = "Player",
				Text = function()
					local row = props.Entry()
					return if row and row.Name ~= "" then row.Name else "Player"
				end,
				Size = UDim2.fromOffset(nameWidth, rowHeight),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Heading,
				Font = Theme.Fonts.Bold,
				Color = function()
					return if props.Mine() or tone() then Theme.Colors.Text else Theme.Colors.TextSoft
				end,
				YAlignment = Enum.TextYAlignment.Center,
				Wrapped = false,
				LayoutOrder = 3,
			}),
			Label({
				Name = "Value",
				Text = function()
					local row = props.Entry()
					return if row and row.Value > 0 then group(row.Value) else "—"
				end,
				Size = UDim2.fromOffset(valueWidth, rowHeight),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Heading,
				Font = Theme.Fonts.Heavy,
				Color = function()
					local color = tone()
					return if color and not props.Mine() then color else Theme.Colors.Text
				end,
				XAlignment = Enum.TextXAlignment.Right,
				YAlignment = Enum.TextYAlignment.Center,
				Wrapped = false,
				LayoutOrder = 4,
			}),
		},
	})
end

local function header(kind: string): GuiObject
	local tint = tints[kind] or Theme.Gradients.Secondary
	local top = tint.Keypoints[1].Value
	local bottom = tint.Keypoints[#tint.Keypoints].Value
	return create("Frame")({
		Name = "Header",
		Size = UDim2.new(1, 0, 0, headerHeight),
		BackgroundColor3 = Theme.Colors.Text,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
			create("UIGradient")({ Color = tint, Rotation = 90 }),
			create("Frame")({
				Name = "Square",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, Theme.Radius.Large),
				BackgroundColor3 = Theme.Colors.Text,
				BorderSizePixel = 0,
				[1] = create("UIGradient")({
					Rotation = 90,
					Color = ColorSequence.new(
						top:Lerp(bottom, 1 - Theme.Radius.Large / headerHeight),
						bottom
					),
				}),
			}),
			Label({
				Name = "Title",
				Text = string.upper(titles[kind] or kind),
				Position = UDim2.fromOffset(Theme.Spacing.Large, 0),
				Size = UDim2.new(1, -Theme.Spacing.Large * 2, 1, 0),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Display,
				Font = Theme.Fonts.Heavy,
				YAlignment = Enum.TextYAlignment.Center,
				Wrapped = false,
			}),
		},
	})
end

local function list(rows: () -> { Row }?, width: number, height: number): GuiObject
	local slots = math.ceil(height / step) + 2
	local first = Vide.source(1)
	local function count(): number
		local current = rows()
		return if current then #current else 0
	end
	local function start(): number
		return math.clamp(first(), 1, math.max(1, count() - slots + 1))
	end
	local lines: { GuiObject } = {}
	for slot = 1, slots do
		local at = Vide.derive(function(): number
			local base = start()
			return base + (slot - base) % slots
		end)
		local entry = Vide.derive(function(): Row?
			local current = rows()
			return if current then current[at()] else nil
		end)
		table.insert(
			lines,
			line({
				Name = `Row{slot}`,
				Entry = entry,
				Rank = at,
				RankText = function()
					return tostring(at())
				end,
				Mine = function()
					local row = entry()
					return row ~= nil and row.UserId == player.UserId
				end,
				Position = function()
					return UDim2.fromOffset(0, (at() - 1) * step)
				end,
				Width = width - bar - gap,
			})
		)
	end
	return create("ScrollingFrame")({
		Name = "List",
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ScrollBarThickness = bar,
		ScrollBarImageColor3 = Theme.Colors.TextMuted,
		ScrollBarImageTransparency = 0.35,
		CanvasSize = function()
			return UDim2.fromOffset(0, math.max(0, count() * step - gap))
		end,
		LayoutOrder = 1,
		[1] = {
			Vide.changed("CanvasPosition", function(position: Vector2)
				local index = math.max(0, math.floor(position.Y / step)) + 1
				if index ~= first() then
					first(index)
				end
			end) :: any,
			Label({
				Name = "Status",
				Text = function()
					return if rows() == nil then "LOADING…" else "NO RECORDS YET"
				end,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 40),
				TextSize = Theme.TextSize.Heading,
				Font = Theme.Fonts.Heavy,
				Color = Theme.Colors.TextMuted,
				XAlignment = Enum.TextXAlignment.Center,
				Visible = function()
					return count() == 0
				end,
			}) :: any,
			lines :: any,
		},
	})
end

local function dock(rows: () -> { Row }?, best: () -> number, width: number): GuiObject
	local stand = Vide.derive(function(): Standing
		return standing(rows(), best())
	end)
	return create("Frame")({
		Name = "Dock",
		Size = UDim2.fromOffset(width, rowHeight),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		[1] = line({
			Name = "You",
			Entry = function()
				return { UserId = player.UserId, Name = player.Name, Value = stand().Value }
			end,
			Rank = function()
				return stand().Rank
			end,
			RankText = function()
				return stand().Text
			end,
			Mine = function()
				return true
			end,
			Position = UDim2.new(),
			Width = width - bar - gap,
		}),
	})
end

local function face(kind: string, rows: () -> { Row }?, best: () -> number, canvas: Vector2): GuiObject
	local width = canvas.X - padding * 2
	local listHeight = canvas.Y - headerHeight - padding * 2 - rowHeight - gap
	return create("Frame")({
		Name = "Board",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Window,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
			create("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Theme.Colors.Border,
				Thickness = 1,
			}),
			header(kind),
			create("Frame")({
				Name = "Body",
				Position = UDim2.fromOffset(0, headerHeight),
				Size = UDim2.new(1, 0, 1, -headerHeight),
				BackgroundTransparency = 1,
				[1] = {
					create("UIPadding")({
						PaddingTop = UDim.new(0, padding),
						PaddingBottom = UDim.new(0, padding),
						PaddingLeft = UDim.new(0, padding),
						PaddingRight = UDim.new(0, padding),
					}),
					create("UIListLayout")({
						Padding = UDim.new(0, gap),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					list(rows, width, listHeight),
					dock(rows, best, width),
				},
			}),
		},
	})
end

return function(controllers: { [string]: any })
	local SandboxBoard = Component.new({ Tag = "SandboxBoard" }) :: any

	function SandboxBoard.Start(self: Board)
		local model = self.Instance
		local kind = model:GetAttribute("Board")
		local path = if type(kind) == "string" then world[kind] else nil
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		if not model:IsA("Model") or type(kind) ~= "string" or not path or not playerGui then
			return
		end
		local size = Markers.Face(Markers.Part(model, "Screen"), fallback, margin)
		local anchor = create("Part")({
			Name = "BoardFace",
			Size = Vector3.new(size.X, size.Y, 0.05),
			CFrame = Markers.At(model, "Screen"),
			Anchored = true,
			CanCollide = false,
			CanQuery = true,
			CanTouch = false,
			CastShadow = false,
			Transparency = 1,
			Parent = model,
		}) :: Part
		local best = Vide.source(0)
		local data = controllers.DataController
		if data then
			self._observer = data:Observe(table.clone(path), function(value: any)
				best(amount(value))
			end)
		end
		self._anchor = anchor
		self._stop = Vide.mount(function()
			local rows = BoardFeed.Rows(kind)
			return create("SurfaceGui")({
				Name = `Board{kind}`,
				Adornee = anchor,
				Face = Enum.NormalId.Front,
				SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
				PixelsPerStud = pixels,
				LightInfluence = 0,
				MaxDistance = maxDistance,
				AlwaysOnTop = false,
				ClipsDescendants = true,
				ResetOnSpawn = false,
				Active = true,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				[1] = face(kind, rows, best, size * pixels),
			})
		end, playerGui)
	end

	function SandboxBoard.Stop(self: Board)
		if self._observer then
			self._observer:Disconnect()
			self._observer = nil
		end
		if self._stop then
			self._stop()
			self._stop = nil
		end
		if self._anchor then
			self._anchor:Destroy()
			self._anchor = nil
		end
	end

	return SandboxBoard
end
