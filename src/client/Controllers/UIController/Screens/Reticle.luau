--!strict

local Types = require(script.Parent.Parent.Types)
local Crosshair = require(script.Parent.Hud.Crosshair)
local State = require(script.Parent.Hud.State)

local Reticle: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Insets = Enum.ScreenInsets.None,
	Render = function(context: Types.Context): GuiObject
		return Crosshair.Render(State.New(context))
	end,
}

return Reticle
