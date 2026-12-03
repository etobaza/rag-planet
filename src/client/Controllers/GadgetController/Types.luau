--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tools = require(ReplicatedStorage.Sandbox.Tools)

export type Tool = Tools.Tool

export type Ray = {
	From: Attachment,
	To: Attachment,
	Main: Beam,
	Core: Beam,
	Key: string,
	Width: number,
	Electric: boolean,
}

export type Flight = {
	Part: BasePart,
	Position: Vector3,
	Velocity: Vector3,
	Age: number,
	Life: number,
	Fall: number,
	Spin: number,
}

export type Ring = { Part: BasePart, Born: number, Life: number, From: number, To: number, Frame: CFrame }

export type Bolt = { Parts: { BasePart }, Born: number, Life: number, Width: { number } }

export type Glow = { Highlight: Highlight, Until: number }

export type Remote = { Ray: Ray?, Slot: any, Loop: (() -> ())?, Point: Vector3, Muzzle: Attachment? }

export type Field = { Part: BasePart, Void: boolean, Candidates: { BasePart }, Scanned: number }

export type Dressing = {
	Kind: string,
	Items: { Instance },
	Born: number,
	Stop: (() -> ())?,
	Animate: ((now: number) -> boolean)?,
}

export type Time = {
	Slow: boolean,
	Frozen: boolean,
	Scale: number,
	Target: number,
	Setting: number,
	Gravity: number,
	Wanted: number,
	Applied: number,
	Owned: { [BasePart]: number },
	Held: { [BasePart]: { Vector3 } },
	Scanned: number,
	Checked: number,
}

export type Grip = {
	Part: BasePart,
	Align: AlignPosition,
	Turn: AlignOrientation,
	Attachment: Attachment,
	Ray: Ray,
	Since: number,
	Sound: (() -> ())?,
}

export type Hold = {
	Key: string,
	Down: boolean,
	Alt: boolean,
	Next: number,
	Since: number,
	Ray: Ray?,
	Loop: (() -> ())?,
	Stop: (() -> ())?,
	Charge: number,
	Last: number,
	Target: Instance?,
	Order: number,
}

export type State = {
	Controllers: { [string]: any },
	Player: Player,
	Folder: Folder,
	Gadgets: Instance?,
	IdleRays: { Ray },
	IdleSegments: { BasePart },
	IdleBalls: { BasePart },
	IdleRings: { BasePart },
	IdleGlows: { Highlight },
	Segments: number,
	Flights: { Flight },
	Rings: { Ring },
	Bolts: { Bolt },
	Glows: { Glow },
	Remotes: { [Model]: Remote },
	Fields: { [BasePart]: Field },
	Portals: { [BasePart]: boolean },
	Peels: { [BasePart]: boolean },
	Ropes: { [RopeConstraint]: number },
	Dressed: { [Instance]: Dressing },
	Crossed: { [BasePart]: number },
	Flash: ColorCorrectionEffect,
	FlashUntil: number,
	FlashPeak: number,
	FlashLength: number,
	Hold: Hold,
	Grip: Grip?,
	Reaching: BasePart?,
	Caught: BasePart?,
	Talking: Model?,
	Twirl: BasePart?,
	Nozzle: Attachment,
	Pending: Vector3?,
	Time: Time,
	Mode: number,
	LabAt: number,
	Now: number,
	Slipped: number,
}

return nil
