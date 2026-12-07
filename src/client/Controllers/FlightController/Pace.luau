--!strict

local UserInputService = game:GetService("UserInputService")

local Pace = { Scale = 1, Rush = 0 }
local smooth = 1 / 60
local settings = UserSettings():GetService("UserGameSettings")
local frame, seen, due = 0, -1, 0

function Pace.Tier(): number
	local level = settings.SavedQualityLevel.Value
	if level == 0 then
		return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 1 else 2
	end
	return if level <= 3 then 1 elseif level <= 7 then 2 else 3
end

function Pace.Step(dt: number, focused: boolean)
	frame += 1
	if not focused then
		return
	end
	smooth += (math.min(dt, 0.1) - smooth) * 0.05
	if smooth > 1 / 40 then
		Pace.Scale = math.max(0.25, Pace.Scale * 0.985)
	elseif smooth < 1 / 54 then
		Pace.Scale = math.min(1, Pace.Scale * 1.004)
	end
end

function Pace.Slice(seconds: number): number
	return seconds * math.clamp(smooth * 60, 0.5, 2)
end

function Pace.Pause(seconds: number)
	local opened = seen
	if frame == opened then
		if os.clock() < due then
			return
		end
		task.wait()
		if seen ~= opened and seen == frame then
			return
		end
	end
	seen, due = frame, os.clock() + math.max(Pace.Slice(seconds), Pace.Rush)
end

return Pace
