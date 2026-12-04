--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Progress = require(ReplicatedStorage.Config.Progress)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Store = require(ReplicatedStorage.Config.Store)
local Code = require(ReplicatedStorage.Multiplayer.Code)
local Directory = require(ReplicatedStorage.Multiplayer.Directory)
local Talk = require(ReplicatedStorage.Sandbox.Talk)
local Packets = require(ReplicatedStorage.Packets)
local Vide = require(ReplicatedStorage.Packages.Vide)

export type SandboxAction = "Revive" | "Spawn" | "Clear" | "Home"
export type MultiplayerAction = "Quick" | "Make" | "Join" | "Leave"
export type Friend = { UserId: number, Name: string, Row: Directory.Row }

local Requests = {}

local sandboxActions: { [SandboxAction]: number } = Sandbox.Actions

local lastSent: { [string]: number } = {}
local pending = Vide.source({} :: { [string]: number | boolean })
local queued: { [string]: number | boolean } = {}
local flushing: thread? = nil
local settingIndex: { [string]: number } = {}
for index, setting in Progress.Settings do
	settingIndex[setting.Name] = index
end

local function debounce(key: string, seconds: number): boolean
	local now = os.clock()
	if now - (lastSent[key] or -math.huge) < seconds then
		return false
	end
	lastSent[key] = now
	return true
end

function Requests.Sandbox(action: SandboxAction, point: Vector3?)
	if debounce(`Sandbox{action}`, 1) then
		Packets.SandboxAction:Fire(sandboxActions[action], point or Vector3.zero)
	end
end

function Requests.Setting(name: string, value: number | boolean)
	local index = settingIndex[name]
	if not index then
		error(`[Requests] Unknown setting {name}`, 2)
	end
	local overrides = table.clone(Vide.untrack(pending))
	overrides[name] = value
	pending(overrides)
	queued[name] = value
	if not flushing then
		flushing = task.delay(0.25, function()
			flushing = nil
			local batch = queued
			queued = {}
			for key, setting in batch do
				Packets.ProgressSetting:Fire(
					settingIndex[key],
					(if setting == true then 1 elseif setting == false then 0 else setting) :: number
				)
			end
			task.delay(2, function()
				local current = table.clone(Vide.untrack(pending))
				for key, setting in batch do
					if current[key] == setting then
						current[key] = nil
					end
				end
				pending(current)
			end)
		end)
	end
end

function Requests.SettingValue(saved: any, name: string): number | boolean
	local override = pending()[name]
	if override ~= nil then
		return override
	end
	local value = if type(saved) == "table" then saved[name] else nil
	if value ~= nil then
		return value
	end
	return Progress.SettingByName[name].Default
end

function Requests.Progress(action: string, value: number?): string?
	local id = (Progress.Actions :: { [string]: number })[action]
	if not id then
		error(`[Requests] Unknown progress action {action}`, 2)
	end
	local result = Packets.ProgressAction:Fire(id, value or 0)
	if result == nil then
		return Progress.ResultText[Progress.Results.Busy]
	end
	return if result == Progress.Results.Ok
		then nil
		else Progress.ResultText[result] or "That can't be done right now."
end

function Requests.Event(index: number): number?
	return Packets.EventRequest:Fire(index)
end

function Requests.CanBuy(kind: "Pass" | "Product", name: string): boolean
	local ids: { [string]: number } = if kind == "Pass" then Store.Setup.Passes else Store.Setup.Products
	return (ids[name] or 0) > 0
end

function Requests.Buy(kind: "Pass" | "Product", name: string): boolean
	local player = Players.LocalPlayer
	if not Requests.CanBuy(kind, name) or not debounce(`Buy{name}`, 1) then
		return false
	end
	if kind == "Pass" then
		MarketplaceService:PromptGamePassPurchase(player, Store.Setup.Passes[name])
	else
		MarketplaceService:PromptProductPurchase(player, Store.Setup.Products[name])
	end
	return true
end

function Requests.Talk(model: Model?, intent: Talk.Intent): boolean
	local packet = (Packets :: any).NpcTalk
	if not packet or not debounce("Talk", 0.5) then
		return packet ~= nil
	end
	local kind, code, flags = Talk.Pack(intent)
	packet:Fire(model, kind, code, flags)
	return true
end

function Requests.Pvp(enabled: boolean)
	if debounce("Pvp", 1) then
		Packets.SetPvp:Fire(enabled)
	end
end

function Requests.Multiplayer(action: MultiplayerAction, flags: number?, code: string?): (boolean, string)
	local results = Multiplayer.Results
	local result =
		Packets.MultiplayerAction:Fire(Multiplayer.Actions[action], flags or 0, string.sub(code or "", 1, 32))
	local status = if type(result) == "number" then result else results.Failed
	return status == results.Ok, Multiplayer.ResultText[status] or Multiplayer.ResultText[results.Failed]
end

function Requests.Games(): (number, { Directory.Row })
	local data = Packets.MultiplayerList:Fire()
	if typeof(data) ~= "buffer" then
		return Multiplayer.Results.Failed, {}
	end
	return Directory.Decode(data)
end

function Requests.Friends(): (number, { Friend })
	local player = Players.LocalPlayer
	local ok, online = pcall(function()
		return player:GetFriendsOnlineAsync()
	end)
	if not ok then
		return Multiplayer.Results.Failed, {}
	end
	local here = workspace:GetAttribute("MultiplayerCode")
	local byCode: { [string]: { any } } = {}
	local codes: { string } = {}
	for _, friend in online do
		local code = if friend.PlaceId == game.PlaceId and type(friend.GameId) == "string"
			then Code.FromId(friend.GameId)
			else nil
		if code and code ~= here and (byCode[code] or #codes < Multiplayer.FriendCap) then
			if not byCode[code] then
				byCode[code] = {}
				table.insert(codes, code)
			end
			table.insert(byCode[code], friend)
		end
	end
	if #codes == 0 then
		return Multiplayer.Results.Ok, {}
	end
	local data = Packets.MultiplayerFriends:Fire(Directory.EncodeCodes(codes))
	if typeof(data) ~= "buffer" then
		return Multiplayer.Results.Failed, {}
	end
	local status, rows = Directory.Decode(data)
	local friends: { Friend } = {}
	for _, row in rows do
		local group = byCode[row.Code]
		if group then
			for _, friend in group do
				table.insert(friends, { UserId = friend.VisitorId, Name = friend.DisplayName, Row = row })
			end
		end
	end
	table.sort(friends, function(first: Friend, second: Friend): boolean
		return first.Name < second.Name
	end)
	return status, friends
end

function Requests.Invite(): boolean
	local player = Players.LocalPlayer
	local ok, allowed = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if not ok or not allowed then
		return false
	end
	local code = workspace:GetAttribute("MultiplayerCode")
	local options = Instance.new("ExperienceInviteOptions")
	if type(code) == "string" then
		options.LaunchData = code
	end
	return (pcall(function()
		SocialService:PromptGameInvite(player, options)
	end))
end

return Requests
