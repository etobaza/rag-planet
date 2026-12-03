--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Packets = require(ReplicatedStorage.Packets)
local Progress = require(ReplicatedStorage.Config.Progress)
local Store = require(ReplicatedStorage.Config.Store)
local Loadout = require(script.Parent.Loadout)
local Passes = require(script.Parent.Passes)
local Rewards = require(script.Parent.Rewards)
local Session = require(script.Parent.Session)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Shop = {}

local swapPerRobux = 10
local keptGifts = 100

local function trialTool(context: Context, player: Player): string?
	local session = context.Sessions[player]
	local picked = session and session.TrialPick
	if picked and not Loadout.Permanent(context, player, picked) then
		return picked
	end
	return Ladder.Strongest({ 1, math.huge }, function(key: string): boolean
		return Loadout.Permanent(context, player, key)
	end)
end

local function grantPass(context: Context, player: Player, product: Store.Product)
	local pass = product.Pass :: string
	local session = context.Sessions[player]
	if session and session.Passes[pass] then
		Rewards.AddKos(context, player, product.Robux * swapPerRobux)
		return
	end
	context.Services.DataService:Set(player, { "Gifting", "Passes", pass }, true)
	Passes.Apply(context, player)
end

local function grantTools(context: Context, player: Player, product: Store.Product)
	if product.Tool and Loadout.Permanent(context, player, product.Tool) then
		Rewards.AddKos(context, player, product.Robux * swapPerRobux)
	elseif product.Tool then
		Rewards.Unlock(context, player, product.Tool)
	end
	if product.Tools then
		for _, key in product.Tools do
			Rewards.Unlock(context, player, key)
		end
	end
end

local function grantCharges(context: Context, player: Player, product: Store.Product)
	if product.Event then
		Rewards.Charge(context, player, product.Event, product.Count or 1)
	end
	if product.Charges then
		for event, count in product.Charges do
			Rewards.Charge(context, player, event, count)
		end
	end
	if product.AllEvents then
		for _, event in Progress.Events do
			Rewards.Charge(context, player, event.Key, 1)
		end
	end
	if product.Any then
		Rewards.Apply(context, player, { Any = product.Any })
	end
end

function Shop.Apply(context: Context, player: Player, product: Store.Product)
	grantTools(context, player, product)
	grantCharges(context, player, product)
	if product.Trial then
		Session.Trial(context, player, trialTool(context, player), product.Trial)
	end
	if product.TrialAll then
		Session.Trial(context, player, nil, product.TrialAll)
	end
	if product.Pass then
		grantPass(context, player, product)
	end
	if product.Kos then
		Rewards.AddKos(context, player, product.Kos)
	end
end

local function target(context: Context, player: Player): Player?
	local session = context.Sessions[player]
	if not session or session.GiftTo == 0 or os.clock() - session.GiftAt > Progress.GiftSeconds then
		return nil
	end
	local receiver = Players:GetPlayerByUserId(session.GiftTo)
	return if receiver and receiver ~= player then receiver else nil
end

local function prune(received: { [string]: number }): { string }
	local ids = {}
	for id in received do
		table.insert(ids, id)
	end
	if #ids <= keptGifts then
		return {}
	end
	table.sort(ids, function(a, b)
		return received[a] < received[b]
	end)
	return table.move(ids, 1, #ids - keptGifts, 1, {})
end

local function confirm(context: Context, sender: Player, receiver: Player, id: string)
	local dataService = context.Services.DataService
	local saved = dataService:WaitForSave(receiver, function(snapshot: any): boolean
		return type(snapshot.Gifting) == "table" and snapshot.Gifting.In[id] ~= nil
	end)
	if saved and dataService:GetData(sender) then
		dataService:Set(sender, { "Gifting", "Out", id }, nil)
		dataService:RequestSave(sender)
	end
end

function Shop.Deliver(context: Context, sender: Player)
	local dataService = context.Services.DataService
	local data = dataService:GetData(sender)
	if not data then
		return
	end
	local outbox: { [string]: { To: number, Item: string } } = table.clone(data.Gifting.Out)
	for id, gift in outbox do
		local receiver = Players:GetPlayerByUserId(gift.To)
		local received = receiver and dataService:GetData(receiver)
		local product = Store.ProductByName[gift.Item]
		if receiver and received and product then
			if received.Gifting.In[id] == nil then
				Shop.Apply(context, receiver, product)
				dataService:Set(receiver, { "Gifting", "In", id }, os.time())
				for _, old in prune(received.Gifting.In) do
					dataService:Set(receiver, { "Gifting", "In", old }, nil)
				end
				Packets.GiftNotice:FireClient(receiver, sender.UserId, gift.Item)
			end
			task.spawn(confirm, context, sender, receiver, id)
		end
	end
end

function Shop.Arrived(context: Context, player: Player)
	Shop.Deliver(context, player)
	for _, other in Players:GetPlayers() do
		local data = other ~= player and context.Services.DataService:GetData(other)
		if data and next(data.Gifting.Out) then
			for _, gift in data.Gifting.Out do
				if gift.To == player.UserId then
					Shop.Deliver(context, other)
					break
				end
			end
		end
	end
end

local function offerOpen(data: any, product: Store.Product): boolean
	local now = os.time()
	if product.Offer == "Starter" then
		return now <= data.Offers.StarterEnds
	elseif product.Offer == "Comeback" then
		return now <= data.Offers.ComebackUntil
	end
	return true
end

function Shop.Grant(context: Context, player: Player, name: string): boolean
	local product = Store.ProductByName[name]
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not product or not data or not context.Sessions[player] then
		return false
	end
	local receiver = if product.Giftable then target(context, player) else nil
	if receiver then
		dataService:Set(player, { "Gifting", "Out", HttpService:GenerateGUID(false) }, {
			To = receiver.UserId,
			Item = name,
		})
		context.Sessions[player].GiftTo = 0
		task.defer(Shop.Deliver, context, player)
		return true
	end
	if product.Once and (data.Offers.Once[name] or not offerOpen(data, product)) then
		Rewards.AddKos(context, player, product.Robux * swapPerRobux)
		return true
	end
	Shop.Apply(context, player, product)
	if product.Once then
		dataService:Set(player, { "Offers", "Once", name }, true)
	end
	return true
end

function Shop.Offers(context: Context, player: Player)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not data then
		return
	end
	local now = os.time()
	if data.Stats.FirstJoin == 0 then
		dataService:Set(player, { "Stats", "FirstJoin" }, now)
		dataService:Set(player, { "Offers", "StarterEnds" }, now + Progress.StarterOfferSeconds)
	end
	local away = now - data.LastSeenAt
	if data.LastSeenAt > 0 and away >= Progress.ComebackAfterSeconds and not data.Offers.Once.WelcomeBack then
		dataService:Set(player, { "Offers", "ComebackUntil" }, now + Progress.ComebackOfferSeconds)
	end
end

return Shop
