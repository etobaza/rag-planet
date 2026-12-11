--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tools = require(ReplicatedStorage.Sandbox.Tools)

export type Tool = Tools.Tool

export type Patch = { Part: BasePart, Owner: Player?, Ends: number, Next: number }

export type Taser = {
	Model: Model,
	Part: BasePart,
	Started: number,
	Pulsed: number,
	Held: boolean,
	Wires: { Instance },
}

export type Hold = { Model: Model?, Part: BasePart, Since: number, Visuals: { Instance } }

export type Void = {
	Owner: Player,
	Tool: Tool,
	Position: Vector3,
	Velocity: Vector3,
	Travelled: number,
	Part: BasePart?,
	Opened: number,
	Ends: number,
	Scanned: number,
	Candidates: { BasePart },
	Caught: { [Model]: boolean },
}

export type Field = {
	Part: BasePart,
	Seen: number,
	Candidates: { BasePart },
	Scanned: number,
	Caught: { [Model]: boolean },
}

export type Balloon = {
	Owner: Player?,
	Part: BasePart,
	Force: LinearVelocity,
	Model: Model?,
	Lift: number,
	Born: number,
	Tie: Attachment,
}

export type Rope = {
	Owner: Player,
	Constraint: RopeConstraint,
	A: BasePart,
	B: BasePart,
	Length: number,
	Born: number,
}

export type Lasso = {
	Position: Vector3,
	Velocity: Vector3,
	Age: number,
	Rope: RopeConstraint?,
	Model: Model?,
	Tug: number,
	Loop: BasePart?,
}

export type Cuff = { Owner: Player, Model: Model, Parts: { Instance } }

export type Portal = { Part: BasePart, Frame: CFrame }

export type Dart = {
	Owner: Player,
	Tool: Tool,
	Position: Vector3,
	Velocity: Vector3,
	Age: number,
}

export type Wrap = {
	Model: Model,
	Bubbles: number,
	Last: Vector3,
	Saved: { [BasePart]: PhysicalProperties | false },
}

export type Peel = { Part: BasePart, Owner: Player, Born: number, Slid: number }

export type Barrel = { Part: BasePart, Owner: Player, Last: Vector3, Armed: number }

export type Handler = {
	Fire: ((
		context: Context,
		player: Player,
		tool: Tool,
		origin: Vector3,
		direction: Vector3,
		charge: number
	) -> ())?,
	Hit: ((
		context: Context,
		player: Player,
		tool: Tool,
		part: BasePart,
		point: Vector3,
		direction: Vector3
	) -> ())?,
	Use: ((
		context: Context,
		player: Player,
		tool: Tool,
		verb: number,
		target: Instance?,
		point: Vector3,
		direction: Vector3
	) -> ())?,
	Step: ((context: Context, dt: number, now: number) -> ())?,
	Left: ((context: Context, player: Player) -> ())?,
	Clear: ((context: Context) -> ())?,
}

export type Context = {
	Services: { [string]: any },
	Folder: Folder,
	Bodies: { Model },
	BodiesAt: number,
	Torsos: { [Model]: BasePart },
	Beams: { [Player]: number },
	Timers: { [Player]: { [string]: number } },
	Every: { [string]: number },
	Patches: { Patch },
	Tasers: { [Player]: Taser },
	Holds: { [Player]: Hold },
	Voids: { Void },
	Fields: { [Player]: Field },
	Balloons: { Balloon },
	Ropes: { Rope },
	Pending: { [Player]: { Part: BasePart, Offset: Vector3, At: number } },
	Lassos: { [Player]: Lasso },
	Cuffs: { Cuff },
	Portals: { [Player]: { [number]: Portal } },
	Crossed: { [BasePart]: number },
	Cuts: { [BasePart]: number },
	Darts: { Dart },
	Stuck: { BasePart },
	Wraps: { Wrap },
	Wrapping: { [Player]: { Model: Model, At: number } },
	Capes: { BasePart },
	Signs: { BasePart },
	Peels: { Peel },
	Barrels: { Barrel },
	Fx: (kind: number, subject: Instance?, a: Vector3, b: Vector3, except: Player?) -> (),
	Grip: (player: Player, part: BasePart, detail: Vector3) -> (),
}

return nil
