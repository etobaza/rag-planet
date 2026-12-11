--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Accidents = require(ReplicatedStorage.Rescue.Accidents)
local Dispatch = require(ReplicatedStorage.Rescue.Dispatch)
local Hospital = require(ReplicatedStorage.World.Hospital)
local Pacing = require(ReplicatedStorage.Rescue.Pacing)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)

export type Accident = {
	Id: number,
	Model: Model,
	Case: Accidents.Case,
	Player: Player,
	Spot: Vector3,
	Phase: "Lead" | "Down" | "Over",
	At: number,
	CryAt: number,
	Grace: number,
	Called: boolean,
	Watchers: { Model },
	Helper: Player?,
	Bystander: boolean,
	Wrong: number,
	Held: boolean,
	Ending: string?,
}

export type Stretcher = {
	Carrier: BasePart,
	Prop: Model?,
	Weld: WeldConstraint?,
	Drop: number,
}

export type Run = {
	Id: number,
	State: Dispatch.State,
	Player: Player,
	Scene: Vector3,
	Car: Model?,
	Crew: { Model },
	Patients: { Model },
	Aboard: { Model },
	Done: { [Model]: boolean },
	Born: number,
	Path: Pursuit.Path?,
	Goal: Vector3?,
	Step: string,
	StepAt: number,
	Rounds: number,
	Dosed: boolean,
	Boarding: number,
	Patient: Model?,
	Stretcher: Stretcher?,
	Site: Hospital.Site?,
	Trouble: number?,
	Stolen: boolean,
	Said: { [string]: boolean },
	Lost: number,
}

export type Patient = {
	Model: Model,
	At: number,
	Door: CFrame,
	By: Player?,
	Before: number,
	Solid: { [BasePart]: { boolean } },
}

export type Job =
	{ Patient: Model?, At: number, Rounds: number, Dosed: boolean, Home: Vector3, Face: Vector3 }

export type Context = {
	Services: { [string]: any },
	Random: Random,
	Accidents: { Accident },
	Runs: { Run },
	Walkers: { [Player]: Pacing.Walker },
	Fought: { [Player]: { At: number, Position: Vector3 } },
	Held: { [Model]: Player },
	Aid: { [Model]: Player },
	Seen: { [Model]: number },
	Claimed: { [Model]: Run },
	Admitted: { Patient },
	Staff: { [any]: { Model } },
	Jobs: { [Model]: Job },
	Tended: { [Model]: Model },
	Folder: Folder?,
	Serial: number,
}

return {}
