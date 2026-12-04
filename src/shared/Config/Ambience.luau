--!strict

export type Landmark = { Key: string, Industrial: number }
export type Emitter = { Height: number, Limit: number }
export type Layer = {
	Key: string,
	From: number,
	Full: number,
	Floor: number,
	Low: number,
	High: number,
	PitchFrom: number,
	PitchTo: number,
}

local function range(full: number, gone: number): { number }
	return table.freeze({ full, gone })
end

local function landmark(key: string, industrial: number): Landmark
	return table.freeze({ Key = key, Industrial = industrial })
end

local function emitter(height: number, limit: number): Emitter
	return table.freeze({ Height = height, Limit = limit })
end

local function layer(key: string, from: number, full: number, floor: number, pitch: { number }): Layer
	return table.freeze({
		Key = key,
		From = from,
		Full = full,
		Floor = floor,
		Low = pitch[1],
		High = pitch[2],
		PitchFrom = pitch[3],
		PitchTo = pitch[4],
	})
end

return table.freeze({
	Category = "Ambience",
	Tick = 0.25,
	Move = 10,
	Ease = 3,
	Soft = 0.3,
	Audible = 0.04,
	Hold = 1.25,
	Retry = 5,
	BedVoices = table.freeze({ 6, 4 }),
	EmitterVoices = table.freeze({ 5, 3 }),
	Beds = table.freeze({
		"Dawn",
		"Birds",
		"Crickets",
		"RainLight",
		"RainHeavy",
		"Breeze",
		"Gale",
		"Snow",
		"CityHum",
		"CityStreet",
		"Industrial",
		"Shore",
	}),
	Fades = table.freeze({
		Weather = range(300, 1800),
		Nature = range(80, 300),
		Street = range(60, 250),
		City = range(100, 1500),
	}),
	Urban = table.freeze({ 1, 0.95, 0.55, 0.6, 0.6, 0.7, 0.65, 0.35 }),
	Busy = table.freeze({ 1, 0.8, 0, 0, 0, 0.2, 0, 0 }),
	Nature = table.freeze({ 0.35, 0.35, 1, 0.7, 0.7, 0.6, 0.35, 1 }),
	ParkUrban = 0.5,
	ParkBusy = 0.4,
	WaterNature = 0.25,
	Coast = table.freeze({ 0.6, 0.3 }),
	ClearingDepth = 90,
	Mix = table.freeze({
		DuskBirds = 0.45,
		DuskCrickets = 0.5,
		HalfDuck = 0.5,
		StormDrizzle = 0.3,
		StormGale = 0.7,
		Breeze = 0.4,
		BreezeRain = 0.25,
		BreezeSnow = 0.6,
		BreezeBare = 0.6,
		NightCity = 0.6,
		NightStreet = 0.25,
		NightShore = 0.7,
		SnowCity = 0.6,
	}),
	Landmarks = table.freeze({
		[1] = landmark("Stadium", 0),
		[2] = landmark("Port", 1),
		[3] = landmark("Airport", 0),
		[4] = landmark("PowerPlant", 1),
		[6] = landmark("Ferry", 0),
	} :: { [number]: Landmark }),
	Props = table.freeze({
		SteamStack = "Steam",
		SubwayStair = "Subway",
		FoodCart = "FoodCart",
		Signal = "Signal",
		CafeSet = "Cafe",
		UtilityPole = "Buzz",
	} :: { [string]: string }),
	Emitters = table.freeze({
		Stadium = emitter(18, 1),
		Port = emitter(14, 1),
		Airport = emitter(8, 1),
		PowerPlant = emitter(20, 1),
		Ferry = emitter(4, 1),
		Steam = emitter(1.6, 2),
		Subway = emitter(0.4, 1),
		FoodCart = emitter(1.4, 1),
		Signal = emitter(3, 2),
		Cafe = emitter(1, 1),
		Buzz = emitter(7, 1),
		Pond = emitter(0.3, 1),
	} :: { [string]: Emitter }),
	Pond = "Pond",
	PondTone = 97,
	EmitterFade = 1.5,
	EmitterStart = 0.9,
	EmitterHold = 0.85,
	EmitterSpare = 3,
	PropCeiling = 250,
	CellStore = 40,
	Rush = table.freeze({
		Tick = 1 / 15,
		Idle = 0.25,
		Thin = 25000,
		Rise = 1.6,
		Fall = 0.9,
		Layers = table.freeze({
			layer("Flight/Rush", 150, 700, 0, { 0.85, 1.2, 150, 1400 }),
			layer("Flight/Sonic", 290, 860, 0.3, { 0.75, 1.15, 343, 2750 }),
			layer("Flight/Hyper", 1370, 2750, 0.4, { 0.9, 1.15, 1370, 4000 }),
		}),
	}),
})
