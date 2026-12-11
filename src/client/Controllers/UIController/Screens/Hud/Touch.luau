--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Parent.Theme)
local RoundButton = require(script.Parent.Parent.Parent.Widgets.RoundButton)
local State = require(script.Parent.State)

local create = Vide.create

type Spec = {
	Name: string,
	Pressed: ((down: boolean) -> ())?,
	Activated: (() -> ())?,
	Active: (() -> boolean)?,
	Icon: () -> string,
	Text: () -> string,
	Small: { number },
	Large: { number },
	Shown: () -> boolean,
}

local Touch = {}

local function watchJump(anchor: Vide.Source<Vector2?>, root: GuiObject)
	local player = Players.LocalPlayer
	if not player then
		return
	end
	local connections: { RBXScriptConnection } = {}
	local thread = task.spawn(function()
		local playerGui = player:WaitForChild("PlayerGui")
		local touchGui = playerGui:WaitForChild("TouchGui", math.huge)
		local frame = touchGui:WaitForChild("TouchControlFrame")
		local jump = frame:WaitForChild("JumpButton") :: GuiObject
		local function update()
			anchor(jump.AbsolutePosition + jump.AbsoluteSize / 2 - root.AbsolutePosition)
		end
		update()
		table.insert(connections, jump:GetPropertyChangedSignal("AbsolutePosition"):Connect(update))
		table.insert(connections, jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(update))
		table.insert(connections, root:GetPropertyChangedSignal("AbsolutePosition"):Connect(update))
	end)
	Vide.cleanup(function()
		task.cancel(thread)
		for _, connection in connections do
			connection:Disconnect()
		end
	end)
end

function Touch.Cluster(state: State.State): GuiObject
	local context = state.Context
	local anchor = Vide.source(nil :: Vector2?)
	local flight = context.Controllers.FlightController
	local function small(): boolean
		local size = context.Size()
		return math.min(size.X, size.Y) <= 500
	end
	local function centre(): Vector2
		local found = anchor()
		if found then
			return found
		end
		local size = context.Size()
		return if small() then size - Vector2.new(60, 55) else size - Vector2.new(110, 150)
	end
	local function family(): string?
		local tool = state.Tool()
		return tool and tool.Family
	end
	local function hands(): boolean
		local current = family()
		return current == nil or current == "Hand"
	end
	local function gun(): boolean
		local current = family()
		return current == "Gun" or current == "Launcher" or current == "Beam"
	end
	local function free(): boolean
		return state.Walking() and not state.Holding()
	end
	local function holding(): boolean
		return state.Walking() and state.Holding()
	end
	local function high(): boolean
		return not state.Walking()
	end
	local function tumbling(): boolean
		local phase = flight:GetReadout()
		return phase == "TUMBLING"
	end
	local function altText(): string
		local tool = state.Tool()
		return if state.Holding()
			then "Throw"
			elseif hands() then "Push"
			elseif tool and tool.Zoom >= 3 then "Scope"
			elseif tool and tool.Key == "Crowbar" then "Pry"
			elseif tool and tool.Key == "Shovel" then "Dig"
			else "Aim"
	end
	local specs: { Spec } = {
		{
			Name = "Fire",
			Pressed = function(down: boolean)
				local gadgets = state.Context.Controllers.GadgetController
				if down and gadgets:GetMode() ~= 0 then
					gadgets:Click()
					return
				end
				state.Sandbox:Use(down)
			end,
			Icon = function()
				return State.UseIcon(state.Tool())
			end,
			Text = function()
				return if hands() then "Grab" elseif gun() then "Fire" else "Use"
			end,
			Small = { -71, -71, 74 },
			Large = { -95, -97, 104 },
			Shown = free,
		},
		{
			Name = "Second",
			Pressed = function(down: boolean)
				state.Sandbox:Alt(down)
			end,
			Icon = function()
				return "Throw"
			end,
			Text = function()
				return "Throw"
			end,
			Small = { -71, -71, 66 },
			Large = { -95, -97, 90 },
			Shown = holding,
		},
		{
			Name = "Aim",
			Pressed = function(down: boolean)
				if not state.Sandbox:CanSight() then
					state.Sandbox:Alt(down)
				elseif down then
					state.Sandbox:Alt(not state.Sandbox:IsSighted())
				end
			end,
			Active = function()
				return state.Sandbox:IsSighted()
			end,
			Icon = function()
				return State.AltIcon(state.Tool())
			end,
			Text = altText,
			Small = { -64, -143, 62 },
			Large = { -64, -143 * 1.33, 84 },
			Shown = function()
				return free() and not State.Plain(state.Tool())
			end,
		},
		{
			Name = "Run",
			Activated = function()
				if flight:IsFlying() then
					flight:CycleDash()
				else
					state.Sandbox:Sprint()
				end
			end,
			Active = function()
				return if flight:IsFlying() then flight:GetGear() > 0 else state.Sandbox:IsSprinting()
			end,
			Icon = function()
				return if flight:IsFlying() then "Boost" else "Run"
			end,
			Text = function()
				local gear = flight:GetGear()
				return if not flight:IsFlying() then "Run" elseif gear > 0 then `Dash {gear}` else "Dash"
			end,
			Small = { -69, 0, 60 },
			Large = { -92, 0, 80 },
			Shown = function()
				return true
			end,
		},
		{
			Name = "Fall",
			Activated = function()
				if high() then
					flight:Tumble()
				else
					state.Sandbox:Fall()
				end
			end,
			Icon = function()
				return if high() then "Tumble" elseif state.Ragdolled() then "GetUp" else "Fall"
			end,
			Text = function()
				return if high()
					then (if tumbling() then "Up" else "Tumble")
					elseif state.Ragdolled() then "Up"
					else "Fall"
			end,
			Small = { 0, -69, 60 },
			Large = { 0, -92, 74 },
			Shown = function()
				return true
			end,
		},
		{
			Name = "Talk",
			Activated = function()
				state.Context.Controllers.TalkController:Toggle()
			end,
			Active = function()
				return state.Context.Controllers.TalkController:GetTarget() ~= nil
			end,
			Icon = function()
				return "Talk"
			end,
			Text = function()
				return "Talk"
			end,
			Small = { -138, 0, 56 },
			Large = { -178, 0, 70 },
			Shown = function()
				return free() and state.Context.Controllers.TalkController:GetOffer() ~= nil
			end,
		},
		{
			Name = "Near",
			Pressed = function(down: boolean)
				state.Sandbox:Nearer(down)
			end,
			Icon = function()
				return "Nearer"
			end,
			Text = function()
				return "Near"
			end,
			Small = { -143, -75, 60 },
			Large = { -169, -36, 74 },
			Shown = holding,
		},
		{
			Name = "Far",
			Pressed = function(down: boolean)
				state.Sandbox:Farther(down)
			end,
			Icon = function()
				return "Farther"
			end,
			Text = function()
				return "Far"
			end,
			Small = { -143, -143, 60 },
			Large = { -185, -120, 74 },
			Shown = holding,
		},
	}
	local buttons: { GuiObject } = {}
	for _, spec in specs do
		table.insert(
			buttons,
			RoundButton({
				Name = spec.Name,
				Icon = spec.Icon,
				Text = spec.Text,
				Pressed = spec.Pressed,
				Activated = spec.Activated,
				Active = spec.Active,
				Diameter = function()
					return if small() then spec.Small[3] else spec.Large[3]
				end,
				Position = function()
					local offset = if small() then spec.Small else spec.Large
					local point = centre() + Vector2.new(offset[1], offset[2])
					return UDim2.fromOffset(point.X, point.Y)
				end,
				Visible = spec.Shown,
			})
		)
	end
	local root = create("Frame")({
		Name = "TouchCluster",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return state.Device() == "Touch"
				and (state.Walking() or flight:IsFlying())
				and not context.Controllers.VehicleController:IsRiding()
		end,
		[1] = buttons,
	})
	watchJump(anchor, root)
	return root
end

function Touch.Row(state: State.State, layoutOrder: number): GuiObject
	local sandbox = state.Sandbox
	local slowButton = state.Context.Data({ "Settings", "SlowButton" })
	local entries: { { any } } = {
		{
			"Revive",
			"Revive",
			"Revive",
			function()
				sandbox:Revive()
			end,
		},
		{
			"Home",
			"Home",
			"Spawn",
			function()
				sandbox:Home()
			end,
		},
		{
			"Scan",
			"Scan",
			"Scan",
			function()
				sandbox:Scan()
			end,
		},
		{
			"Dummies",
			"Summon",
			"Dummy",
			function()
				state.Ui:Toggle("Dummies")
			end,
		},
		{
			"Slow",
			"Slow",
			"Slow",
			function()
				local gadgets = state.Context.Controllers.GadgetController
				gadgets:SetSlow(not gadgets:GetTime(), nil)
			end,
			function()
				return slowButton() ~= false
			end,
			function()
				return state.Context.Controllers.GadgetController:IsSlow()
			end,
		},
		{
			"View",
			"View",
			"View",
			function()
				sandbox:View()
			end,
			nil,
			function()
				return sandbox:IsFirstPerson()
			end,
		},
	}
	local children: { any } = {
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, Theme.Spacing.Small),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, entry in entries do
		table.insert(
			children,
			RoundButton({
				Name = entry[1],
				Icon = entry[2],
				Text = entry[3],
				Activated = entry[4],
				Visible = entry[5],
				Active = entry[6],
				Diameter = 62,
				AnchorPoint = Vector2.new(0, 0),
				LayoutOrder = index,
			})
		)
	end
	return create("Frame")({
		Name = "RoundRow",
		Size = UDim2.fromOffset(0, 62),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		LayoutOrder = layoutOrder,
		Visible = function()
			return state.Device() == "Touch" and state.Walking()
		end,
		[1] = children,
	})
end

return Touch
