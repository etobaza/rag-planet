--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Input = require(script.Parent.Parent.Parent.Input)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)
local KeyPill = require(script.Parent.Parent.Parent.Widgets.KeyPill)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)
local State = require(script.Parent.State)

local create = Vide.create

type Entry = {
	Name: string,
	Action: string,
	Glyph: ((device: Input.Device) -> Input.Glyph?)?,
	Icon: () -> string,
	Text: () -> string,
	Shown: (() -> boolean)?,
	High: boolean?,
}

local Legend = {}

local function row(state: State.State, entry: Entry, order: number): GuiObject
	return create("Frame")({
		Name = entry.Name,
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Visible = function()
			return (entry.High == true or state.Walking()) and (entry.Shown == nil or entry.Shown())
		end,
		[1] = {
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			KeyPill({
				Glyph = function()
					local device: Input.Device = state.Device()
					return if entry.Glyph
						then entry.Glyph(device)
						else Input.ActionGlyph(entry.Action, device)
				end,
				Height = 28,
				LayoutOrder = 1,
			}),
			Icon({
				Icon = entry.Icon,
				Size = UDim2.fromOffset(22, 22),
				LayoutOrder = 2,
			}),
			Label({
				Text = entry.Text,
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Heavy,
				Outlined = true,
				Wrapped = false,
				LayoutOrder = 3,
			}),
		},
	})
end

function Legend.Render(state: State.State, layoutOrder: number): GuiObject
	local function family(): string?
		local tool = state.Tool()
		return tool and tool.Family
	end
	local function hands(): boolean
		local current = family()
		return current == nil or current == "Hand"
	end
	local flight = state.Context.Controllers.FlightController
	local function aloft(): boolean
		return flight:IsFlying()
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
	local entries: { Entry } = {
		{
			Name = "Use",
			Action = "Use",
			Icon = function()
				return if state.Holding() then "Release" else State.UseIcon(state.Tool())
			end,
			Text = function()
				if state.Holding() then
					return "Drop"
				end
				local tool = state.Tool()
				return if hands() or not tool then "Grab" else tool.Name
			end,
		},
		{
			Name = "Alt",
			Action = "Alt",
			Icon = function()
				return if state.Holding() then "Throw" else State.AltIcon(state.Tool())
			end,
			Text = altText,
			Shown = function()
				return state.Holding() or not State.Plain(state.Tool())
			end,
		},
		{
			Name = "Talk",
			Action = "Talk",
			Glyph = function(device: Input.Device)
				return Input.KeyGlyph(if device == "Gamepad" then Enum.KeyCode.DPadUp else Enum.KeyCode.T)
			end,
			Icon = function()
				return "Talk"
			end,
			Text = function()
				local talker = state.Context.Controllers.TalkController
				if talker:GetTarget() then
					return "Stop talking"
				end
				local name = state.Context.Controllers.NpcController:DisplayName(talker:GetOffer())
				return if name then `Talk to {name}` else "Talk"
			end,
			Shown = function()
				return state.Device() ~= "Touch"
					and state.Context.Controllers.TalkController:GetOffer() ~= nil
			end,
		},
		{
			Name = "Distance",
			Action = "Distance",
			Glyph = function()
				return { Text = "Wheel" }
			end,
			Icon = function()
				return "Distance"
			end,
			Text = function()
				return "Nearer / farther"
			end,
			Shown = function()
				return state.Holding() and state.Device() == "Keyboard"
			end,
		},
		{
			Name = "Dash",
			Action = "Sprint",
			Glyph = function(device: Input.Device)
				return if device == "Keyboard"
					then Input.KeyGlyph(Enum.KeyCode.LeftShift)
					else Input.ActionGlyph("Sprint", device)
			end,
			Icon = function()
				return "Boost"
			end,
			Text = function()
				return "Hold: fly dash"
			end,
			Shown = aloft,
			High = true,
		},
		{
			Name = "Lift",
			Action = "Lift",
			Glyph = function()
				return { Text = "Space / Ctrl" }
			end,
			Icon = function()
				return "Fly"
			end,
			Text = function()
				return "Up / down"
			end,
			Shown = function()
				return aloft() and state.Device() == "Keyboard"
			end,
			High = true,
		},
		{
			Name = "Fall",
			Action = "Fall",
			Icon = function()
				return if not state.Walking() then "Tumble" elseif state.Ragdolled() then "GetUp" else "Fall"
			end,
			Text = function()
				return if not state.Walking() then "Tumble" elseif state.Ragdolled() then "Get up" else "Fall"
			end,
			High = true,
		},
		{
			Name = "Revive",
			Action = "Revive",
			Icon = function()
				return "Revive"
			end,
			Text = function()
				return "Revive all"
			end,
		},
		{
			Name = "Home",
			Action = "Home",
			Icon = function()
				return "Home"
			end,
			Text = function()
				return "Spawn"
			end,
		},
		{
			Name = "Scan",
			Action = "Scan",
			Icon = function()
				return "Scan"
			end,
			Text = function()
				return "Scan"
			end,
		},
		{
			Name = "Summon",
			Action = "Summon",
			Icon = function()
				return "Summon"
			end,
			Text = function()
				return "Spawn dummy"
			end,
			Shown = function()
				return Input.ActionKey("Summon", state.Device()) ~= nil
			end,
		},
	}
	local children: { any } = {
		create("UIListLayout")({
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, entry in entries do
		table.insert(children, row(state, entry, index))
	end
	return create("Frame")({
		Name = "Legend",
		Size = UDim2.fromOffset(240, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = layoutOrder,
		Visible = function()
			return state.Device() ~= "Touch" and (state.Walking() or aloft())
		end,
		[1] = children,
	})
end

return Legend
