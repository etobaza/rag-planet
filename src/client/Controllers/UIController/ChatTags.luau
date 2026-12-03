--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Theme = require(script.Parent.Theme)

local ChatTags = {}

local function tag(text: string, color: Color3): string
	return `<font color="#{color:ToHex()}">[{text}]</font> `
end

local function prefix(player: Player): string
	local text = ""
	local mask = player:GetAttribute("Passes")
	if Ladder.Perks(Ladder.Unmask(if type(mask) == "number" then mask else 0)).ChatTag then
		text ..= tag("VIP", Theme.Colors.Gold)
	end
	local title = player:GetAttribute("Title")
	if type(title) == "string" then
		text ..= tag(title, Theme.Colors.Positive)
	end
	return text
end

function ChatTags.Start(): () -> ()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		local player = if source then Players:GetPlayerByUserId(source.UserId) else nil
		local text = if player then prefix(player) else ""
		if text == "" then
			return nil
		end
		local properties = Instance.new("TextChatMessageProperties")
		properties.PrefixText = text .. message.PrefixText
		return properties
	end
	return function()
		TextChatService.OnIncomingMessage = nil :: any
	end
end

return table.freeze(ChatTags)
