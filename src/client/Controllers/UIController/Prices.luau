--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Store = require(ReplicatedStorage.Config.Store)
local Vide = require(ReplicatedStorage.Packages.Vide)

export type Kind = "Pass" | "Product"

local Prices = {}

local workers = 3
local retrySeconds = 20
local robux = utf8.char(0xE002)
local live = Vide.source({} :: { [string]: number })
local asked: { [string]: boolean } = {}
local queue: { { Kind: Kind, Key: string } } = {}
local running = 0
local fetched: { [string]: number } = {}
local flushing = false

local function listed(kind: Kind, key: string): number
	if kind == "Pass" then
		local pass = Store.PassByKey[key]
		return if pass then pass.Robux else 0
	end
	local product = Store.ProductByName[key]
	return if product then product.Robux else 0
end

local function fetch(kind: Kind, key: string): number?
	local ids: { [string]: number } = if kind == "Pass" then Store.Setup.Passes else Store.Setup.Products
	local id = ids[key] or 0
	if id <= 0 then
		return nil
	end
	local infoType = if kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
	local ok, info = pcall(function(): any
		return MarketplaceService:GetProductInfoAsync(id, infoType)
	end)
	local price = if ok and type(info) == "table" then info.PriceInRobux else nil
	return if type(price) == "number" and price > 0 then price else nil
end

local function flush()
	flushing = false
	local merged = table.clone(Vide.untrack(live))
	for id, price in fetched do
		merged[id] = price
	end
	table.clear(fetched)
	live(merged)
end

local function drain()
	running += 1
	while #queue > 0 do
		local entry = table.remove(queue, 1) :: { Kind: Kind, Key: string }
		local price = fetch(entry.Kind, entry.Key)
		if price then
			fetched[`{entry.Kind}.{entry.Key}`] = price
			if not flushing then
				flushing = true
				task.delay(0.2, flush)
			end
		else
			local id = `{entry.Kind}.{entry.Key}`
			task.delay(retrySeconds, function()
				asked[id] = nil
			end)
		end
	end
	running -= 1
end

function Prices.Load(kind: Kind, key: string)
	local id = `{kind}.{key}`
	if asked[id] then
		return
	end
	asked[id] = true
	table.insert(queue, { Kind = kind, Key = key })
	if running < workers then
		task.spawn(drain)
	end
end

function Prices.Listed(kind: Kind, key: string): number
	return listed(kind, key)
end

function Prices.Live(kind: Kind, key: string): number?
	return live()[`{kind}.{key}`]
end

function Prices.Get(kind: Kind, key: string): number
	return live()[`{kind}.{key}`] or listed(kind, key)
end

function Prices.Text(kind: Kind, key: string): string
	Prices.Load(kind, key)
	return `{robux}{Prices.Get(kind, key)}`
end

return Prices
