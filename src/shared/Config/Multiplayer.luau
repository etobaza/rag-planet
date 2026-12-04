--!strict

export type Option = {
	Name: string,
	Bit: number,
	Label: string,
	Icon: string,
	Default: boolean,
	Forces: string?,
}

local options: { Option } = {
	{ Name = "FriendsOnly", Bit = 1, Label = "Friends only", Icon = "Lock", Default = true },
	{
		Name = "Fighters",
		Bit = 2,
		Label = "Fighters",
		Icon = "Fighters",
		Default = false,
		Forces = "Fighters",
	},
	{ Name = "Armed", Bit = 4, Label = "Armed dummies", Icon = "Armed", Default = false, Forces = "Armed" },
	{
		Name = "FightBack",
		Bit = 8,
		Label = "Dummies fight back",
		Icon = "FightBack",
		Default = false,
		Forces = "FightBack",
	},
	{ Name = "FriendlyFire", Bit = 16, Label = "Friendly fire", Icon = "Pvp", Default = false },
}

local bits: { [string]: number } = { Room = 32 }
local defaults = bits.Room
local choices = 0
for _, option in options do
	table.freeze(option)
	bits[option.Name] = option.Bit
	choices += option.Bit
	if option.Default then
		defaults += option.Bit
	end
end

local results = table.freeze({
	Ok = 1,
	Busy = 2,
	Limit = 3,
	Studio = 4,
	Invalid = 5,
	NotFound = 6,
	Full = 7,
	Here = 8,
	Failed = 9,
	Flooded = 10,
	Alone = 11,
	Only = 12,
})

return table.freeze({
	MaxPlayers = 6,
	CodeLength = 6,
	CodeAlphabet = "BCDFGHJKMNPQRSTVWXYZ23456789",
	HeartbeatSeconds = 45,
	ExpirySeconds = 120,
	TouchSeconds = 5,
	ListRows = 50,
	ListSeconds = 20,
	FriendCap = 20,
	FriendSeconds = 15,
	TeleportTries = 3,
	RetrySeconds = 2,
	FloodSeconds = 10,
	TravelSeconds = 30,
	LaunchSeconds = 10,
	NameLength = 40,
	Options = table.freeze(options),
	Bits = table.freeze(bits),
	Choices = choices,
	Mask = choices + bits.Room,
	RoomDefaults = defaults,
	Sorts = table.freeze({ "Nearest", "Fullest", "Newest", "Oldest" }),
	Actions = table.freeze({ Quick = 1, Make = 2, Join = 3, Leave = 4 }),
	Results = results,
	ResultText = table.freeze({
		[results.Ok] = "Taking you there...",
		[results.Busy] = "Still working on your last request.",
		[results.Limit] = "Slow down a little and try again.",
		[results.Studio] = "Multiplayer only works in the live game.",
		[results.Invalid] = "That isn't a game code.",
		[results.NotFound] = "No game has that code right now.",
		[results.Full] = "That game is full.",
		[results.Here] = "You're already in that game.",
		[results.Failed] = "Couldn't get you there. Try again.",
		[results.Flooded] = "Too many teleports at once. Wait a moment.",
		[results.Alone] = "You're already in your own server.",
		[results.Only] = "No other open games right now.",
	}) :: { [number]: string },
})
