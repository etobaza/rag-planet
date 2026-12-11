--!strict

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local WaitFor = require(ReplicatedStorage.Packages.WaitFor)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Book = require(ReplicatedStorage.Progress.Book)
local Calendar = require(ReplicatedStorage.Progress.Calendar)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Progress = require(ReplicatedStorage.Config.Progress)
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Apply = require(script.Apply)
local ChatTags = require(script.ChatTags)
local Icons = require(script.Icons)
local Cue = require(script.Cue)
local Requests = require(script.Requests)
local Theme = require(script.Theme)
local Types = require(script.Types)

local screens: { [string]: Types.Screen } = {
	Hud = require(script.Screens.Hud),
	Topbar = require(script.Screens.Topbar),
	Reticle = require(script.Screens.Reticle),
	FlightHud = require(script.Screens.FlightHud),
	Wanted = require(script.Screens.Wanted),
	Rescue = require(script.Screens.Rescue),
	Feats = require(script.Screens.Feats),
	Scan = require(script.Screens.Scan),
	LensDust = require(script.Screens.LensDust),
	Rush = require(script.Screens.Rush),
	Effects = require(script.Screens.Effects),
	Toasts = require(script.Screens.Toasts),
	Tools = require(script.Screens.Tools),
	Lab = require(script.Screens.Lab),
	Dummies = require(script.Screens.Dummies),
	Travel = require(script.Screens.Travel),
	Multiplayer = require(script.Screens.Multiplayer),
	Shop = require(script.Screens.Shop),
	Progress = require(script.Screens.Progress),
	Rewards = require(script.Screens.Rewards),
	Settings = require(script.Screens.Settings),
	Events = require(script.Screens.Events),
	Talk = require(script.Screens.Talk),
	Pet = require(script.Screens.Pet),
	Loading = require(script.Screens.Loading),
}

export type HitLine = { Title: string, Detail: string, Expires: number }

local UIController = { Name = "UIController" }
local registry: { [string]: any } = {}
local opened: { [string]: Vide.Source<boolean> } = {}
local unmounts: { [string]: () -> () } = {}
local tweens: { [string]: VideRipple.Tween<number> } = {}
local progresses: { [string]: () -> number } = {}
local playerGui: Instance? = nil
local stopChatTags: (() -> ())? = nil
local pending: any = nil
local mounting: thread? = nil
local modal = Vide.source(nil :: string?)
local mounted = Vide.source(0)
local toasts = Vide.source({} :: { Types.Toast })
local hitLine = Vide.source(nil :: HitLine?)
local banner = Vide.source(nil :: string?)
local lastToast = 0
local destroyRoot: (() -> ())? = nil
local connections: { any } = {}

local toastSeconds = 2.8
local toneIcons: { [Types.Tone]: string } = { Info = "Notice", Good = "Success", Bad = "Warning" }
local toastLimit = 3
local greetSeconds = 0.9

local function data(path: { string | number }): () -> any
	local value: Vide.Source<any> = Vide.source(nil :: any)
	local connection = registry.DataController:Observe(path, function(current: any)
		value(current)
	end)
	Vide.cleanup(function()
		connection:Disconnect()
	end)
	return function()
		return value()
	end
end

local function motion(layer: Types.Layer, open: boolean): VideRipple.TweenOptions<number>
	if layer ~= "Modal" then
		return { duration = Theme.Motion.ScreenSeconds, easing = "quadOut" }
	end
	return if open
		then { duration = Theme.Motion.OpenSeconds, easing = "backOut" }
		else { duration = Theme.Motion.CloseSeconds, easing = "quadIn" }
end

local function mount(name: string)
	local screen = screens[name]
	local parent = playerGui
	if unmounts[name] or not parent then
		return
	end
	local isOpen = opened[name]
	local ok, result = pcall(Vide.root, function()
		local progress, tween = VideRipple.useTween(if isOpen() then 1 else 0, motion(screen.Layer, true))
		Vide.effect(function()
			local open = isOpen()
			tween:setGoal(if open then 1 else 0, motion(screen.Layer, open))
		end)
		tweens[name] = tween
		progresses[name] = progress
		Vide.cleanup(function()
			tweens[name] = nil
			progresses[name] = nil
		end)
		local gui = Vide.create("ScreenGui")({
			Name = name,
			DisplayOrder = Theme.DisplayOrder[screen.Layer] + (screen.Order or 0),
			ScreenInsets = screen.Insets or Theme.Insets[screen.Layer],
			ClipToDeviceSafeArea = false,
			ResetOnSpawn = false,
			Enabled = function()
				if screen.Layer == "Hud" and modal() ~= nil then
					return false
				end
				return isOpen() or progress() > 0
			end,
			Parent = parent,
		})
		Vide.cleanup(gui)
		local size = Vide.source(gui.AbsoluteSize)
		Vide.cleanup(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			size(gui.AbsoluteSize)
		end))
		local context: Types.Context = {
			Name = name,
			Controllers = registry,
			IsOpen = function()
				return isOpen()
			end,
			Progress = progress,
			Size = function()
				return size()
			end,
			Scale = function()
				return Theme.ContentScale(size())
			end,
			Open = function(other: string)
				UIController:Open(other)
			end,
			Close = function(other: string)
				UIController:Close(other)
			end,
			Data = data,
			Modal = function()
				return modal()
			end,
		}
		screen.Render(context).Parent = gui
	end)
	if ok then
		unmounts[name] = result
		mounted(Vide.untrack(mounted) + 1)
	else
		isOpen(false)
		warn(`[UIController] {name} failed to render and stays closed: {result}`)
	end
end

local function source(name: string): Vide.Source<boolean>
	local isOpen = opened[name]
	if not isOpen then
		error(`[UIController] Unknown screen {name}; add it to the screens table`, 3)
	end
	return isOpen
end

local function pruneToasts()
	local now = os.clock()
	local kept: { Types.Toast } = {}
	for _, toast in Vide.untrack(toasts) do
		if toast.Expires > now then
			table.insert(kept, toast)
		end
	end
	toasts(kept)
end

function UIController.Init(_self: any, controllers: { [string]: any })
	registry = controllers
	for name, screen in screens do
		opened[name] = Vide.source(screen.StartsOpen == true)
	end
end

function UIController.Open(_self: any, name: string)
	local isOpen = source(name)
	local replacing = false
	if screens[name].Layer == "Modal" then
		for otherName, other in screens do
			local tween = tweens[otherName]
			if otherName ~= name and other.Layer == "Modal" then
				opened[otherName](false)
				if tween and tween:getPosition() > 0 then
					replacing = true
					tween:setPosition(0)
				end
			end
		end
		if not Vide.untrack(isOpen) then
			Cue.Play("Open")
		end
		modal(name)
	end
	isOpen(true)
	mount(name)
	local tween = tweens[name]
	if replacing and tween then
		tween:setPosition(1)
	end
end

function UIController.Close(_self: any, name: string)
	source(name)(false)
	if Vide.untrack(modal) == name then
		modal(nil)
	end
end

function UIController.Toggle(_self: any, name: string)
	if Vide.untrack(source(name)) then
		UIController:Close(name)
	else
		UIController:Open(name)
	end
end

function UIController.IsOpen(_self: any, name: string): boolean
	return source(name)()
end

function UIController.IsModalOpen(_self: any): boolean
	return modal() ~= nil
end

function UIController.GetModal(_self: any): string?
	return modal()
end

function UIController.Toast(_self: any, text: string, tone: Types.Tone?, icon: string?)
	local kind: Types.Tone = tone or "Info"
	local shown = icon or toneIcons[kind]
	local now = os.clock()
	local list = table.clone(Vide.untrack(toasts))
	for index, toast in list do
		if toast.Text == text then
			list[index] =
				{ Id = toast.Id, Text = text, Tone = kind, Icon = shown, Expires = now + toastSeconds }
			toasts(list)
			task.delay(toastSeconds + 0.05, pruneToasts)
			return
		end
	end
	lastToast += 1
	local toast: Types.Toast =
		{ Id = lastToast, Text = text, Tone = kind, Icon = shown, Expires = now + toastSeconds }
	if kind == "Bad" then
		table.insert(list, 1, toast)
	else
		table.insert(list, toast)
	end
	while #list > toastLimit do
		table.remove(list, if kind == "Bad" then #list else 1)
	end
	toasts(list)
	Cue.Play(if kind == "Good" then "Reward" else "Toast")
	task.delay(toastSeconds + 0.05, pruneToasts)
end

function UIController.GetToasts(_self: any): { Types.Toast }
	return toasts()
end

function UIController.Banner(_self: any, text: string?)
	banner(text)
end

function UIController.GetBanner(_self: any): string?
	return banner()
end

function UIController.HitLine(_self: any, title: string, detail: string?)
	local text = detail or ""
	local seconds = math.min(5, 3 + 0.03 * (#title + #text))
	local line: HitLine = { Title = title, Detail = text, Expires = os.clock() + seconds }
	hitLine(line)
	task.delay(seconds, function()
		if Vide.untrack(hitLine) == line then
			hitLine(nil)
		end
	end)
end

function UIController.GetHitLine(_self: any): HitLine?
	return hitLine()
end

function UIController.Start(_self: any)
	local audio = registry.AudioController
	Cue.Bind(function(name: string)
		audio:Play("UI", name)
	end)
	stopChatTags = ChatTags.Start()
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, Icons.Sheets)
	destroyRoot = Vide.root(function()
		local camera = workspace.CurrentCamera
		local saved = data({ "Settings" })
		Apply.Settings(registry, saved)
		local function lowMode(): boolean
			return Requests.SettingValue(saved(), "LowMode") == true
		end
		local function strongest(): number
			mounted()
			local value = 0
			for name, progress in progresses do
				if screens[name].Layer == "Modal" and name ~= "Talk" then
					value = math.max(value, math.clamp(progress(), 0, 1))
				end
			end
			return value
		end
		Vide.create("BlurEffect")({
			Name = "WindowBlur",
			Size = function()
				return Theme.BlurSize * strongest()
			end,
			Enabled = function()
				return not lowMode() and strongest() > 0
			end,
			Parent = camera,
		})
		Vide.effect(function()
			GuiService.TouchControlsEnabled = modal() == nil
		end)
		local sandbox = registry.SandboxController
		Vide.effect(function()
			local blocked = modal() ~= nil
			Vide.untrack(function()
				sandbox:SetBlocked(blocked)
			end)
		end)
		Vide.effect(function()
			local freed = opened.Talk() or opened.Pet()
			Vide.untrack(function()
				sandbox:SetFreed(freed)
			end)
		end)
		local calendar = data({ "Calendar" })
		local greeted = false
		Vide.effect(function()
			local claims = calendar()
			if greeted or opened.Loading() or type(claims) ~= "table" then
				return
			end
			greeted = true
			task.delay(greetSeconds, function()
				local day = Daily.Day(os.time())
				if Vide.untrack(modal) == nil and Calendar.Ready(claims.Last, day) then
					UIController:Open("Rewards")
				end
			end)
		end)
		local seenToast = 0
		Vide.effect(function()
			local toast = sandbox:GetToast()
			if toast.Stamp ~= seenToast and toast.Text ~= "" then
				seenToast = toast.Stamp
				task.defer(function()
					UIController:Toast(toast.Text, "Info")
				end)
			end
		end)
		Vide.cleanup(function()
			GuiService.TouchControlsEnabled = true
		end)
	end)
	local notices: { [number]: { string } } = {
		[Gadgets.Notices.WorldFull] = { "WorldFull", "Too many dummies around. Clear some first." },
		[Gadgets.Notices.NotYours] = { "NotYours", "Someone else is using that dummy." },
		[Gadgets.Notices.NotAlone] = { "NotAlone", "Only works when nobody else is nearby." },
		[Gadgets.Notices.TooFar] = { "TooFar", "That's too far away." },
		[Gadgets.Notices.NoGround] = { "NoGround", "Dummies need open ground to stand on." },
		[Gadgets.Notices.Locked] = { "Locked", "That needs a pass from the Shop." },
	}
	table.insert(
		connections,
		Packets.SandboxNotice.OnClientEvent:Connect(function(code: number)
			local notice = notices[code]
			if notice then
				UIController:Toast(notice[2], "Bad", notice[1])
			end
		end) :: any
	)
	table.insert(
		connections,
		Packets.MultiplayerNotice.OnClientEvent:Connect(function(result: number)
			local text = Multiplayer.ResultText[result]
			if text then
				UIController:Toast(text, if result == Multiplayer.Results.Ok then "Good" else "Bad")
			end
		end) :: any
	)
	local stuntLabels: { [string]: string } = {
		Height = "Big air",
		Bones = "Bone breaker",
		Chain = "Chain KO",
		Combo = "Combo",
		CatchScore = "Catch",
		Juggle = "Juggle",
		FlingHands = "Throw",
		FlingTool = "Launch",
		FlingToy = "Toy launch",
		FlingFlight = "Sky throw",
		Target = "Bullseye",
		PushLaunch = "Push launch",
	}
	local stuntTags: { { Flag: number, Text: string } } = {
		{ Flag = Book.Crowd, Text = "crowd" },
		{ Flag = Book.Late, Text = "late catch" },
		{ Flag = Book.Alive, Text = "alive" },
	}
	table.insert(
		connections,
		Packets.StuntScored.OnClientEvent:Connect(function(index: number, points: number, flags: number)
			local stunt = Progress.Stunts[index]
			if not stunt then
				return
			end
			local detail = "+" .. math.round(points)
			for _, tag in stuntTags do
				if bit32.btest(flags, tag.Flag) then
					detail ..= " · " .. tag.Text
				end
			end
			UIController:HitLine(stuntLabels[stunt.Name] or stunt.Name, detail)
		end) :: any
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			local name = Vide.untrack(modal)
			if name and input.KeyCode == Enum.KeyCode.ButtonB then
				UIController:Close(name)
			end
		end)
	)
	pending = WaitFor.Child(Players.LocalPlayer, "PlayerGui", 15)
		:andThen(function(gui: Instance)
			playerGui = gui
			for name, isOpen in opened do
				if Vide.untrack(isOpen) then
					mount(name)
				end
			end
			mounting = task.spawn(function()
				for name in screens do
					if not unmounts[name] then
						mount(name)
						task.wait()
					end
				end
				mounting = nil
			end)
		end)
		:catch(function(problem: any)
			warn(`[UIController] Screens not mounted; PlayerGui did not load: {tostring(problem)}`)
		end)
end

function UIController.Destroy(_self: any)
	Cue.Bind(nil)
	if stopChatTags then
		stopChatTags()
		stopChatTags = nil
	end
	if pending then
		pending:cancel()
		pending = nil
	end
	if mounting then
		task.cancel(mounting)
		mounting = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if destroyRoot then
		destroyRoot()
		destroyRoot = nil
	end
	for _, unmount in unmounts do
		unmount()
	end
	table.clear(unmounts)
	playerGui = nil
end

return UIController
