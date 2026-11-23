--!strict

local UserInputService = game:GetService("UserInputService")

local Pace = { Scale = 1 }
local smooth = 1 / 60
local settings = UserSettings():GetService("UserGameSettings")

function Pace.Tier(): number
	local level = settings.SavedQualityLevel.Value
	if level == 0 then
		return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 1 else 2
	end
	return if level <= 3 then 1 elseif level <= 7 then 2 else 3
end

function Pace.Step(dt: number)
	smooth += (math.min(dt, 0.1) - smooth) * 0.05
	if smooth > 1 / 40 then
		Pace.Scale = math.max(0.25, Pace.Scale * 0.985)
	elseif smooth < 1 / 54 then
		Pace.Scale = math.min(1, Pace.Scale * 1.004)
	end
end

return Pace
