--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local TalkParser = require(ReplicatedStorage.Sandbox.Talk)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Button = require(script.Parent.Parent.Widgets.Button)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Tabs = require(script.Parent.Parent.Widgets.Tabs)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(74, 85, 104), Color3.fromRGB(57, 66, 79))

local function spaced(name: string): string
	return (name:gsub("(%l)(%u)", "%1 %2"))
end

type Chip = { Text: string, Kind: string, Name: string, Hurt: boolean? }

local chips: { Chip } = {
	{ Text = "Are you hurt?", Kind = "Question", Name = "AreYouOkay", Hurt = true },
	{ Text = "Who did this?", Kind = "Question", Name = "WhoHurt", Hurt = true },
	{ Text = "Hi!", Kind = "Social", Name = "Hello" },
	{ Text = "How are you?", Kind = "Question", Name = "HowAreYou" },
	{ Text = "Remember me?", Kind = "Question", Name = "Remember" },
	{ Text = "What did you see?", Kind = "Question", Name = "Saw" },
	{ Text = "Nice look!", Kind = "Social", Name = "Compliment" },
	{ Text = "You're useless", Kind = "Social", Name = "Insult" },
	{ Text = "Follow me", Kind = "Order", Name = "Follow" },
	{ Text = "Stay here", Kind = "Order", Name = "Stay" },
	{ Text = "Go away", Kind = "Order", Name = "GetOut" },
	{ Text = "Calm down", Kind = "Social", Name = "Calm" },
	{ Text = "Thanks!", Kind = "Social", Name = "Thanks" },
	{ Text = "Sorry", Kind = "Social", Name = "Sorry" },
}

local codes: { [string]: { [string]: number } } = {
	Order = TalkParser.Order,
	Social = TalkParser.Social,
	Question = TalkParser.Question,
}

local Talk: Types.Screen = {
	Layer = "Hud",
	Order = 1,
	Render = function(context: Types.Context): GuiObject
		local ui = context.Controllers.UIController
		local sandbox = context.Controllers.SandboxController
		local npcs = context.Controllers.NpcController
		local talker = context.Controllers.TalkController
		local kind = Vide.source("Quick")
		local draft = Vide.source("")
		local hurt = Vide.source(false)
		local lists: { [string]: { list: { string }, kind: number } } = {
			Orders = { list = TalkParser.Orders, kind = TalkParser.Kinds.Order },
			Questions = { list = TalkParser.Questions, kind = TalkParser.Kinds.Question },
			Chat = { list = TalkParser.Socials, kind = TalkParser.Kinds.Social },
		}

		local function target(): Model?
			return talker:GetTarget()
		end
		local watch: thread? = nil
		Vide.effect(function()
			if watch then
				task.cancel(watch)
				watch = nil
			end
			if context.IsOpen() then
				watch = task.spawn(function()
					while true do
						local model = Vide.untrack(target)
						local pain = model and model:GetAttribute("Pain")
						hurt(type(pain) == "number" and pain > 0)
						task.wait(0.25)
					end
				end)
			end
		end)
		Vide.cleanup(function()
			if watch then
				task.cancel(watch)
			end
		end)
		local function send(intent: TalkParser.Intent)
			local model = Vide.untrack(target)
			if not model or not model.Parent then
				ui:Toast("Walk up to a dummy to talk.", "Bad")
				return
			end
			Requests.Talk(model, intent)
		end

		local quick: { any } = {
			create("UIGridLayout")({
				CellSize = UDim2.new(0.5, -4, 0, 48),
				CellPadding = UDim2.fromOffset(6, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("UIPadding")({ PaddingRight = UDim.new(0, 8) }),
		}
		for index, chip in chips do
			local code = codes[chip.Kind][chip.Name]
			table.insert(
				quick,
				Button({
					Name = chip.Name,
					Text = chip.Text,
					Style = if chip.Hurt then "Primary" else "Secondary",
					TextSize = Theme.TextSize.Caption,
					LayoutOrder = index,
					Visible = if chip.Hurt then hurt else nil,
					Activated = function()
						send({
							Kind = TalkParser.Kinds[chip.Kind],
							Code = code,
							Words = 2,
							Polite = false,
							Group = false,
							Rude = false,
						})
					end,
				})
			)
		end

		local pages: { any } = {
			create("ScrollingFrame")({
				Name = "Quick",
				Position = UDim2.fromOffset(0, 54),
				Size = UDim2.new(1, 0, 1, -54 - 58),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 6,
				ScrollBarImageTransparency = 0.45,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				Visible = function()
					return kind() == "Quick"
				end,
				[1] = quick,
			}),
		}
		for name, entry in lists do
			local buttons: { any } = {
				create("UIGridLayout")({
					CellSize = UDim2.new(0.5, -4, 0, 48),
					CellPadding = UDim2.fromOffset(6, 6),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				create("UIPadding")({ PaddingRight = UDim.new(0, 8) }),
			}
			for code, phrase in entry.list do
				table.insert(
					buttons,
					Button({
						Name = phrase,
						Text = spaced(phrase),
						Style = "Secondary",
						TextSize = Theme.TextSize.Caption,
						LayoutOrder = code,
						Activated = function()
							send({
								Kind = entry.kind,
								Code = code,
								Words = 2,
								Polite = false,
								Group = false,
								Rude = false,
							})
						end,
					})
				)
			end
			table.insert(
				pages,
				create("ScrollingFrame")({
					Name = name,
					Position = UDim2.fromOffset(0, 54),
					Size = UDim2.new(1, 0, 1, -54 - 58),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageTransparency = 0.45,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					Visible = function()
						return kind() == name
					end,
					[1] = buttons,
				})
			)
		end

		local box = create("TextBox")({
			Name = "Say",
			Size = UDim2.new(1, -112, 1, 0),
			BackgroundColor3 = Theme.Colors.Background,
			BackgroundTransparency = Theme.Transparency.Card,
			BorderSizePixel = 0,
			ClearTextOnFocus = false,
			PlaceholderText = "Type to a dummy...",
			PlaceholderColor3 = Theme.Colors.TextMuted,
			Text = draft,
			TextSize = Theme.TextSize.Body,
			FontFace = Theme.Fonts.Bold,
			TextColor3 = Theme.Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Focused = function()
				sandbox:SetBlocked(true)
			end,
			FocusLost = function(enter: boolean)
				sandbox:SetBlocked(false)
				if enter then
					local text = Vide.untrack(draft)
					if text ~= "" then
						send(TalkParser.Parse(text:sub(1, TalkParser.MaxLength)))
						draft("")
					end
				end
			end,
			[1] = {
				Vide.changed("Text", draft),
				create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
				create("UIPadding")({ PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
			},
		})

		return Modal({
			Context = context,
			Title = function()
				local name = npcs:DisplayName(target())
				return if name then `Talk to {name}` else "Talk"
			end,
			Icon = "Talk",
			Tint = tint,
			Size = Vector2.new(440, 400),
			Docked = true,
			Children = {
				Tabs({
					Tabs = { "Quick", "Orders", "Questions", "Chat" },
					Icons = { Quick = "Talk", Orders = "Orders", Questions = "Question", Chat = "Chat" },
					Selected = function()
						return kind()
					end,
					Select = function(name: string)
						kind(name)
					end,
					TabSize = UDim2.new(1 / 4, -4, 0, 46),
				}),
				pages,
				create("Frame")({
					Name = "Compose",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, 50),
					BackgroundTransparency = 1,
					[1] = {
						box,
						Button({
							Name = "Send",
							Text = "Say",
							AnchorPoint = Vector2.new(1, 0),
							Position = UDim2.fromScale(1, 0),
							Size = UDim2.new(0, 104, 1, 0),
							TextSize = Theme.TextSize.Caption,
							Activated = function()
								local text = Vide.untrack(draft)
								if text ~= "" then
									send(TalkParser.Parse(text:sub(1, TalkParser.MaxLength)))
									draft("")
								end
							end,
						}),
					},
				}),
			},
		})
	end,
}

return Talk
