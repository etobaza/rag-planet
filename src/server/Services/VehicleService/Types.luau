--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Lanes = require(script.Parent.Lanes)

export type Panel = {
	Part: BasePart,
	Detached: boolean,
	Looks: { Look },
}

export type Look = { Part: BasePart, Transparency: number, CanQuery: boolean }

export type Rider = {
	Lane: number,
	Index: number,
	Npc: Model?,
	CrashedAt: number,
	BellAt: number,
	Start: number,
}

export type Chair = {
	State: "Parked" | "Fetch" | "Carry" | "Return",
	Patient: Model?,
	Helper: Model?,
	Since: number,
	Away: number,
}

export type Occupant = {
	Model: Model,
	Seat: BasePart,
	Hold: WeldConstraint?,
	Connections: { RBXScriptConnection },
	Mode: string,
}

export type Vehicle = {
	Id: number,
	Row: Vehicles.Row,
	Model: Model,
	Chassis: BasePart,
	Physical: { BasePart },
	Rest: { [BasePart]: CFrame },
	DriverSeat: VehicleSeat,
	Seats: { Seat },
	Panels: { Panel },
	Painted: { BasePart },
	Turret: Motor6D?,
	Barrel: Motor6D?,
	Guard: BasePart?,
	Prompts: { ProximityPrompt },
	Rig: Drive.Rig,
	Paint: Color3,
	Health: number,
	Stage: number,
	Wrecked: boolean,
	WreckedAt: number,
	Driver: Player?,
	LastDriver: Player?,
	Claimed: Player?,
	ClaimedAt: number,
	Home: CFrame,
	Pad: number?,
	Rider: Rider?,
	Chair: Chair?,
	Npcs: { [Model]: Occupant },
	Velocity: Vector3,
	Position: Vector3,
	Checked: Vector3,
	Moving: boolean,
	Strikes: number,
	EmptySince: number,
	Frozen: boolean,
	Loose: number?,
	Woke: number,
	Coast: Player?,
	Contacts: { [Model]: number },
	Fired: number,
	Yaw: number,
	Pitch: number,
	Aimed: number,
	Dressed: boolean,
}

export type Kit = { [string]: { Template: BasePart, Offset: CFrame } }

export type Context = {
	Services: { [string]: any },
	Vehicles: { Vehicle },
	ByModel: { [Model]: Vehicle },
	Kits: { [string]: Kit },
	Folder: Folder,
	Npcs: Folder?,
	Characters: { Model },
	Targets: { Instance },
	Lanes: { Lanes.Lane },
	Stunt: ((Player, string) -> ())?,
}

return nil
