--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Animals = require(ReplicatedStorage.Config.Animals)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Button = require(script.Parent.Parent.Widgets.Button)
local Modal = require(script.Parent.Parent.Widgets.Modal)

local create = Vide.create

local commands = {
	{ Name = "Pet", Key = Animals.Commands.Pet, Icon = "PetStroke" },
	{ Name = "Play", Key = Animals.Commands.Play, Icon = "PetPlay" },
	{ Name = "Call", Key = Animals.Commands.Call, Icon = "Wave" },
	{ Name = "Sit", Key = Animals.Commands.Sit, Icon = "PetSit" },
	{ Name = "Lie down", Key = Animals.Commands.Lie, Icon = "Sleep" },
}

local Pet: Types.Screen = {
	Layer = "Hud",
	Order = 1,
	Render = function(context: Types.Context): GuiObject
		local animals = context.Controllers.AnimalController
		local buttons: { any } = {
			create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		}
		for order, entry in commands do
			table.insert(
				buttons,
				Button({
					Name = entry.Name,
					Text = entry.Name,
					Icon = entry.Icon,
					Style = if order == 1 then "Primary" else "Secondary",
					Size = UDim2.new(1, 0, 0, 54),
					LayoutOrder = order,
					Activated = function()
						context.Close(context.Name)
						animals:Command(entry.Key)
					end,
				})
			)
		end
		return Modal({
			Context = context,
			Title = function()
				return animals:GetPet() or "Pet"
			end,
			Icon = "Paw",
			Size = Vector2.new(250, 400),
			Docked = true,
			Children = buttons,
		})
	end,
}

return Pet
