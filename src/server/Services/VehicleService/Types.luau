--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Crumple = require(ReplicatedStorage.Sandbox.Crumple)
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Lanes = require(script.Parent.Lanes)

export type Look = { Part: BasePart, Transparency: number, CanQuery: boolean }

export type Piece = {
	Part: BasePart,
	Kind: "Panel" | "Pane" | "Lamp" | "Tyre",
	Index: number,
	Hp: number,
	Full: number,
	Gone: boolean,
	Looks: { Look },
	Host: Piece?,
	Wheel: BasePart?,
	Size: Vector3?,
	Grip: PhysicalProperties?,
}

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
	Panels: { Piece },
	Pieces: { Piece },
	ByPart: { [BasePart]: Piece },
	Burning: number?,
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
	Agent: boolean,
	Eased: number,
	Npcs: { [Model]: Occupant },
	Velocity: Vector3,
	Spin: Vector3,
	Twist: Vector3,
	Dents: { Crumple.Dent },
	DentsDue: boolean,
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
	Wrecked: ((Model, Player?) -> ())?,
}

return nil
