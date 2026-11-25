--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Progress = require(ReplicatedStorage.Config.Progress)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Store = require(ReplicatedStorage.Config.Store)
local Talk = require(ReplicatedStorage.Sandbox.Talk)
local Packets = require(ReplicatedStorage.Packets)
local Vide = require(ReplicatedStorage.Packages.Vide)

export type SandboxAction = "Revive" | "Spawn" | "Clear" | "Home"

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

return Requests
