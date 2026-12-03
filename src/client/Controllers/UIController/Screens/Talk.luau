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

local Talk: Types.Screen = {
	Layer = "Hud",
	Order = 1,
	Render = function(context: Types.Context): GuiObject
		local ui = context.Controllers.UIController
		local sandbox = context.Controllers.SandboxController
		local npcs = context.Controllers.NpcController
		local kind = Vide.source("Orders")
		local draft = Vide.source("")
		local lists: { [string]: { list: { string }, kind: number } } = {
			Orders = { list = TalkParser.Orders, kind = TalkParser.Kinds.Order },
			Questions = { list = TalkParser.Questions, kind = TalkParser.Kinds.Question },
			Chat = { list = TalkParser.Socials, kind = TalkParser.Kinds.Social },
		}

		local gadgets = context.Controllers.GadgetController
		local talking = Vide.source(nil :: Model?)
		local follow: thread? = nil
		Vide.effect(function()
			if follow then
				task.cancel(follow)
				follow = nil
			end
			if context.IsOpen() then
				follow = task.spawn(function()
					talking(gadgets:GetTalkTarget() or npcs:LastHit())
					while true do
						task.wait(0.25)
						local pointed = gadgets:GetTalkTarget()
						if pointed and pointed ~= Vide.untrack(talking) then
							talking(pointed)
						end
					end
				end)
			end
		end)
		Vide.cleanup(function()
			if follow then
				task.cancel(follow)
			end
		end)
		local function target(): Model?
			return talking()
		end
		local function send(intent: TalkParser.Intent)
			local model = gadgets:GetTalkTarget() or Vide.untrack(target)
			if not model or not model.Parent then
				ui:Toast("Use the talk tool on a dummy first.", "Bad")
				return
			end
			talking(model)
			if not Requests.Talk(model, intent) then
				ui:Toast("Talking isn't ready yet.", "Bad")
			end
		end

		local pages: { any } = {}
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
					Tabs = { "Orders", "Questions", "Chat" },
					Icons = { Orders = "Orders", Questions = "Question", Chat = "Chat" },
					Selected = function()
						return kind()
					end,
					Select = function(name: string)
						kind(name)
					end,
					TabSize = UDim2.new(1 / 3, -4, 0, 46),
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
