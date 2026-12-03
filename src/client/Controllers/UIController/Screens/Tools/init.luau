--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Progress = require(ReplicatedStorage.Config.Progress)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Input = require(script.Parent.Parent.Input)
local Requests = require(script.Parent.Parent.Requests)
local Types = require(script.Parent.Parent.Types)
local UsePasses = require(script.Parent.Parent.UsePasses)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Tabs = require(script.Parent.Parent.Widgets.Tabs)
local Card = require(script.Card)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

local tabs = { "Melee", "Guns", "Throw", "Power", "Medic", "Paid" }
local tabIcons = {
	Melee = "TabMelee",
	Guns = "TabGuns",
	Throw = "TabThrow",
	Power = "TabPower",
	Medic = "TabMedic",
	Paid = "TabPaid",
}
local labels = { Paid = "Robux" }
local tint = ColorSequence.new(Color3.fromRGB(179, 32, 58), Color3.fromRGB(142, 21, 41))

local ToolsScreen: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local sandbox = context.Controllers.SandboxController
		local ui = context.Controllers.UIController
		local device = Input.UseDevice()
		local tab = Vide.source("Melee")
		local appear = Vide.source(0)
		local view = Vide.source(0)
		local kos = context.Data({ "Kos" })
		local owned = context.Data({ "Tools", "Owned" })
		local trials = context.Data({ "Tools", "Trials" })
		local allTrial = context.Data({ "Tools", "AllTrial" })
		local passes = UsePasses()
		local scroller: ScrollingFrame? = nil

		Vide.effect(function()
			tab()
			if context.IsOpen() then
				appear(Vide.untrack(appear) + 1)
			end
		end)

		local function count(): number
			local value = kos()
			return if type(value) == "number" then value else 0
		end
		local function isOwned(key: string): boolean
			if GameConfig.UnlockAll then
				return true
			end
			local flags = owned()
			if type(flags) == "table" and flags[key] == true then
				return true
			end
			local trialMap = trials()
			if type(trialMap) == "table" and (trialMap[key] or 0) > 0 then
				return true
			end
			local tool = Tools.ByKey[key]
			if tool and Ladder.PassTool(passes(), key, tool.Family) then
				return true
			end
			if Progress.RobuxOnly[key] ~= nil then
				return false
			end
			local trialAll = allTrial()
			return Progress.Unlocks[key] == 0 or (type(trialAll) == "number" and trialAll > 0)
		end
		local function slotOf(key: string): number?
			local tool = Tools.ByKey[key]
			for slot, id in sandbox:GetLoadout() do
				if slot > 1 and tool and id == tool.Id then
					return slot
				end
			end
			return nil
		end

		local function ownedStat(): string
			local total = 0
			local have = 0
			for _, tool in Tools.List do
				if tool.Family ~= "Hand" then
					total += 1
					if isOwned(tool.Key) then
						have += 1
					end
				end
			end
			return `{have}/{total} owned`
		end

		local actions: Card.Actions = {
			Kos = count,
			Owned = isOwned,
			Slot = slotOf,
			Active = context.IsOpen,
			Appear = function()
				return appear()
			end,
			Gamepad = function()
				return device() == "Gamepad"
			end,
			Equip = function(tool: Tools.Tool)
				local loadout = Vide.untrack(function()
					return sandbox:GetLoadout()
				end)
				for slot = 2, Progress.LoadoutSlots do
					if (loadout[slot] or 0) == 0 then
						sandbox:SetLoadout(slot, tool.Id)
						return
					end
				end
				ui:Toast("Hotbar is full. Unequip a tool first.", "Bad")
			end,
			Unequip = function(tool: Tools.Tool)
				local slot = Vide.untrack(function()
					return slotOf(tool.Key)
				end)
				if slot then
					sandbox:SetLoadout(slot, 0)
				end
			end,
			Move = function(tool: Tools.Tool, step: number)
				local loadout = Vide.untrack(function()
					return sandbox:GetLoadout()
				end)
				local slot = Vide.untrack(function()
					return slotOf(tool.Key)
				end)
				if not slot then
					return
				end
				local other = slot + step
				if other < 2 or other > Progress.LoadoutSlots then
					return
				end
				sandbox:SetLoadout(other, tool.Id)
				sandbox:SetLoadout(slot, loadout[other] or 0)
			end,
			Buy = function(tool: Tools.Tool)
				local pass = Progress.RobuxOnly[tool.Key]
				local bought = if pass and pass ~= ""
					then Requests.Buy("Pass", pass)
					elseif pass == "" then Requests.Buy("Product", `Tool.{tool.Key}`)
					else Requests.Buy("Product", `Skip.{tool.Key}`)
				if not bought then
					ui:Toast("This purchase isn't available yet.", "Bad")
				end
			end,
			Visible = function(frame: GuiObject): () -> boolean
				return function()
					view()
					tab()
					local scroll = scroller
					local cell = frame.Parent
					if
						not context.IsOpen()
						or not scroll
						or not (cell and cell:IsA("GuiObject") and cell.Visible)
					then
						return false
					end
					local top = scroll.AbsolutePosition.Y
					local bottom = top + scroll.AbsoluteSize.Y
					local y = frame.AbsolutePosition.Y
					return y + frame.AbsoluteSize.Y > top and y < bottom
				end
			end,
		}

		local ordered = table.clone(Tools.List)
		table.sort(ordered, function(a, b)
			local ka = Progress.Unlocks[a.Key] or math.huge
			local kb = Progress.Unlocks[b.Key] or math.huge
			if ka ~= kb then
				return ka < kb
			end
			return a.Id < b.Id
		end)

		local function page(name: string): GuiObject
			local cards: { any } = {
				create("UIGridLayout")({
					CellSize = UDim2.new(1 / 3, -6, 0, 232),
					CellPadding = UDim2.fromOffset(8, 8),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				create("UIPadding")({ PaddingRight = UDim.new(0, 8) }),
			}
			for index, tool in ordered do
				if tool.Family ~= "Hand" and Card.Tab(tool) == name then
					table.insert(
						cards,
						create("Frame")({
							Name = tool.Key,
							LayoutOrder = index,
							BackgroundTransparency = 1,
							[1] = { Card.Render(tool, actions, index) },
						})
					)
				end
			end
			local grid = create("ScrollingFrame")({
				Name = name,
				Position = UDim2.fromOffset(160, 0),
				Size = UDim2.new(1, -160, 1, 0),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 6,
				ScrollBarImageTransparency = 0.45,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				[1] = cards,
			}) :: ScrollingFrame
			scroller = grid
			local function bump()
				view(Vide.untrack(view) + 1)
			end
			Vide.cleanup(grid:GetPropertyChangedSignal("CanvasPosition"):Connect(bump))
			Vide.cleanup(grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(bump))
			task.defer(bump)
			return grid
		end

		local cached = Vide.source(false)
		local release: thread? = nil
		Vide.effect(function()
			if release then
				task.cancel(release)
				release = nil
			end
			if context.IsOpen() then
				cached(true)
			else
				release = task.delay(Theme.Motion.CacheSeconds, function()
					release = nil
					cached(false)
				end)
			end
		end)
		Vide.cleanup(function()
			if release then
				task.cancel(release)
			end
		end)
		Vide.effect(function()
			context.IsOpen()
			task.defer(function()
				view(Vide.untrack(view) + 1)
			end)
		end)
		local pages: { [string]: (present: () -> boolean) -> GuiObject } = {}
		for _, name in tabs do
			pages[name] = function()
				return page(name)
			end
		end
		local grid = Vide.switch(function(): string?
			return if cached() then tab() else nil
		end)(pages)

		return Modal({
			Context = context,
			Title = "Tools",
			Icon = "Tools",
			Tint = tint,
			Size = Vector2.new(720, 400),
			Stat = ownedStat,
			Children = {
				Tabs({
					Tabs = tabs,
					Labels = labels,
					Icons = tabIcons,
					Selected = function()
						return tab()
					end,
					Select = function(name: string)
						tab(name)
					end,
					Vertical = true,
					Size = UDim2.new(0, 148, 1, 0),
				}),
				grid,
			},
		})
	end,
}

return ToolsScreen
