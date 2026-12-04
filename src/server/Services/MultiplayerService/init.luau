--!strict

local HttpService = game:GetService("HttpService")
local LocalizationService = game:GetService("LocalizationService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Lifecycle = require(ReplicatedStorage.Lifecycle)
local Packets = require(ReplicatedStorage.Packets)
local Code = require(ReplicatedStorage.Multiplayer.Code)
local Directory = require(ReplicatedStorage.Multiplayer.Directory)
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Listing = require(script.Listing)
local Travel = require(script.Travel)
local Types = require(script.Types)

local MultiplayerService: Lifecycle.System = { Name = "MultiplayerService" }

local results = Multiplayer.Results
local actions = Multiplayer.Actions
local limits = {
	Action = RateLimit.new(3, 5),
	List = RateLimit.new(3, 10),
	Friends = RateLimit.new(2, Multiplayer.FriendSeconds),
	Pvp = RateLimit.new(2, 2),
}

local services: { [string]: any } = {}
local server: Types.Server? = nil
local travel: Types.Travel = {
	Trips = {},
	Notify = function(player: Player, result: number)
		Packets.MultiplayerNotice:FireClient(player, result)
	end,
}
local order: { Player } = {}
local regions: { [Player]: string } = {}
local handling: { [Player]: boolean } = {}
local connections: { any } = {}
local threads: { thread } = {}
local touching: thread? = nil
local touchedAt = -math.huge
local roomRead = false

local function newServer(): Types.Server?
	if RunService:IsStudio() or game.JobId == "" then
		return nil
	end
	local owned = game.PrivateServerOwnerId ~= 0
	local reserved = if game.PrivateServerId ~= "" and not owned then game.PrivateServerId else ""
	return {
		Map = MemoryStoreService:GetSortedMap("MultiplayerGames"),
		Id = game.JobId,
		Reserved = reserved,
		Code = if owned then nil else Code.FromId(game.JobId),
		Flags = if reserved ~= "" then Multiplayer.RoomDefaults else 0,
		Started = os.time(),
		Region = "",
		Listed = false,
		Cache = { At = 0 },
	}
end

local function entry(current: Types.Server, code: string): Directory.Record?
	local host = order[1]
	if not host then
		return nil
	end
	return {
		Id = current.Id,
		Server = current.Reserved,
		Code = code,
		Host = host.UserId,
		HostName = host.DisplayName,
		Region = current.Region,
		Flags = current.Flags,
		Count = #order,
		Started = current.Started,
	}
end

local function publish()
	local current = server
	local code = current and current.Code
	if not current or not code then
		return
	end
	touchedAt = os.clock()
	local record = entry(current, code)
	if not record then
		if current.Listed then
			current.Listed = false
			Listing.Remove(current, code)
		end
		return
	end
	local published = Listing.Publish(current, record)
	if published == "Taken" then
		warn(`[MultiplayerService] Code {code} belongs to another server; this server stays unlisted`)
	end
	if published ~= "Failed" and current.Listed ~= (published == "Listed") then
		current.Listed = published == "Listed"
		workspace:SetAttribute("MultiplayerCode", if current.Listed then code else nil)
	end
end

local function touch()
	if touching then
		return
	end
	touching = task.delay(math.max(0, touchedAt + Multiplayer.TouchSeconds - os.clock()), function()
		touching = nil
		publish()
	end)
end

local function applyRules(flags: number)
	for _, option in Multiplayer.Options do
		if option.Forces then
			services.ProgressService:Force(
				option.Forces,
				if bit32.btest(flags, option.Bit) then true else nil
			)
		end
	end
	if Directory.Has(flags, "FriendlyFire") then
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Pvp", true)
		end
	end
	workspace:SetAttribute("MultiplayerFlags", flags)
end

local function readRoom(current: Types.Server, player: Player)
	if current.Reserved == "" or roomRead then
		return
	end
	roomRead = true
	local data: any = player:GetJoinData().TeleportData
	local flags = if type(data) == "table" then data.Flags else nil
	local valid = type(flags) == "number" and flags % 1 == 0 and flags >= 0 and flags <= Multiplayer.Mask
	current.Flags = if valid
		then bit32.bor(bit32.band(flags, Multiplayer.Choices), Multiplayer.Bits.Room)
		else Multiplayer.RoomDefaults
	applyRules(current.Flags)
end

local function locate(player: Player)
	local ok, place = pcall(function()
		return LocalizationService:GetCountryRegionForPlayerAsync(player)
	end)
	if not ok or type(place) ~= "string" or not string.match(place, "^%u%u$") or player.Parent == nil then
		return
	end
	regions[player] = place
	local current = server
	if current and current.Region == "" then
		current.Region = place
		touch()
	end
end

local function send(player: Player, record: Directory.Record): number
	local options = Instance.new("TeleportOptions")
	if record.Server ~= "" then
		options.ReservedServerId = record.Server
	else
		options.ServerInstanceId = record.Id
	end
	Travel.Start(travel, player, options)
	return results.Ok
end

local function join(current: Types.Server, player: Player, code: string): number
	if code == current.Code then
		return results.Here
	end
	local ok, record = Listing.Find(current, code)
	if not ok then
		return results.Failed
	elseif not record then
		return results.NotFound
	elseif not Directory.Open(record.Count) then
		return results.Full
	end
	return send(player, record)
end

local function quick(current: Types.Server, player: Player): number
	local records = Listing.Range(current)
	if not records then
		return results.Failed
	end
	local pick = Directory.Pick(records, current.Code, regions[player])
	return if pick then send(player, pick) else results.Only
end

local function make(player: Player, flags: number): number
	if flags % 1 ~= 0 or flags < 0 or flags > Multiplayer.Mask then
		return results.Invalid
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = HttpService:GenerateGUID(false)
	options:SetTeleportData({
		Flags = bit32.bor(bit32.band(flags, Multiplayer.Choices), Multiplayer.Bits.Room),
	})
	Travel.Start(travel, player, options)
	return results.Ok
end

local function leave(current: Types.Server, player: Player): number
	if current.Reserved == "" and #order <= 1 then
		return results.Alone
	end
	local options = Instance.new("TeleportOptions")
	options.ForcePublicServer = true
	Travel.Start(travel, player, options)
	return results.Ok
end

local function route(
	current: Types.Server,
	player: Player,
	action: number,
	flags: number,
	text: string
): number
	if action == actions.Quick then
		return quick(current, player)
	elseif action == actions.Make then
		return make(player, flags)
	elseif action == actions.Join then
		local code = Code.Normalize(text)
		return if code then join(current, player, code) else results.Invalid
	elseif action == actions.Leave then
		return leave(current, player)
	end
	return results.Invalid
end

local function act(player: Player, action: number, flags: number, text: string): number
	if not limits.Action:Allow(player) then
		return results.Limit
	end
	local current = server
	if not current then
		return results.Studio
	elseif handling[player] or Travel.Busy(travel, player) then
		return results.Busy
	elseif type(action) ~= "number" or type(flags) ~= "number" or type(text) ~= "string" then
		return results.Invalid
	end
	handling[player] = true
	local ok, result = pcall(route, current, player, action, flags, text)
	handling[player] = nil
	if not ok then
		warn(`[MultiplayerService] Action failed: {result}`)
		return results.Failed
	end
	return result
end

local function launch(player: Player)
	local current = server
	if not current then
		return
	end
	local text = ""
	for _ = 1, Multiplayer.LaunchSeconds do
		task.wait(1)
		if player.Parent == nil then
			return
		end
		local data = player:GetJoinData().LaunchData
		text = if type(data) == "string" then data else ""
		if text ~= "" then
			break
		end
	end
	local code = Code.Normalize(string.sub(text, 1, 32))
	if not code or code == current.Code or handling[player] or Travel.Busy(travel, player) then
		return
	end
	handling[player] = true
	local result = join(current, player, code)
	handling[player] = nil
	travel.Notify(player, result)
end

local function rows(records: { Directory.Record }, listedOnly: boolean): { Directory.Row }
	local now = os.time()
	local list: { Directory.Row } = {}
	for _, record in records do
		if not listedOnly or Directory.Listed(record.Flags, record.Count) then
			table.insert(list, Directory.Row(record, now))
		end
	end
	return list
end

local function list(player: Player): buffer
	if not limits.List:Allow(player) then
		return Directory.Encode(results.Limit, {})
	end
	local current = server
	if not current then
		return Directory.Encode(results.Studio, {})
	end
	local records = Listing.Range(current)
	return if records
		then Directory.Encode(results.Ok, rows(records, true))
		else Directory.Encode(results.Failed, {})
end

local function friends(player: Player, data: buffer): buffer
	if not limits.Friends:Allow(player) then
		return Directory.Encode(results.Limit, {})
	end
	local current = server
	if not current then
		return Directory.Encode(results.Studio, {})
	elseif typeof(data) ~= "buffer" then
		return Directory.Encode(results.Invalid, {})
	end
	return Directory.Encode(results.Ok, rows(Listing.FindAll(current, Directory.DecodeCodes(data)), false))
end

local function setPvp(player: Player, enabled: boolean)
	local current = server
	if not limits.Pvp:Allow(player) or typeof(enabled) ~= "boolean" then
		return
	elseif current and Directory.Has(current.Flags, "FriendlyFire") then
		return
	end
	player:SetAttribute("Pvp", enabled)
end

local function joined(player: Player)
	table.insert(order, player)
	local current = server
	if not current then
		return
	end
	readRoom(current, player)
	if Directory.Has(current.Flags, "FriendlyFire") then
		player:SetAttribute("Pvp", true)
	end
	task.spawn(locate, player)
	task.spawn(launch, player)
	touch()
end

local function left(player: Player)
	local index = table.find(order, player)
	if index then
		table.remove(order, index)
	end
	regions[player] = nil
	handling[player] = nil
	Travel.Forget(travel, player)
	limits.Action:Remove(player)
	limits.List:Remove(player)
	limits.Friends:Remove(player)
	limits.Pvp:Remove(player)
	if server then
		touch()
	end
end

function MultiplayerService.Init(_self: Lifecycle.System, registry: { [string]: any })
	services = registry
end

function MultiplayerService.Start(_self: Lifecycle.System)
	server = newServer()
	Packets.MultiplayerAction.OnServerInvoke = act
	Packets.MultiplayerList.OnServerInvoke = list
	Packets.MultiplayerFriends.OnServerInvoke = friends
	table.insert(connections, Packets.SetPvp.OnServerEvent:Connect(setPvp))
	table.insert(connections, Players.PlayerAdded:Connect(joined))
	table.insert(connections, Players.PlayerRemoving:Connect(left))
	table.insert(
		connections,
		TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult)
			Travel.Failed(travel, player, result)
		end)
	)
	local current = server
	if current then
		workspace:SetAttribute("MultiplayerFlags", current.Flags)
		if Players.MaxPlayers ~= Multiplayer.MaxPlayers then
			warn(
				`[MultiplayerService] Max players is {Players.MaxPlayers}; set it to {Multiplayer.MaxPlayers} to match the game list`
			)
		end
		table.insert(
			threads,
			task.spawn(function()
				while true do
					task.wait(Multiplayer.HeartbeatSeconds)
					publish()
				end
			end)
		)
	end
	for _, player in Players:GetPlayers() do
		joined(player)
	end
end

function MultiplayerService.Destroy(_self: Lifecycle.System)
	Packets.MultiplayerAction.OnServerInvoke = nil
	Packets.MultiplayerList.OnServerInvoke = nil
	Packets.MultiplayerFriends.OnServerInvoke = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, thread in threads do
		task.cancel(thread)
	end
	table.clear(threads)
	if touching then
		task.cancel(touching)
		touching = nil
	end
	local current = server
	local code = current and current.Code
	if current and code and current.Listed then
		current.Listed = false
		Listing.Remove(current, code)
	end
end

return MultiplayerService
