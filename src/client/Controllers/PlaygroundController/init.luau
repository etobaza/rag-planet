--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Captions = require(script.Captions)
local Readouts = require(script.Readouts)
local Smoulder = require(script.Smoulder)

local PlaygroundController = { Name = "PlaygroundController" }
local captionTag = "SandboxCaption"
local newsSeconds = 8
local controllers: { [string]: any } = {}
local connections: { RBXScriptConnection } = {}
local captioned: { [Instance]: RBXScriptConnection } = {}
local watched: { [Model]: { RBXScriptConnection } } = {}
local news = Vide.source("")
local stopHeadlines: (() -> ())? = nil
local alive = false

local routes: { [string]: (model: Model) -> () } = {
	Score = Readouts.Score,
	Number = Readouts.Number,
	Smoking = Smoulder.Refresh,
	Wrecked = Smoulder.Refresh,
	Explosive = Smoulder.Refresh,
	Health = Smoulder.Refresh,
}

local function report(target: Instance, text: string, at: number)
	if target:GetAttribute("Npc") == nil or workspace:GetServerTimeNow() - at > newsSeconds then
		return
	end
	local npcs = controllers.NpcController
	local name = if npcs then npcs:DisplayName(target) else nil
	news(if name then `{name}: {text}` else text)
end

local function caption(target: Instance)
	local text, at = target:GetAttribute("Caption"), target:GetAttribute("CaptionAt")
	if type(text) == "string" and type(at) == "number" then
		Captions.Show(target, text, at)
		report(target, text, at)
	end
end

local function addCaptioned(target: Instance)
	if captioned[target] then
		return
	end
	captioned[target] = target:GetAttributeChangedSignal("CaptionAt"):Connect(function()
		caption(target)
	end)
	caption(target)
end

local function removeCaptioned(target: Instance)
	local connection = captioned[target]
	if connection then
		captioned[target] = nil
		connection:Disconnect()
	end
	Captions.Forget(target)
end

local function unwatch(model: Model)
	local list = watched[model]
	if not list then
		return
	end
	watched[model] = nil
	for _, connection in list do
		connection:Disconnect()
	end
	Readouts.Forget(model)
	Smoulder.Forget(model)
end

local function watch(model: Model): { RBXScriptConnection }
	local existing = watched[model]
	if existing then
		return existing
	end
	local list = {
		model.AttributeChanged:Connect(function(name: string)
			local route = routes[name]
			if route then
				route(model)
			end
		end),
	}
	watched[model] = list
	Readouts.Score(model)
	Readouts.Number(model)
	Smoulder.Refresh(model)
	return list
end

local function adopt(child: Instance)
	if not child:IsA("Model") then
		return
	end
	local list = watch(child)
	for _, inner in child:GetChildren() do
		if inner:IsA("Model") then
			watch(inner)
		end
	end
	table.insert(
		list,
		child.ChildAdded:Connect(function(inner: Instance)
			if inner:IsA("Model") then
				watch(inner)
			end
		end)
	)
	table.insert(
		list,
		child.ChildRemoved:Connect(function(inner: Instance)
			if inner:IsA("Model") then
				unwatch(inner)
			end
		end)
	)
end

local function release(child: Instance)
	if not child:IsA("Model") then
		return
	end
	for inner in watched do
		if inner.Parent == child then
			unwatch(inner)
		end
	end
	unwatch(child)
end

local function follow(folder: Instance)
	table.insert(connections, folder.ChildAdded:Connect(adopt))
	table.insert(connections, folder.ChildRemoved:Connect(release))
	for _, child in folder:GetChildren() do
		adopt(child)
	end
end

local function headlines()
	local events = controllers.EventController
	if not events then
		return
	end
	stopHeadlines = Vide.root(function()
		Vide.effect(function()
			local list = events:Headlines()
			local latest = list[1]
			if type(latest) == "string" and latest ~= "" then
				news(latest)
			end
		end)
	end)
end

function PlaygroundController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function PlaygroundController.Start(_self: any)
	alive = true
	Smoulder.Bind(controllers.FxController)
	headlines()
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		if not alive then
			return
		end
		Captions.Start(playerGui)
		table.insert(connections, CollectionService:GetInstanceAddedSignal(captionTag):Connect(addCaptioned))
		table.insert(
			connections,
			CollectionService:GetInstanceRemovedSignal(captionTag):Connect(removeCaptioned)
		)
		for _, target in CollectionService:GetTagged(captionTag) do
			addCaptioned(target)
		end
		local sandbox = workspace:WaitForChild("Sandbox")
		local playground = sandbox:WaitForChild("Playground")
		if alive then
			follow(playground)
		end
	end)
end

function PlaygroundController.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for target in captioned do
		removeCaptioned(target)
	end
	for model in watched do
		unwatch(model)
	end
	if stopHeadlines then
		stopHeadlines()
		stopHeadlines = nil
	end
	Captions.Destroy()
	Readouts.Clear()
	Smoulder.Clear()
end

function PlaygroundController.GetNews(_self: any): string
	return news()
end

return PlaygroundController
