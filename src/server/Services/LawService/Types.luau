--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Heat = require(ReplicatedStorage.Law.Heat)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)

export type Report = { Kind: string, Amount: number, Cap: number, Witness: Model, Due: number }

export type Wanted = {
	Player: Player,
	Heat: Heat.Record,
	At: Vector3?,
	Velocity: Vector3,
	Mode: number,
	Last: Vector3?,
	Seen: boolean,
	WaveAt: number,
	AirAt: number,
	Still: number?,
	Cuff: number?,
	Yield: boolean,
	Reports: { Report },
	Gaps: { [string]: number },
	Kills: number,
	BountyAt: number,
	Crime: string,
	Rubble: number,
	RubbleAt: Vector3?,
	RubbleDue: number,
	Razed: number,
}

export type Car = {
	Id: number,
	Name: string,
	Row: Config.Crew,
	Model: Model,
	Chassis: BasePart,
	Size: Vector3,
	Path: Pursuit.Path,
	Goal: Vector3?,
	Travelled: number,
	Mark: number,
	MarkAt: number,
	RouteAt: number,
	HoldAt: number,
	Lost: number?,
	Parked: boolean,
	State: string,
	Since: number,
	At: Vector3,
	Heading: Vector3,
	Speed: number,
	Seats: { string },
	Riders: { Model },
	Driver: Model?,
	Crew: { Model },
	Owner: Player?,
	Scene: any,
	DropAt: number,
	Lawful: boolean,
	Leave: boolean,
	Role: number,
	Bail: number?,
	Boxed: number?,
	Sees: boolean,
	SightAt: number,
	Block: number?,
}

export type Unit = {
	Model: Model,
	Order: any,
	Kind: string,
	Row: Config.Unit,
	Owner: Player?,
	Grudge: Player?,
	GrudgeUntil: number,
	Car: Car?,
	Scene: any,
	Dead: number?,
	Spot: Vector3?,
	SpotAt: number,
	Lost: number?,
	Leave: number?,
	Victim: Model?,
}

export type Chopper = {
	Box: Part,
	Owner: Player,
	Center: Vector3,
	At: Vector3,
	Pace: number,
	Level: number,
	Angle: number,
	Sees: boolean,
	SightAt: number,
	State: string,
	Since: number,
	Hull: number,
	Canopy: number,
	Pilot: number,
	Tail: number,
	Land: Vector3,
	LandAt: number,
	By: Player?,
}

export type Context = {
	Services: { [string]: any },
	Folder: Folder,
	Wanted: { [Player]: Wanted },
	Units: { [Model]: Unit },
	Cars: { Car },
	Choppers: { Chopper },
	Host: any,
	Random: Random,
	Crime: (player: Player, kind: string, position: Vector3?, direct: boolean?) -> (),
	Where: (player: Player) -> (Vector3?, Vector3, number),
	Harm: (player: Player, amount: number, origin: Vector3, kind: number) -> boolean,
	Notice: (player: Player, kind: number, value: number?, extra: number?) -> (),
}

return nil
