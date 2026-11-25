--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Book = require(ReplicatedStorage.Progress.Book)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Packets = require(ReplicatedStorage.Packets)
local Progress = require(ReplicatedStorage.Config.Progress)
local Stickers = require(ReplicatedStorage.Config.Stickers)
local Boards = require(script.Parent.Boards)
local Rewards = require(script.Parent.Rewards)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Stunts = {}

local function count(context: Context, player: Player, kind: string, value: number): number
	local dataService = context.Services.DataService
	local counts = dataService:GetData(player).Stunts.Counts
	local total = (counts[kind] or 0) + value
	dataService:Set(player, { "Stunts", "Counts", kind }, total)
	return total
end

local function best(context: Context, player: Player, kind: string, value: number)
	local dataService = context.Services.DataService
	local bests = dataService:GetData(player).Stunts.Bests
	local next = Book.Insert(bests[kind] or {}, value, Progress.BestsKept)
	if next then
		dataService:Set(player, { "Stunts", "Bests", kind }, next)
	end
end

local function daily(context: Context, player: Player, kind: string, value: number)
	local dataService = context.Services.DataService
	local tests = dataService:GetData(player).Daily
	for tier, id in tests.Ids do
		local test = Daily.ById[id]
		if test and test.Stunt == kind and not tests.Claimed[tier] then
			local progress = Daily.Advance(test, tests.Progress[tier] or 0, value)
			dataService:Set(player, { "Daily", "Progress", tier } :: Types.Path, progress)
		end
	end
end

local function stickers(context: Context, player: Player, kind: string, value: number, total: number)
	local dataService = context.Services.DataService
	local book = dataService:GetData(player).Stunts
	local pages: { [number]: boolean } = {}
	for _, sticker in Book.Earned(kind, value, total, book.Stickers) do
		dataService:Set(player, { "Stunts", "Stickers", sticker.Id }, true)
		pages[sticker.Page] = true
	end
	for page in pages do
		if not book.Pages[page] and Book.PageDone(page, book.Stickers) then
			local entry = Stickers.Pages[page]
			dataService:Set(player, { "Stunts", "Pages", page } :: Types.Path, true)
			Rewards.Apply(context, player, { Kos = entry.Kos, Event = entry.Event, Count = 1 })
		end
	end
end

local function weekly(context: Context, player: Player, value: number)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	local session = context.Sessions[player]
	if session and value > data.Stunts.WeekFling then
		dataService:Set(player, { "Stunts", "WeekFling" }, value)
		session.FlingDue = true
	end
end

local function finish(
	context: Context,
	player: Player,
	stunt: Progress.Stunt,
	base: number,
	bonus: Book.Bonus
)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not data then
		return
	end
	local multiplier, flags = Book.Multiplier(bonus)
	local points = math.round(base * multiplier)
	if points <= 0 then
		return
	end
	dataService:Set(player, { "Stats", "Score" }, data.Stats.Score + points)
	Stunts.Apply(context, player, "Score", points, nil)
	if bonus.Alive or bonus.Conscious then
		Stunts.Apply(context, player, "Alive", 1, nil)
	end
	if (bonus.Witnesses or 0) > 0 then
		Stunts.Apply(context, player, "Crowd", bonus.Witnesses or 0, nil)
	end
	Packets.StuntScored:FireClient(player, Progress.StuntIndex[stunt.Name], points, flags)
end

local function score(
	context: Context,
	player: Player,
	stunt: Progress.Stunt,
	value: number,
	bonus: Book.Bonus?
)
	local base = value * stunt.Points
	if base <= 0 then
		return
	end
	local given: Book.Bonus = bonus or {}
	local model = given.Model
	if not model then
		finish(context, player, stunt, base, given)
		return
	end
	task.delay(Progress.ScoreDelaySeconds, function()
		local body = model.Parent and context.Services.NpcService:Body(model)
		local checked: Book.Bonus = {
			Witnesses = given.Witnesses,
			Late = given.Late,
			Alive = body ~= nil and body.Alive,
			Conscious = body ~= nil and body.Alive and body.Conscious,
		}
		if player.Parent then
			finish(context, player, stunt, base, checked)
		end
	end)
end

function Stunts.Apply(context: Context, player: Player, kind: string, value: number, bonus: Book.Bonus?)
	local stunt = Progress.StuntByName[kind]
	local data = context.Services.DataService:GetData(player)
	if not stunt or not data or type(value) ~= "number" or value ~= value or value <= 0 then
		return
	end
	value = math.min(value, Progress.MaxStuntValue)
	local total = if stunt.Mode == "Add" then count(context, player, kind, value) else value
	if stunt.Best then
		best(context, player, kind, value)
	end
	daily(context, player, kind, value)
	stickers(context, player, kind, value, total)
	if string.sub(kind, 1, 5) == "Fling" then
		weekly(context, player, value)
		Stunts.Apply(context, player, "Launch", value, nil)
	end
	if stunt.Points > 0 then
		score(context, player, stunt, value, bonus)
	end
end

function Stunts.Report(context: Context, player: Player, kind: string, value: number, bonus: Book.Bonus?)
	if not context.Sessions[player] then
		return
	end
	Stunts.Apply(context, player, kind, value, bonus)
	if string.sub(kind, 1, 5) == "Fling" then
		Boards.Server(player, value)
	end
	if kind == "Chain" or kind == "Bones" then
		context.Services.PlaygroundService:Record(player, kind, value)
	end
end

return Stunts
