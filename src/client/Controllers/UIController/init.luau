--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local WaitFor = require(ReplicatedStorage.Packages.WaitFor)
local Theme = require(script.Theme)
local Types = require(script.Types)

local screens: { [string]: Types.Screen } = {
	FlightDeck = require(script.Screens.FlightDeck),
	LensDust = require(script.Screens.LensDust),
}

local UIController = { Name = "UIController" }
local registry: { [string]: any } = {}
local opened: { [string]: Vide.Source<boolean> } = {}
local unmounts: { [string]: () -> () } = {}
local tweens: { [string]: VideRipple.Tween<number> } = {}
local playerGui: Instance? = nil
local pending: any = nil
local mounting: thread? = nil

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

local function mount(name: string)
	local screen = screens[name]
	local parent = playerGui
	if unmounts[name] or not parent then
		return
	end
	local isOpen = opened[name]
	local ok, result = pcall(Vide.root, function()
		local progress, tween = VideRipple.useTween(if isOpen() then 1 else 0, {
			duration = Theme.Motion.ScreenSeconds,
			easing = "quadOut",
		})
		Vide.effect(function()
			tween:setGoal(if isOpen() then 1 else 0)
		end)
		tweens[name] = tween
		Vide.cleanup(function()
			tweens[name] = nil
		end)
		local gui = Vide.create("ScreenGui")({
			Name = name,
			DisplayOrder = Theme.DisplayOrder[screen.Layer],
			ScreenInsets = screen.Insets or Theme.Insets[screen.Layer],
			ClipToDeviceSafeArea = false,
			Enabled = function()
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
		}
		screen.Render(context).Parent = gui
	end)
	if ok then
		unmounts[name] = result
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

function UIController.Start(_self: any)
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
	if pending then
		pending:cancel()
		pending = nil
	end
	if mounting then
		task.cancel(mounting)
		mounting = nil
	end
	for _, unmount in unmounts do
		unmount()
	end
	table.clear(unmounts)
	playerGui = nil
end

return UIController
