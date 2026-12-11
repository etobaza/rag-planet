--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Events = require(ReplicatedStorage.Config.Events)
local Packets = require(ReplicatedStorage.Packets)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Progress = require(ReplicatedStorage.Config.Progress)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Grade = require(script.Grade)
local Kit = require(script.Kit)
local Stage = require(script.Stage)
local Types = require(script.Types)
local Weather = require(script.Weather)

type Scene = Types.Scene

local EventController = { Name = "EventController" }

local handlers: { [string]: Types.Handler } = {}
for _, group: { [string]: Types.Handler } in
	{
		require(script.Scenes.Strikes),
		require(script.Scenes.Storms),
		require(script.Scenes.Crowds),
		require(script.Scenes.Packs),
	}
do
	for key, handler in group do
		handlers[key] = handler
	end
end

local scenes: { Scene } = {}
local previous: { [Scene]: number } = {}
local phobias: { [string]: boolean } = {}
local connections: { any } = {}
local loop: RBXScriptConnection? = nil
local shaking = false
local fovWritten: number? = nil
local punchApplied = 0
local serial = 0
local controllers: { [string]: any } = {}
local alive = false
local requesting = false
local poller: thread? = nil
local headlines = Vide.source({} :: { string })
local active = Vide.source({} :: { string })
local shownCaption: string? = nil

local function publishActive()
	local keys = table.create(#scenes)
	for _, scene in scenes do
		table.insert(keys, scene.Def.Key)
	end
	active(keys)
end

local function shake()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local trauma, punch = Kit.Trauma()
	local amount = trauma * trauma
	if amount > 0 then
		local now = os.clock()
		local pitch = math.noise(now * 22, 1.3) * amount * 0.05
		local yaw = math.noise(now * 22, 4.1) * amount * 0.05
		local roll = math.noise(now * 18, 7.7) * amount * 0.04
		camera.CFrame *= CFrame.Angles(pitch, yaw, roll)
	end
	if punch <= 0 and punchApplied <= 0 then
		return
	end
	local fov = camera.FieldOfView
	local base = if fovWritten and math.abs(fov - fovWritten) < 1e-3 then fov - punchApplied else fov
	camera.FieldOfView = base + punch
	punchApplied = punch
	fovWritten = if punch > 0 then camera.FieldOfView else nil
end

local function bindShake(on: boolean)
	if on == shaking then
		return
	end
	shaking = on
	if on then
		RunService:BindToRenderStep("EventShake", Enum.RenderPriority.Camera.Value + 2, shake)
	else
		RunService:UnbindFromRenderStep("EventShake")
		fovWritten, punchApplied = nil, 0
	end
end

local function stopScene(scene: Scene)
	local handler = handlers[scene.Def.Key]
	if handler and handler.Stop then
		handler.Stop(scene)
	end
	Stage.Release(scene)
	Grade.Set("Event" .. scene.Serial, nil, 0, 0)
	for mood in Grade.Moods do
		Stage.Unmood(scene, mood)
	end
	Weather.Pop(scene.Serial)
	previous[scene] = nil
end

local function common(scene: Scene, t: number, last: number)
	local def = scene.Def
	local weight = Seeded.Envelope(t, 1.4, def.Length - 3.6, 2.2)
	Grade.Set("Event" .. scene.Serial, Grade.Moods[def.Mood], weight, 2)
	if Seeded.Crossed(last, t, 0) then
		Kit.Play("Event/" .. def.Key, nil, 1)
	end
end

local function step(dt: number)
	debug.profilebegin("Sandbox Events Step")
	local serverTime = workspace:GetServerTimeNow()
	local clamped = math.min(dt, 0.1)
	for index = #scenes, 1, -1 do
		local scene = scenes[index]
		local t = serverTime - scene.Frame.Start
		local last = previous[scene] or t
		if t > scene.Def.Length + 0.5 then
			stopScene(scene)
			table.remove(scenes, index)
			publishActive()
			continue
		end
		if t >= -Events.Lead then
			common(scene, t, last)
			local handler = handlers[scene.Def.Key]
			if handler then
				debug.profilebegin("Sandbox Events " .. scene.Def.Key)
				handler.Step(scene, t, last, clamped)
				debug.profileend()
			end
			previous[scene] = t
		end
	end
	local weatherBusy = Weather.Step(clamped, serverTime)
	Grade.Step(clamped, Weather.Reach())
	Kit.Step(clamped)
	Kit.Settle(clamped)
	Kit.Flush()
	local trauma, punch = Kit.Trauma()
	bindShake(trauma > 0 or punch > 0 or punchApplied > 0)
	debug.profileend()
	if #scenes == 0 and not weatherBusy and not Grade.Active() and not Kit.Busy() then
		if loop then
			loop:Disconnect()
			loop = nil
		end
	end
end

local function wake()
	if loop or not alive then
		return
	end
	loop = RunService.PreRender:Connect(step)
end

local function begin(id: number, seed: number, start: number, center: Vector3, heading: number)
	local def = Events.ById[id]
	if not def then
		return
	end
	local age = workspace:GetServerTimeNow() - start
	if age > def.Length or age > Events.FastForward then
		return
	end
	for index = #scenes, 1, -1 do
		local scene = scenes[index]
		if scene.Def == def and scene.Frame.Start == start then
			if scene.Frame.Seed == seed then
				return
			end
			stopScene(scene)
			table.remove(scenes, index)
		end
	end
	serial += 1
	local scene: Scene = {
		Frame = EventPlan.Frame(def, seed, start, center, heading),
		Def = def,
		Serial = serial,
		Hidden = def.Phobia ~= nil and phobias[def.Phobia] == true,
		Store = {},
		Parts = {},
		Emitters = {},
		Figures = {},
		Stops = {},
	}
	table.insert(scenes, scene)
	previous[scene] = math.max(age, -Events.Lead) - 1e-3
	if def.Weather then
		Weather.Push(scene.Serial, def.Weather)
	end
	if def.Loop and not scene.Hidden then
		local music = string.sub(def.Loop, 1, 6) == "Music/"
		Stage.Loop(scene, def.Loop, if music then nil else center, if music then 0.8 else 1)
	end
	local handler = handlers[def.Key]
	if handler and handler.Start then
		handler.Start(scene)
	end
	if age < 3 then
		Stage.Alarm(scene)
		local ui = controllers.UIController
		local caption = def.Caption
		shownCaption = caption
		ui:Banner(caption)
		task.delay(math.max(0.5, 3.6 - math.max(age, 0)), function()
			if shownCaption == caption and ui:GetBanner() == caption then
				shownCaption = nil
				ui:Banner(nil)
			end
		end)
	end
	publishActive()
	wake()
end

local function scored(id: number, count: number, final: boolean)
	local def = Events.ById[id]
	if not def then
		return
	end
	local text = if def.Key == "Rescue"
		then `{if final then "Rescue over" else "Caught"}: {count} of {def.Tune.Count} saved`
		else `{def.Name}: {count} knocked out`
	controllers.UIController:Toast(text, if final or count > 0 then "Good" else "Info")
end

local function headline(text: string)
	local list = table.clone(Vide.untrack(headlines))
	table.insert(list, 1, text)
	if #list > 6 then
		table.remove(list)
	end
	headlines(list)
	controllers.UIController:Toast(text, "Info")
end

local function setting(settings: { [string]: any }, name: string): any
	local value = settings[name]
	if value == nil then
		local entry = Progress.SettingByName[name]
		return entry and entry.Default
	end
	return value
end

local function applySettings(settings: { [string]: any }?)
	local current = settings or {}
	local weather = Events.WeatherChoices[setting(current, "Weather") :: number? or 1]
	Weather.SetOverride(if weather == "Auto" then nil else weather)
	local hour = Events.TimeChoices[setting(current, "TimeOfDay") :: number? or 1]
	Weather.SetTime(if hour == "Morning" then nil else hour)
	Kit.SetLow(if setting(current, "LowMode") == true then true else nil)
	for _, name in Events.PhobiaSettings do
		phobias[name] = setting(current, name) == true
	end
	wake()
end

local function poll()
	while alive do
		task.wait(4)
		if Weather.Current(workspace:GetServerTimeNow()) ~= "Clear" then
			wake()
		end
	end
end

function EventController.Init(_self: any, registry: { [string]: any })
	controllers = registry
	Kit.Bind(registry)
end

function EventController.Start(_self: any)
	alive = true
	table.insert(connections, Packets.EventStart.OnClientEvent:Connect(begin))
	table.insert(connections, Packets.EventTally.OnClientEvent:Connect(scored))
	table.insert(connections, Packets.Headline.OnClientEvent:Connect(headline))
	table.insert(connections, controllers.DataController:Observe({ "Settings" }, applySettings))
	if RunService:IsStudio() then
		table.insert(
			connections,
			workspace:GetAttributeChangedSignal(Weather.ClearOnlyAttribute):Connect(wake)
		)
	end
	Packets.EventSync:Fire()
	poller = task.spawn(poll)
	wake()
end

function EventController.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if loop then
		loop:Disconnect()
		loop = nil
	end
	if poller and coroutine.status(poller) ~= "dead" then
		task.cancel(poller)
	end
	poller = nil
	bindShake(false)
	for _, scene in scenes do
		stopScene(scene)
	end
	table.clear(scenes)
	Weather.Clear()
	Grade.Clear()
	Kit.Clear()
end

function EventController.Catalog(_self: any): { Events.Event }
	return Events.List
end

function EventController.FreeToday(_self: any): Events.Event
	local key = Daily.Free(Daily.Day(workspace:GetServerTimeNow()))
	return Events.ByKey[key] or Events.List[1]
end

function EventController.Request(_self: any, id: number): number
	if requesting or not Events.ById[id] then
		return Events.Results.Limited
	end
	requesting = true
	local ok, result = pcall(function()
		return Packets.EventRequest:Fire(id)
	end)
	requesting = false
	return if ok and type(result) == "number" then result else Events.Results.Busy
end

function EventController.Headlines(_self: any): { string }
	return headlines()
end

function EventController.Active(_self: any): { string }
	return active()
end

function EventController.Weather(_self: any): string
	return Weather.Current(workspace:GetServerTimeNow())
end

function EventController.Climate(_self: any, into: { [string]: number })
	Weather.Read(into)
end

return EventController
