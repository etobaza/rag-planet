--!strict

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local UserService = game:GetService("UserService")
local ReplicaServer = require(ServerScriptService.ServerPackages.ReplicaServer)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Progress = require(ReplicatedStorage.Config.Progress)
local Types = require(script.Parent.Types)

type Context = Types.Context
export type Row = { UserId: number, Name: string, Value: number }
type Entry = { Id: number, Value: number }

local Boards = {}

local config = Progress.Boards
local world: { [string]: { string } } = config.World
local suffix = if RunService:IsStudio() then "_Studio" else ""
local lookupBatch = 200
local nameLimit = 2000
local stores: { [string]: OrderedDataStore } = {}
local names: { [number]: string } = {}
local feeds: { [string]: boolean } = {}
local boards: { string } = {}
local replica: any = nil
local refreshing = false
local token: any = nil

for _, board in config.Names do
	table.insert(boards, board)
end
for board, path in world do
	if not table.find(boards, board) then
		table.insert(boards, board)
	end
	if path[2] == "Bests" then
		feeds[path[3]] = true
	end
end

local function storeName(board: string): string
	if board == "FlingWeek" then
		return `Board_FlingWeek_{Daily.Week(os.time())}{suffix}`
	end
	return `Board_{board}{suffix}`
end

local function store(board: string): OrderedDataStore?
	local name = storeName(board)
	local cached = stores[name]
	if cached then
		return cached
	end
	local ok, result = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, name)
	if not ok then
		return nil
	end
	stores[name] = result
	return result
end

local function budget(kind: Enum.DataStoreRequestType): boolean
	return DataStoreService:GetRequestBudgetForRequestType(kind) > config.Reserve
end

function Boards.Start()
	token = token or ReplicaServer.Token("Boards")
	local data: { [string]: any } = { Server = { UserId = 0, Name = "", Value = 0 } }
	for _, board in boards do
		data[board] = {}
	end
	replica = ReplicaServer.New({ Token = token, Data = data })
	replica:Replicate()
end

function Boards.Stop()
	if replica then
		replica:Destroy()
		replica = nil
	end
end

function Boards.Data(): { [string]: any }
	return if replica then replica.Data else {}
end

function Boards.Feeds(stunt: string): boolean
	return feeds[stunt] == true
end

local function values(session: Types.Session, data: any, fling: boolean): { [string]: number }
	local result: { [string]: number } = { Time = data.Stats.PlaySeconds, Kos = data.Kos }
	if session.Perks.VipBoards then
		result.VipTime, result.VipKos = data.Stats.PlaySeconds, data.Kos
	end
	if fling then
		result.FlingWeek = data.Stunts.WeekFling
	end
	for board, path in world do
		local value: any = data
		for _, key in path do
			value = if type(value) == "table" then value[key] else nil
		end
		if type(value) == "table" then
			value = value[1]
		end
		result[board] = if type(value) == "number" then value else 0
	end
	return result
end

local function write(session: Types.Session, player: Player, scores: { [string]: number }, final: boolean)
	for board, raw in scores do
		local value = math.floor(raw)
		local target = store(board)
		if value > 0 and session.Pushed[board] ~= value and target then
			if not budget(Enum.DataStoreRequestType.SetIncrementSortedAsync) then
				return
			end
			local ok = pcall(target.SetAsync, target, tostring(player.UserId), value)
			if ok and not final then
				session.Pushed[board] = value
			end
		end
	end
end

function Boards.Push(context: Context, player: Player, fling: boolean)
	local session = context.Sessions[player]
	local data = context.Services.DataService:GetData(player)
	if not session or not data then
		return
	end
	names[player.UserId] = player.Name
	write(session, player, values(session, data, fling), false)
end

function Boards.Final(context: Context, player: Player, data: any)
	local session = context.Sessions[player]
	if not session then
		return
	end
	local snapshot =
		{ Stats = { PlaySeconds = data.Stats.PlaySeconds }, Kos = data.Kos, Stunts = data.Stunts }
	task.spawn(write, session, player, values(session, snapshot, session.FlingDue), true)
end

local function resolve(ids: { number }): { [number]: boolean }
	local missing: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, id in ids do
		if id > 0 and names[id] == nil and not seen[id] then
			seen[id] = true
			table.insert(missing, id)
		end
	end
	local gone: { [number]: boolean } = {}
	for first = 1, #missing, lookupBatch do
		local batch = table.move(missing, first, math.min(first + lookupBatch - 1, #missing), 1, {})
		local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, batch)
		if ok then
			for _, id in batch do
				gone[id] = true
			end
			for _, info in infos do
				names[info.Id] = info.Username
				gone[info.Id] = nil
			end
		end
	end
	return gone
end

local function read(board: string): { Entry }?
	local target = store(board)
	if not target or not budget(Enum.DataStoreRequestType.GetSortedAsync) then
		return nil
	end
	local size = if world[board] then config.WorldSize else config.Size
	local ok, pages = pcall(target.GetSortedAsync, target, false, size)
	if not ok then
		return nil
	end
	local entries: { Entry } = {}
	for _, entry in pages:GetCurrentPage() do
		local id, value = tonumber(entry.key), tonumber(entry.value)
		if id and value then
			table.insert(entries, { Id = id, Value = value })
		end
	end
	return entries
end

local function same(old: { Row }?, rows: { Row }): boolean
	if not old or #old ~= #rows then
		return false
	end
	for index, row in rows do
		local other = old[index]
		if other.UserId ~= row.UserId or other.Value ~= row.Value or other.Name ~= row.Name then
			return false
		end
	end
	return true
end

local function prune(kept: { [number]: string })
	local count = 0
	for _ in names do
		count += 1
	end
	if count > nameLimit then
		names = kept
	end
end

function Boards.Refresh()
	if refreshing or not replica then
		return
	end
	refreshing = true
	local fetched: { [string]: { Entry } } = {}
	local ids: { number } = {}
	for _, board in boards do
		local entries = read(board)
		if entries then
			fetched[board] = entries
			for _, entry in entries do
				table.insert(ids, entry.Id)
			end
		end
	end
	local gone = resolve(ids)
	local kept: { [number]: string } = {}
	for board, entries in fetched do
		local rows: { Row } = {}
		for _, entry in entries do
			if not gone[entry.Id] then
				local name = names[entry.Id]
				kept[entry.Id] = name
				table.insert(rows, { UserId = entry.Id, Name = name or "", Value = entry.Value })
			end
		end
		if replica and not same(replica.Data[board], rows) then
			replica:Set({ board }, rows)
		end
	end
	prune(kept)
	refreshing = false
end

function Boards.Server(player: Player, value: number)
	if not replica or value <= replica.Data.Server.Value then
		return
	end
	replica:Set(
		{ "Server" },
		{ UserId = player.UserId, Name = player.DisplayName, Value = math.floor(value) }
	)
end

return Boards
