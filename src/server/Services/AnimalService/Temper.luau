--!strict

export type Rule = {
	Act: string?,
	Fear: number,
	Anger: number,
	Interest: number,
	Joy: number,
	Big: string?,
	At: number,
}

export type Profile = {
	Threshold: number,
	Habit: number,
	HabitLife: number,
	Calm: number,
	Cool: number,
	Bored: number,
	Settle: number,
	Rules: { [string]: Rule },
}

export type Mood = { Name: string, Drive: string, Above: number, Recent: number? }

export type Mind = {
	Fear: number,
	Anger: number,
	Interest: number,
	Joy: number,
	At: number,
	Spike: number,
	Habits: { [string]: number },
	HabitAt: { [string]: number },
	Mood: string,
	ReactAt: number,
	Strength: number,
	Focus: Vector3?,
	FocusScore: number,
	FocusAt: number,
}

local Temper = {}
local carry = 0.6
local spike = 0.12
local keep = 0.75
local same = 2.5
local steal = 1.25

local function fade(value: number, halfLife: number, dt: number): number
	return value * 0.5 ^ (dt / math.max(halfLife, 1e-3))
end

function Temper.New(now: number): Mind
	return {
		Fear = 0,
		Anger = 0,
		Interest = 0,
		Joy = 0,
		At = now,
		Spike = -math.huge,
		Habits = {},
		HabitAt = {},
		Mood = "Calm",
		ReactAt = -math.huge,
		Strength = 0,
		Focus = nil,
		FocusScore = 0,
		FocusAt = -math.huge,
	}
end

function Temper.Decay(mind: Mind, profile: Profile, now: number)
	local dt = now - mind.At
	if dt <= 0 then
		return
	end
	mind.At = now
	mind.Fear = fade(mind.Fear, profile.Calm, dt)
	mind.Anger = fade(mind.Anger, profile.Cool, dt)
	mind.Interest = fade(mind.Interest, profile.Bored, dt)
	mind.Joy = fade(mind.Joy, profile.Settle, dt)
end

function Temper.Habit(mind: Mind, profile: Profile, kind: string, now: number): number
	local level = mind.Habits[kind]
	if not level then
		return 0
	end
	local faded = fade(level, profile.HabitLife, now - (mind.HabitAt[kind] or now))
	if faded < 0.01 then
		mind.Habits[kind], mind.HabitAt[kind] = nil, nil
		return 0
	end
	return faded
end

function Temper.Attenuate(loud: number, reach: number, distance: number): number
	if distance >= reach or reach <= 0 then
		return 0
	end
	local share = 1 - math.max(distance, 0) / reach
	return loud * share * share
end

local function drive(mind: Mind, name: string): number
	if name == "Fear" then
		return mind.Fear
	elseif name == "Anger" then
		return mind.Anger
	elseif name == "Joy" then
		return mind.Joy
	end
	return mind.Interest
end

function Temper.Mood(mind: Mind, moods: { Mood }, now: number): string
	for _, mood in moods do
		local above = if mood.Name == mind.Mood then mood.Above * keep else mood.Above
		local recent = mood.Recent
		if drive(mind, mood.Drive) >= above and (not recent or now - mind.Spike <= recent) then
			mind.Mood = mood.Name
			return mood.Name
		end
	end
	mind.Mood = "Calm"
	return "Calm"
end

function Temper.Perceive(
	mind: Mind,
	profile: Profile,
	rule: Rule,
	kind: string,
	intensity: number,
	now: number,
	gap: number,
	bump: number
): (string?, number)
	Temper.Decay(mind, profile, now)
	local level = Temper.Habit(mind, profile, kind, now)
	local felt = intensity * (1 - level)
	mind.Habits[kind] = level + (1 - level) * profile.Habit * math.min(1, intensity)
	mind.HabitAt[kind] = now
	local sense = 1
		+ (if rule.Fear > 0 then mind.Fear * carry else 0)
		+ (if rule.Anger > 0 then mind.Anger * carry else 0)
	local strength = felt * sense
	mind.Fear = math.clamp(mind.Fear + rule.Fear * strength, 0, 1)
	mind.Anger = math.clamp(mind.Anger + rule.Anger * strength, 0, 1)
	mind.Interest = math.clamp(mind.Interest + rule.Interest * strength, 0, 1)
	mind.Joy = math.clamp(mind.Joy + rule.Joy * strength, 0, 1)
	if rule.Fear * strength >= spike then
		mind.Spike = now
	end
	local act = if rule.Big and strength >= rule.At then rule.Big else rule.Act
	if not act or strength < profile.Threshold then
		return nil, strength
	end
	local lingering = mind.Strength * 0.5 ^ ((now - mind.ReactAt) / math.max(gap, 1e-3))
	if now - mind.ReactAt < gap and strength < lingering + bump then
		return nil, strength
	end
	mind.ReactAt, mind.Strength = now, strength
	return act, strength
end

function Temper.Held(mind: Mind, now: number, hold: number): number
	if not mind.Focus then
		return 0
	end
	return mind.FocusScore * 0.5 ^ ((now - mind.FocusAt) / math.max(hold, 1e-3))
end

function Temper.Focus(mind: Mind, point: Vector3, score: number, now: number, hold: number): boolean
	local current = Temper.Held(mind, now, hold)
	local focus = mind.Focus
	if focus and (point - focus).Magnitude < same then
		mind.Focus = point
		mind.FocusScore = math.max(current, score)
		mind.FocusAt = now
		return false
	end
	if score < 0.05 or score < current * steal then
		return false
	end
	mind.Focus, mind.FocusScore, mind.FocusAt = point, score, now
	return true
end

function Temper.Unfocus(mind: Mind, now: number, hold: number): boolean
	if mind.Focus and Temper.Held(mind, now, hold) < 0.05 then
		mind.Focus, mind.FocusScore = nil, 0
		return true
	end
	return false
end

return Temper
