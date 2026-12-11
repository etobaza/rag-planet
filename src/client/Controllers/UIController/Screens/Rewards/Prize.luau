--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local Progress = require(ReplicatedStorage.Config.Progress)
local Calendar = require(ReplicatedStorage.Progress.Calendar)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Unlocks = require(script.Parent.Parent.Parent.Unlocks)

export type Art = { Image: string, Offset: Vector2, Size: Vector2 }
export type Tone = "Kos" | "Event" | "Trial" | "Tool" | "Jackpot"
export type Extra = { Art: Art, Label: string, Text: string }
export type Prize = {
	Tone: Tone,
	Name: string,
	Tag: string,
	Text: string,
	Art: Art,
	Extras: { Extra },
}

local cell = 320
local columns = 3
local cells = { "Streak", "Title", "ToolCrate", "KosFew", "SkinEmerald", "SkinGold" }
local store = Images.Store
local eventArt: { [string]: string } = store.Event :: any
local toolArt: { [string]: string } = store.Tool :: any

local function whole(image: string): Art
	return table.freeze({ Image = image, Offset = Vector2.zero, Size = Vector2.zero })
end

local atlas: { [string]: Art } = {}
for index, name in cells do
	local slot = index - 1
	atlas[name] = table.freeze({
		Image = store.Rewards,
		Offset = Vector2.new(slot % columns * cell, slot // columns * cell),
		Size = Vector2.new(cell, cell),
	})
end

local coins = {
	{ Under = 50, Art = atlas.KosFew },
	{ Under = 150, Art = whole(store.Offer.Kos500) },
	{ Under = 500, Art = whole(store.Offer.Kos1500) },
	{ Under = math.huge, Art = whole(store.Offer.Kos4000) },
}
local skinArt: { [string]: Art } = { Gold = atlas.SkinGold }

local function never(_key: string): boolean
	return false
end
local nobody: Calendar.Owner = table.freeze({ Tool = never, Title = never, Skin = never, Unlimited = never })

local Prize = {
	Streak = atlas.Streak,
	Sheets = table.freeze({ store.Rewards }),
}

local function toolName(key: string): string
	local tool = Tools.ByKey[key]
	return if tool then tool.Name else key
end

local function coinArt(kos: number): Art
	for _, step in coins do
		if kos < step.Under then
			return step.Art
		end
	end
	return coins[#coins].Art
end

local function extras(reward: Progress.Reward, bonus: number): { Extra }
	local list: { Extra } = {}
	if reward.Title then
		table.insert(list, {
			Art = atlas.Title,
			Label = "TITLE",
			Text = `{Unlocks.Name("Title", reward.Title)} title`,
		})
	end
	if reward.Skin then
		table.insert(list, {
			Art = skinArt[reward.Skin] or atlas.SkinEmerald,
			Label = "SKIN",
			Text = `{Unlocks.Name("Skin", reward.Skin)} skin`,
		})
	end
	if bonus > 0 then
		table.insert(list, { Art = atlas.KosFew, Label = `{bonus} KOS`, Text = `{bonus} KOs` })
	end
	return list
end

local function describe(reward: Progress.Reward, jackpot: boolean): Prize
	local kos = reward.Kos or 0
	local tool = reward.Tool
	local tone: Tone = if jackpot then "Jackpot" else "Kos"
	if tool and reward.Trial then
		local minutes = reward.Trial // 60
		return {
			Tone = if jackpot then tone else "Trial",
			Name = toolName(tool),
			Tag = `{minutes} MIN`,
			Text = `{toolName(tool)} for {minutes} min`,
			Art = whole(store.Offer.TrialTool),
			Extras = extras(reward, kos),
		}
	elseif tool then
		return {
			Tone = if jackpot then tone else "Tool",
			Name = toolName(tool),
			Tag = "KEEP",
			Text = `{toolName(tool)} to keep`,
			Art = if toolArt[tool] then whole(toolArt[tool]) else atlas.ToolCrate,
			Extras = extras(reward, kos),
		}
	elseif reward.TrialAll then
		local minutes = reward.TrialAll // 60
		return {
			Tone = if jackpot then tone else "Trial",
			Name = "Every tool",
			Tag = `{minutes} MIN`,
			Text = `every tool for {minutes} min`,
			Art = whole(store.Offer.TrialAll),
			Extras = extras(reward, kos),
		}
	elseif reward.Event then
		local count = reward.Count or 1
		local name = Unlocks.Name("Event", reward.Event)
		return {
			Tone = if jackpot then tone else "Event",
			Name = name,
			Tag = if count > 1 then `x{count}` else "",
			Text = `{count} {name}`,
			Art = whole(eventArt[reward.Event] or store.Offer.FirstEvent),
			Extras = extras(reward, kos),
		}
	end
	return {
		Tone = tone,
		Name = `{kos} KOs`,
		Tag = "",
		Text = `{kos} KOs`,
		Art = coinArt(kos),
		Extras = extras(reward, 0),
	}
end

function Prize.Of(index: number, owner: Calendar.Owner): Prize
	local reward = Calendar.Resolve(Progress.Calendar[index], owner)
	return describe(reward, Calendar.Jackpot(index))
end

function Prize.Past(index: number): Prize
	local row = Progress.Calendar[index]
	local prize = describe(Calendar.Resolve(row, nobody), Calendar.Jackpot(index))
	if row.NextTool then
		prize.Name, prize.Art = "Tool unlock", atlas.ToolCrate
	elseif row.TrialBand then
		prize.Name = "Tool trial"
	end
	return prize
end

function Prize.Summary(prize: Prize, bonus: number): string
	local parts = { prize.Text }
	for _, extra in prize.Extras do
		table.insert(parts, extra.Text)
	end
	if bonus > 0 then
		table.insert(parts, `{bonus} streak KOs`)
	end
	return table.concat(parts, " + ")
end

return table.freeze(Prize)
