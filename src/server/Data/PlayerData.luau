--!strict

export type Flags = { [string]: boolean }
export type Counts = { [string]: number }

export type Data = {
	SchemaVersion: number,
	Cash: number,
	LastSeenAt: number,
	Receipts: { [string]: number },
	Kos: number,
	Stats: { PlaySeconds: number, Score: number, FirstJoin: number },
	Tools: {
		Owned: Flags,
		Fresh: Flags,
		Trials: Counts,
		AllTrial: number,
		Loadout: { string },
	},
	Settings: { [string]: number | boolean },
	Onboarding: { New: boolean, Step: number },
	Milestones: Flags,
	Cosmetics: { Titles: Flags, Skins: Flags },
	Daily: { Day: number, Ids: { string }, Progress: { number }, Claimed: { boolean }, Rerolls: number },
	Calendar: { Days: number, Last: number, Streak: number },
	Gifts: { Day: number, Seconds: number, Claimed: { boolean }, Group: boolean },
	Events: { Charges: Counts, Any: number, FreeDay: number, Starts: number },
	Stunts: {
		Counts: Counts,
		Bests: { [string]: { number } },
		Stickers: Flags,
		Pages: { boolean },
		Week: number,
		WeekFling: number,
	},
	Offers: { Once: Flags, ComebackUnlocked: boolean },
	Ads: { Day: number, Trials: number, Events: number },
	Gifting: { Out: { [string]: { To: number, Item: string } }, In: { [string]: number }, Passes: Flags },
}

local PlayerData = {
	Version = 2,
}

PlayerData.Template = {
	SchemaVersion = 2,
	Cash = 0,
	LastSeenAt = 0,
	Receipts = {},
	Kos = 0,
	Stats = { PlaySeconds = 0, Score = 0, FirstJoin = 0 },
	Tools = { Owned = {}, Fresh = {}, Trials = {}, AllTrial = 0, Loadout = {} },
	Settings = {},
	Onboarding = { New = true, Step = 0 },
	Milestones = {},
	Cosmetics = { Titles = {}, Skins = {} },
	Daily = {
		Day = 0,
		Ids = { "", "", "" },
		Progress = { 0, 0, 0 },
		Claimed = { false, false, false },
		Rerolls = 0,
	},
	Calendar = { Days = 0, Last = 0, Streak = 0 },
	Gifts = { Day = 0, Seconds = 0, Claimed = { false, false, false, false, false }, Group = false },
	Events = { Charges = {}, Any = 0, FreeDay = 0, Starts = 0 },
	Stunts = {
		Counts = {},
		Bests = {},
		Stickers = {},
		Pages = { false, false, false, false, false, false, false, false, false, false },
		Week = 0,
		WeekFling = 0,
	},
	Offers = { Once = {}, ComebackUnlocked = false },
	Ads = { Day = 0, Trials = 0, Events = 0 },
	Gifting = { Out = {}, In = {}, Passes = {} },
} :: Data

type Check = (value: any) -> boolean

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge and value >= 0
end

local function natural(value: any): boolean
	return finite(value) and value % 1 == 0
end

local function boolean(value: any): boolean
	return type(value) == "boolean"
end

local function text(value: any): boolean
	return type(value) == "string" and #value <= 64
end

local function setting(value: any): boolean
	return boolean(value) or type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function map(check: Check): Check
	return function(value: any): boolean
		if type(value) ~= "table" then
			return false
		end
		for key, item in value do
			if type(key) ~= "string" or #key == 0 or #key > 64 or not check(item) then
				return false
			end
		end
		return true
	end
end

local function list(check: Check, limit: number): Check
	return function(value: any): boolean
		if type(value) ~= "table" then
			return false
		end
		local count = 0
		for key, item in value do
			count += 1
			if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or not check(item) then
				return false
			end
		end
		return count == #value and count <= limit
	end
end

local function shape(fields: { [string]: Check }): Check
	return function(value: any): boolean
		if type(value) ~= "table" then
			return false
		end
		for name, check in fields do
			if value[name] ~= nil and not check(value[name]) then
				return false
			end
		end
		return true
	end
end

local flags = map(boolean)

local checks: { [string]: Check } = {
	Cash = natural,
	LastSeenAt = natural,
	Kos = natural,
	Receipts = map(natural),
	Stats = shape({ PlaySeconds = finite, Score = finite, FirstJoin = natural }),
	Tools = shape({
		Owned = flags,
		Fresh = flags,
		Trials = map(finite),
		AllTrial = finite,
		Loadout = list(text, 32),
	}),
	Settings = map(setting),
	Onboarding = shape({ New = boolean, Step = natural }),
	Milestones = flags,
	Cosmetics = shape({ Titles = flags, Skins = flags }),
	Daily = shape({
		Day = natural,
		Ids = list(text, 3),
		Progress = list(finite, 3),
		Claimed = list(boolean, 3),
		Rerolls = natural,
	}),
	Calendar = shape({ Days = natural, Last = natural, Streak = natural }),
	Gifts = shape({ Day = natural, Seconds = finite, Claimed = list(boolean, 8), Group = boolean }),
	Events = shape({ Charges = map(natural), Any = natural, FreeDay = natural, Starts = natural }),
	Stunts = shape({
		Counts = map(finite),
		Bests = map(list(finite, 8)),
		Stickers = flags,
		Pages = list(boolean, 32),
		Week = natural,
		WeekFling = finite,
	}),
	Offers = shape({
		Once = flags,
		ComebackUnlocked = boolean,
		StarterEnds = natural,
		ComebackUntil = natural,
	}),
	Ads = shape({ Day = natural, Trials = natural, Events = natural }),
	Gifting = shape({
		Out = map(shape({ To = natural, Item = text })),
		In = map(natural),
		Passes = flags,
	}),
}

function PlayerData.Validate(data: any): boolean
	if type(data) ~= "table" then
		return false
	end
	local version = data.SchemaVersion
	if version ~= nil and version ~= 1 and version ~= PlayerData.Version then
		return false
	end
	for name, check in checks do
		if data[name] ~= nil and not check(data[name]) then
			return false
		end
	end
	return true
end

function PlayerData.Migrate(data: any)
	if data.SchemaVersion == nil or data.SchemaVersion < 2 then
		data.SchemaVersion = 2
		data.Onboarding = data.Onboarding or { New = false, Step = 0 }
		data.Tools = data.Tools or { Owned = { Bat = true, Medkit = true } }
	end
	local offers = data.Offers
	if offers and (offers.ComebackUntil or 0) > 0 then
		offers.ComebackUnlocked = true
	end
end

return PlayerData
