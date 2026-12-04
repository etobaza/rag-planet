--!strict

export type Zone = {
	Name: string,
	Kind: string,
	Module: string?,
	Model: string?,
	X: number,
	Z: number,
	W: number,
	D: number,
	Turn: number,
	Options: { [string]: any },
}

export type Machine = {
	Name: string,
	Model: Model?,
	Reset: (() -> ())?,
	Stop: (() -> ())?,
	Kept: ((by: Player?) -> { Model }?)?,
}

export type Job = {
	Name: string,
	Interval: number,
	Next: number,
	Last: number,
	Step: (dt: number) -> boolean?,
	Dead: boolean,
}

export type Flight = {
	Model: Model,
	Part: BasePart,
	By: Player?,
	Source: string,
	Start: Vector3,
	Top: number,
	Far: number,
	Born: number,
	Still: number,
}

export type Victim = {
	Model: Model,
	Since: number,
	Stage: number,
	Value: number,
	Data: { [string]: any },
}

export type Area = {
	Name: string,
	Kind: string,
	CFrame: CFrame,
	Size: Vector3,
	Deadly: boolean,
}

export type Context = {
	Services: { [string]: any },
	Root: Folder,
	Origin: CFrame,
	Floor: number,
	Random: Random,
	Jobs: { Job },
	Machines: { Machine },
	Spots: { [string]: { CFrame } },
	Zones: { [string]: Zone },
	Kit: any,
	Sounds: { [string]: Sound },
	Silent: { [string]: boolean },
	Flights: { Flight },
	Busy: { [Model]: string },
	Areas: { Area },
	Bury: ((model: Model) -> boolean)?,
	Overlap: OverlapParams,
	Npcs: Folder,
	Best: (player: Player?, kind: string, value: number, model: Model?) -> (),
	Stunt: (player: Player?, key: string) -> (),
	Emit: (name: string, ...any) -> (),
	Now: () -> number,
}

return nil
