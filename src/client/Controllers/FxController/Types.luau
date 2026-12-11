--!strict

export type Recipe = {
	Sheet: "Effects" | "Goo",
	Image: string,
	Play: number?,
	Life: { number },
	Speed: { number },
	Spread: number,
	Drag: number?,
	Force: Vector3?,
	Size: { number },
	Vary: number?,
	Fade: { number },
	Spin: number?,
	Roll: number?,
	Glow: number?,
	Bright: number?,
	Lit: number?,
	Color: Color3?,
	Tint: ("Goo" | "Fluid")?,
	Facing: Enum.ParticleOrientation?,
	Near: number?,
	Far: number?,
	Exact: boolean?,
	Rate: number?,
}

export type Slot = {
	Emitter: ParticleEmitter,
	Nozzle: Attachment,
	Recipe: Recipe,
	Name: string,
	Custom: boolean,
	Held: number,
}

export type Bank = {
	Sets: { [string]: { [number]: { Slots: { Slot }, Next: number } } },
	Streams: { [string]: { Slot } },
	Tinted: { [ParticleEmitter]: "Goo" | "Fluid" },
	Expiry: { number },
	Cursor: number,
	Clock: number,
	Live: number,
	Held: number,
	Budget: number,
	Low: boolean,
	Goo: ColorSequence,
	Fluid: ColorSequence,
	Colors: { [number]: ColorSequence },
}

export type Fade = { Parts: { BasePart }, Start: number, Duration: number, From: { number } }

export type FlatKind = "Blob" | "Disc" | "Block" | "Sheet"

export type Flats = {
	Folder: Folder,
	Idle: { [FlatKind]: { BasePart } },
	Welded: { [FlatKind]: { BasePart } },
	Fading: { Fade },
	Kinds: { [BasePart]: FlatKind },
	Welds: { [BasePart]: WeldConstraint },
	Skins: { [BasePart]: Texture },
}

export type Pool = {
	Parts: { BasePart },
	Shape: number,
	Frame: CFrame,
	Radius: number,
	From: number,
	Target: number,
	Started: number,
	Duration: number,
	Alive: boolean,
}

export type Pools = {
	List: { Pool },
	Growing: { Pool },
	Serial: number,
	Drips: { [Vector3]: number },
	DripCount: number,
}

export type Splat = { Parts: { BasePart }, Center: Vector3, Radius: number, Floor: boolean }

export type Splats = {
	List: { Splat },
	Holes: { BasePart },
	HoleNext: number,
	Ground: { { BasePart } },
	GroundNext: number,
	Serial: number,
}

export type Piece = {
	Part: BasePart,
	Born: number,
	Life: number,
	Fade: number,
	Group: string,
	Fading: boolean,
	Base: number,
}

export type Pieces = {
	Live: { [string]: { Piece } },
	Idle: { [string]: { BasePart } },
	Kind: { [BasePart]: string },
	Group: boolean?,
}

export type Chip = {
	Part: BasePart,
	Model: Instance,
	Build: any,
	Born: number,
	Life: number,
	Still: number,
	Settled: boolean,
	Fade: number,
	Alpha: number,
}

export type Clump = { Root: BasePart, Parts: { BasePart }, Welds: { Instance }, Born: number, Speed: number }

export type Fall = {
	Parts: { BasePart },
	Rest: { CFrame },
	Pivot: Vector3,
	Axis: Vector3,
	Angle: number,
	Born: number,
	Seconds: number,
}

export type Rubble = {
	Chips: { Chip },
	Clumps: { Clump },
	Topples: { Fall },
	Sources: { [Instance]: { [number]: BasePart } },
	Group: boolean?,
	Splitting: number,
	Last: number,
	Lookup: { [BasePart]: Chip },
	Below: RaycastParams,
	Around: OverlapParams,
}

export type Mark = { Parts: { BasePart }, Host: BasePart, Born: number, Kind: number }

export type Tint = {
	Model: Model,
	Parts: { BasePart },
	Base: { [BasePart]: Color3 },
	Material: { [BasePart]: Enum.Material },
	Bruise: { [BasePart]: number },
	Levels: { [string]: number },
	Applied: { [string]: number },
	Iced: boolean,
	InfectedAt: number?,
}

export type Drip = { Slot: Slot, Until: number, Next: number, Host: BasePart }

export type Marks = {
	Live: { Mark },
	Tints: { [Model]: Tint },
	Drips: { Drip },
	Clock: number,
}

export type Body = {
	Model: Model,
	Streams: { Slot },
	Stops: { () -> () },
	Near: boolean,
	Burn: number,
	Flags: number,
	Steam: number,
	Cough: number,
	Torso: BasePart?,
	Head: BasePart?,
	Shin: BasePart?,
	Stage: number,
	Connection: RBXScriptConnection,
}

export type Status = {
	Bodies: { [Model]: Body },
	Clock: number,
	Attached: number,
	Connections: { RBXScriptConnection },
}

export type Shape = {
	Key: string,
	Model: Model,
	Root: BasePart,
	Hold: WeldConstraint,
	Parts: { BasePart },
}

export type Loop = {
	Origin: Vector3,
	Forward: Vector3,
	Right: Vector3,
	Distance: number,
	Width: number,
	Duration: number,
}

export type Flight = {
	Key: string,
	Shape: Shape?,
	Position: Vector3,
	Velocity: Vector3,
	Age: number,
	Fuse: number,
	Turn: CFrame,
	Spin: number,
	Faces: boolean,
	Params: RaycastParams,
	Streams: { Slot },
	Loop: Loop?,
	Home: Model?,
	Thrust: boolean,
	Stop: ((from: Vector3, to: Vector3) -> Vector3?)?,
}

export type Streak = {
	Part: BasePart,
	From: Vector3,
	Direction: Vector3,
	Length: number,
	Travel: number,
	Age: number,
}

export type Spark = { Part: BasePart, Until: number }

export type Clink = { At: number, Position: Vector3 }

export type Shots = {
	Flying: { Flight },
	Streaks: { Streak },
	Bolts: { Spark },
	IdleStreaks: { BasePart },
	IdleBolts: { BasePart },
	Lights: { PointLight },
	LightUntil: { number },
	LightNext: number,
	Shapes: { [string]: { Shape } },
	Trails: { Trail },
	Beams: { Beam },
	Clinks: { Clink },
	Moved: { BasePart },
	Frames: { CFrame },
}

export type Stuck = { Live: { [string]: { Shape } }, Hosts: { [Shape]: BasePart }, Clock: number }

export type Area = { Slots: { Slot }, Stop: () -> (), Until: number, Anchor: Attachment }

export type Areas = { List: { Area }, Anchors: { Attachment } }

export type Settings = {
	Low: boolean,
	Gore: boolean,
	Goo: Color3,
	Hole: Color3,
	Slash: Color3,
	Fluid: Color3,
}

export type Context = {
	Settings: Settings,
	Folder: Folder,
	Audio: any,
	Bank: Bank,
	Flats: Flats,
	Pools: Pools,
	Splats: Splats,
	Pieces: Pieces,
	Rubble: Rubble,
	Marks: Marks,
	Status: Status,
	Shots: Shots,
	Stuck: Stuck,
	Areas: Areas,
	Params: RaycastParams,
	Bodies: OverlapParams,
	Eye: Vector3,
	Now: number,
	Jolt: (trauma: number, fov: number) -> (),
	Flash: (amount: number) -> (),
	Tokens: number,
}

return nil
