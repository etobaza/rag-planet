--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Events = require(ReplicatedStorage.Config.Events)

export type Event = {
	Frame: EventPlan.Frame,
	Def: Events.Event,
	Owner: Player,
	Serial: number,
	Previous: number,
	Store: { [string]: any },
	Tally: Tally,
	Score: number?,
	Spawned: { Model },
}

export type Tally = {
	Sites: { Event },
	Viewers: { [Player]: Event },
	Open: number,
	Knocked: { [Model]: boolean },
	Count: number,
	Saved: number,
}

export type Context = {
	Services: { [string]: any },
	Random: Random,
}

export type Body = {
	Model: Model,
	Part: BasePart,
	Position: Vector3,
}

export type Handler = {
	Begin: ((context: Context, event: Event) -> ())?,
	Step: (context: Context, event: Event, t: number, previous: number) -> (),
	Finish: ((context: Context, event: Event) -> ())?,
	Gravity: ((event: Event, t: number) -> number)?,
}

return nil
