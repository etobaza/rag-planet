--!strict

export type Set = { [string]: boolean }
export type Path = { string | number }

export type Session = {
	Player: Player,
	Owned: Set,
	Passes: Set,
	Perks: Set,
	Folded: number,
	Pending: number,
	Flushing: boolean,
	Expiry: thread?,
	GiftTo: number,
	GiftAt: number,
	TrialPick: string?,
	EventAt: number,
	Pushed: { [string]: number },
	PushAt: number,
	DueAt: number,
	FlingDue: boolean,
	RecordDue: boolean,
}

export type Signal = {
	Fire: (self: any, ...any) -> (),
	Connect: (self: any, callback: (...any) -> ()) -> any,
}

export type Flight = {
	Model: Model,
	Torso: BasePart,
	By: Player,
	Source: string,
	Tool: string?,
	Start: Vector3,
	Last: Vector3,
	Top: number,
	Far: number,
	Still: number,
	Born: number,
	Breaks: number,
	Juggles: number,
	JuggleAt: number,
	Hazard: string?,
}

export type Launch = { By: Player, At: number }

export type Combo = { Count: number, At: number, Gap: number }

export type Context = {
	Services: { [string]: any },
	Sessions: { [Player]: Session },
	Credits: { [Model]: number },
	Rescued: { [Model]: number },
	Revived: { [Model]: number },
	LoadoutChanged: Signal,
	Flights: { Flight },
	Launches: { [Model]: Launch },
	Combos: { [Player]: Combo },
	Chains: { [Player]: { [Model]: boolean } },
}

return {}
