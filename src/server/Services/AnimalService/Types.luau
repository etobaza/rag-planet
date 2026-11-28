--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)

export type Prey = {
	Model: Model,
	Torso: BasePart,
	Position: Vector3,
	Velocity: Vector3,
	Id: number,
	Down: boolean,
}

export type Walker = {
	Player: Player,
	Root: BasePart,
	Position: Vector3,
	Velocity: Vector3,
}

export type Hold = {
	Model: Model,
	Torso: BasePart,
	Attachment: Attachment,
	Align: AlignPosition,
	Turn: AlignOrientation,
	Watch: RBXScriptConnection,
	Groups: { [BasePart]: string },
	Socket: Vector3,
	Offset: CFrame,
	Rescued: Player?,
	Freed: boolean,
	Feeder: Player?,
	Bites: number,
	Since: number,
	Cocoon: boolean,
	Tug: Vector3,
}

export type Pen = {
	Name: string,
	Base: string,
	Kind: string,
	Alt: string?,
	Phobia: string?,
	CFrame: CFrame,
	Size: Vector3,
	Floor: number,
	Top: number,
	Center: Vector3,
	Home: Vector3,
	KennelDoor: CFrame?,
	KennelGate: CFrame?,
	Web: Vector3?,
	Radius: number?,
	Open: boolean,
	Awake: boolean,
	Inside: { [Model]: boolean },
	Animals: { any },
	Expires: number?,
	Swapping: boolean,
}

export type Animal = {
	Id: number,
	Kind: string,
	Spec: Animals.Kind,
	Pen: Pen,
	Anchor: BasePart,
	Position: Vector3,
	Yaw: number,
	Speed: number,
	State: string,
	Act: string,
	Since: number,
	Until: number,
	Step: number,
	Next: number,
	Target: Prey?,
	Player: Walker?,
	Goal: Vector3?,
	Look: Vector3?,
	Hold: Hold?,
	Owner: Player?,
	Skip: { [Model]: number },
	Cooldowns: { [Player]: number },
	Streak: number,
	Last: string,
	Errors: number,
	Resets: number,
	Sent: CFrame,
	Leaving: boolean,
	Behaviour: string?,
	Data: { [string]: any },
}

export type Context = {
	Services: { [string]: any },
	Animals: { Animal },
	Pens: { Pen },
	Prey: { Prey },
	Walkers: { Walker },
	Held: { [Model]: Animal },
	Random: Random,
	Now: number,
	Folder: Folder,
	Overlap: OverlapParams,
	Combos: { [Player]: any },
	Opted: { [Player]: { Checked: number, On: boolean } },
	Downs: { [Player]: boolean },
	Feeders: { [Model]: Player },
	Ray: RaycastParams,
	HeadlineAt: number,
}

export type Brain = {
	Start: ((context: Context, animal: Animal) -> ())?,
	Think: (context: Context, animal: Animal, dt: number) -> (),
	Release: ((context: Context, animal: Animal, rescued: boolean) -> ())?,
	Stop: ((context: Context, animal: Animal) -> ())?,
}

return nil
