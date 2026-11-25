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

local Boards = {}

local config = Progress.Boards
local suffix = if RunService:IsStudio() then "_Studio" else ""
local stores: { [string]: OrderedDataStore } = {}
local names: { [number]: string } = {}
local nameCount = 0
local replica: any = nil
local refreshing = false
local token: any = nil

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

local function remember(id: number, name: string)
	if names[id] == nil then
		nameCount += 1
		if nameCount > 500 then
			table.clear(names)
			nameCount = 1
		end
	end
	names[id] = name
end

function Boards.Start()
	token = token or ReplicaServer.Token("Boards")
	local data: { [string]: any } = { Server = { UserId = 0, Name = "", Value = 0 } }
	for _, board in config.Names do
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

local function values(session: Types.Session, data: any, fling: boolean): { [string]: number }
	local result: { [string]: number } = { Time = data.Stats.PlaySeconds, Kos = data.Kos }
	if session.Perks.VipBoards then
		result.VipTime, result.VipKos = data.Stats.PlaySeconds, data.Kos
	end
	if fling then
		result.FlingWeek = data.Stunts.WeekFling
	end
	return result
end

function Boards.Push(context: Context, player: Player, fling: boolean)
	local session = context.Sessions[player]
	local data = context.Services.DataService:GetData(player)
	if not session or not data then
		return
	end
	remember(player.UserId, player.DisplayName)
	for board, raw in values(session, data, fling) do
		local value = math.floor(raw)
		local target = store(board)
		if value > 0 and session.Pushed[board] ~= value and target then
			if not budget(Enum.DataStoreRequestType.SetIncrementSortedAsync) then
				return
			end
			local ok = pcall(target.SetAsync, target, tostring(player.UserId), value)
			if ok then
				session.Pushed[board] = value
			end
		end
	end
end

function Boards.Final(context: Context, player: Player, data: any)
	local session = context.Sessions[player]
	if not session then
		return
	end
	local snapshot =
		{ Stats = { PlaySeconds = data.Stats.PlaySeconds }, Kos = data.Kos, Stunts = data.Stunts }
	task.spawn(function()
		for board, raw in values(session, snapshot, session.FlingDue) do
			local value = math.floor(raw)
			local target = store(board)
			if value > 0 and session.Pushed[board] ~= value and target then
				if not budget(Enum.DataStoreRequestType.SetIncrementSortedAsync) then
					return
				end
				pcall(target.SetAsync, target, tostring(player.UserId), value)
			end
		end
	end)
end

local function resolve(ids: { number })
	local missing = {}
	for _, id in ids do
		if names[id] == nil and not table.find(missing, id) then
			table.insert(missing, id)
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, missing)
	if ok then
		for _, info in infos do
			remember(info.Id, info.DisplayName)
		end
	end
end

local function read(board: string): { { any } }?
	local target = store(board)
	if not target or not budget(Enum.DataStoreRequestType.GetSortedAsync) then
		return nil
	end
	local ok, pages = pcall(target.GetSortedAsync, target, false, config.Size)
	if not ok then
		return nil
	end
	local entries = {}
	for _, entry in pages:GetCurrentPage() do
		local id = tonumber(entry.key)
		if id then
			table.insert(entries, { id, entry.value })
		end
	end
	return entries
end

function Boards.Refresh()
	if refreshing or not replica then
		return
	end
	refreshing = true
	local fetched: { [string]: { { any } } } = {}
	local ids = {}
	for _, board in config.Names do
		local entries = read(board)
		if entries then
			fetched[board] = entries
			for _, entry in entries do
				table.insert(ids, entry[1])
			end
		end
	end
	resolve(ids)
	for board, entries in fetched do
		local rows: { Row } = {}
		for _, entry in entries do
			table.insert(rows, { UserId = entry[1], Name = names[entry[1]] or "", Value = entry[2] })
		end
		if replica then
			replica:Set({ board }, rows)
		end
	end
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
