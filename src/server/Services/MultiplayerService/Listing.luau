--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Code = require(ReplicatedStorage.Multiplayer.Code)
local Directory = require(ReplicatedStorage.Multiplayer.Directory)
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Types = require(script.Parent.Types)

local Listing = {}

function Listing.Publish(server: Types.Server, entry: Directory.Record): Types.Published
	local taken = false
	local ok, problem = pcall(function()
		server.Map:UpdateAsync(entry.Code, function(old: any)
			local current = Directory.Record(old)
			taken = current ~= nil and not Code.SameId(current.Id, entry.Id)
			if taken then
				return nil, nil
			end
			return entry, Directory.SortKey(entry)
		end, Multiplayer.ExpirySeconds)
	end)
	if not ok then
		warn(`[MultiplayerService] Could not list this server: {problem}`)
		return "Failed"
	end
	return if taken then "Taken" else "Listed"
end

function Listing.Remove(server: Types.Server, code: string)
	local ok, problem = pcall(function()
		server.Map:RemoveAsync(code)
	end)
	if not ok then
		warn(`[MultiplayerService] Could not unlist this server: {problem}`)
	end
end

local function fetch(server: Types.Server): { Directory.Record }?
	local ok, items = pcall(function()
		return server.Map:GetRangeAsync(Enum.SortDirection.Descending, Multiplayer.ListRows)
	end)
	if not ok then
		warn(`[MultiplayerService] Could not read the game list: {items}`)
		return nil
	end
	local records: { Directory.Record } = {}
	for _, item in items do
		local record = Directory.Record(item.value)
		if record and record.Code == item.key then
			table.insert(records, record)
		end
	end
	return records
end

function Listing.Range(server: Types.Server): { Directory.Record }?
	local cache = server.Cache
	if cache.Records and os.clock() - cache.At < Multiplayer.ListSeconds then
		return cache.Records
	end
	local waiting = cache.Waiting
	if waiting then
		table.insert(waiting, coroutine.running())
		return coroutine.yield()
	end
	local queue: { thread } = {}
	cache.Waiting = queue
	local records = fetch(server)
	if records then
		cache.Records, cache.At = records, os.clock()
	end
	cache.Waiting = nil
	for _, thread in queue do
		task.spawn(thread, records)
	end
	return records
end

function Listing.Find(server: Types.Server, code: string): (boolean, Directory.Record?)
	local ok, value = pcall(function()
		return server.Map:GetAsync(code)
	end)
	if not ok then
		warn(`[MultiplayerService] Could not look up a game: {value}`)
		return false, nil
	end
	local record = Directory.Record(value)
	return true, if record and record.Code == code then record else nil
end

function Listing.FindAll(server: Types.Server, codes: { string }): { Directory.Record }
	local found: { Directory.Record } = {}
	local pending = #codes
	local caller = coroutine.running()
	local waiting = false
	for _, code in codes do
		task.spawn(function()
			local _, record = Listing.Find(server, code)
			if record then
				table.insert(found, record)
			end
			pending -= 1
			if pending == 0 and waiting then
				task.spawn(caller)
			end
		end)
	end
	if pending > 0 then
		waiting = true
		coroutine.yield()
	end
	return found
end

return Listing
