--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Config = require(ReplicatedStorage.Config.Law)
local Packets = require(ReplicatedStorage.Packets)
local Air = require(script.Air)
local Beacons = require(script.Beacons)
local Chauffeur = require(script.Chauffeur)
local Cover = require(script.Cover)

export type Flash = { Kind: number, Stamp: number }

local LawController = { Name = "LawController" }
local player = Players.LocalPlayer
local controllers: { [string]: any } = {}
local connections: { any } = {}
local air: Air.State? = nil
local beacons: Beacons.State? = nil
local chauffeur: Chauffeur.State? = nil
local cover = Cover.New()
local alive = false
local pulseAt = 0
local stars = Vide.source(0)
local searching = Vide.source(false)
local arrest = Vide.source(0)
local pulse = Vide.source(false)
local flash = Vide.source(table.freeze({ Kind = 0, Stamp = 0 }) :: Flash)
local notices = Config.Notices
local scenes =
	table.freeze({ "Mugging nearby", "Gang shootout nearby", "Robbery in progress", "Police chase" })

local function label(index: number): string
	return Config.Labels[Config.CrimeOrder[index]] or "Crime"
end

local function sting(key: string)
	controllers.AudioController:Play("Law/" .. key)
end

local function onNotice(kind: number, value: number, _extra: number)
	local ui = controllers.UIController
	if kind == notices.Crime then
		ui:Toast(label(value), "Bad")
	elseif kind == notices.Report then
		ui:Toast(`Reported: {label(value)}`, "Bad")
		sting("Radio")
	elseif kind == notices.Silenced then
		ui:Toast("Witness silenced", "Info")
	elseif kind == notices.Busted or kind == notices.Wasted then
		flash(table.freeze({ Kind = kind, Stamp = os.clock() }) :: Flash)
		sting("Busted")
	elseif kind == notices.Evaded then
		ui:Toast("You lost them", "Good")
		sting("Evaded")
	elseif kind == notices.Hero then
		ui:Toast("Crime stopped", "Good")
	elseif kind == notices.Bounty then
		ui:Toast("Bounty hunters are after you", "Bad")
	elseif kind == notices.Loot then
		ui:Toast("Loot grabbed", "Good")
	elseif kind == notices.Scene and scenes[value] then
		ui:Toast(scenes[value], "Info")
	end
end

local function readStars()
	local value = player:GetAttribute("Stars")
	local count = if type(value) == "number" then value else 0
	if count > Vide.untrack(stars) then
		sting("Star")
	end
	stars(count)
end

local function readSearch()
	searching(type(player:GetAttribute("Search")) == "number")
end

local function step(dt: number)
	local clock = os.clock()
	if air and beacons and chauffeur then
		debug.profilebegin("Law Fleet")
		Chauffeur.Step(chauffeur, dt, clock)
		Air.Step(air, dt, clock)
		Beacons.Step(beacons, clock)
		debug.profileend()
	end
	Cover.Step(cover, clock)
	if clock < pulseAt then
		return
	end
	pulseAt = clock + 0.1
	local done = player:GetAttribute("Cuff")
	local progress = if type(done) == "number"
		then math.clamp(1 - (done - workspace:GetServerTimeNow()) / Config.Arrest.Seconds, 0, 1)
		else 0
	if progress ~= Vide.untrack(arrest) then
		arrest(progress)
	end
	local blink = (progress > 0 or Vide.untrack(searching)) and clock % 0.8 < 0.4
	if blink ~= Vide.untrack(pulse) then
		pulse(blink)
	end
end

function LawController.GetStars(_self: any): number
	return stars()
end

function LawController.IsSearching(_self: any): boolean
	return searching()
end

function LawController.GetArrest(_self: any): number
	return arrest()
end

function LawController.GetPulse(_self: any): boolean
	return pulse()
end

function LawController.GetFlash(_self: any): Flash
	return flash()
end

function LawController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function LawController.Start(_self: any)
	alive = true
	local state = Air.New(controllers)
	air = state
	beacons = Beacons.New(controllers)
	chauffeur = Chauffeur.New(controllers)
	table.insert(connections, Packets.LawNotice.OnClientEvent:Connect(onNotice))
	table.insert(
		connections,
		Packets.LawRocket.OnClientEvent:Connect(function(origin: Vector3, at: Vector3, seconds: number)
			controllers.FxController:Projectile("Rocket", origin, (at - origin) / math.max(seconds, 0.1))
		end)
	)
	table.insert(connections, player:GetAttributeChangedSignal("Stars"):Connect(readStars))
	table.insert(connections, player:GetAttributeChangedSignal("Search"):Connect(readSearch))
	table.insert(connections, RunService.Heartbeat:Connect(step))
	readStars()
	readSearch()
	task.spawn(function()
		local sandbox = workspace:WaitForChild("Sandbox", math.huge)
		local folder = sandbox and sandbox:WaitForChild("Law", math.huge)
		if not alive or not folder then
			return
		end
		local function bind(item: Instance)
			if item:IsA("BasePart") then
				Air.Bind(state, item)
			end
		end
		table.insert(connections, folder.ChildAdded:Connect(bind))
		table.insert(
			connections,
			folder.ChildRemoved:Connect(function(item: Instance)
				if item:IsA("BasePart") then
					Air.Release(state, item)
				end
			end)
		)
		for _, item in folder:GetChildren() do
			bind(item)
		end
	end)
end

function LawController.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if air then
		Air.Destroy(air)
		air = nil
	end
	if beacons then
		Beacons.Destroy(beacons)
		beacons = nil
	end
	if chauffeur then
		Chauffeur.Destroy(chauffeur)
		chauffeur = nil
	end
end

return LawController
