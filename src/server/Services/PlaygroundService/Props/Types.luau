--!strict

local Types = require(script.Parent.Parent.Types)
local Materials = require(script.Parent.Materials)
local Support = require(script.Parent.Support)

export type Saved = {
	Part: BasePart,
	Parent: Instance,
	CFrame: CFrame,
	Anchored: boolean,
	Transparency: number,
	CanCollide: boolean,
	CanQuery: boolean,
	CanTouch: boolean,
	Group: string,
	Color: Color3,
}

export type Piece = {
	Name: string,
	Main: BasePart,
	Parts: { Saved },
	Hits: { BasePart },
	Material: string,
	Max: number,
	Health: number,
	Broken: boolean,
	Loose: boolean,
	Core: boolean,
	Low: Vector3,
	High: Vector3,
	Below: { Piece },
	Above: { Piece },
	Near: { Piece },
	Ground: boolean,
	Heat: number,
	Burning: boolean,
	Frozen: number,
	Acid: number,
	Carves: number,
	Owner: Breakable,
	Touched: number,
	LastHit: number,
	LastAmount: number,
	Indices: { number },
}

export type Breakable = {
	Name: string,
	Kind: string,
	Model: Model,
	Pieces: { Piece },
	Health: number,
	BrokenAt: number?,
	Tree: { Piece }?,
	Toppled: boolean,
	Wrecked: boolean,
	Smoking: boolean,
	Token: number,
	Connections: { RBXScriptConnection },
}

export type Loose = {
	Name: string,
	Kind: string,
	Model: Model,
	Main: BasePart,
	Parts: { Saved },
	Material: string,
	Max: number,
	Health: number,
	Explosive: boolean,
	Exploding: boolean,
	Fragments: { BasePart },
	Origin: CFrame,
	Splintered: boolean,
	BrokenAt: number?,
	Patient: boolean,
	Token: number,
	Touched: number,
	Connections: { RBXScriptConnection },
}

export type Chunk = {
	Index: number,
	Name: string,
	Kind: string,
	Section: Section?,
	Part: BasePart,
	Saved: Saved,
	Material: string,
	Max: number,
	Health: number,
	Mass: number,
	Owner: Structure,
	Cuts: number,
}

export type Section = {
	Name: string,
	Main: BasePart?,
	Parts: { Saved },
	Chunks: { Chunk },
	Open: boolean,
	Owner: Structure,
}

export type Structure = {
	Name: string,
	Kind: string,
	Model: Model,
	Space: CFrame,
	Chunks: { Chunk },
	Rows: { Support.Row },
	Order: { number },
	Held: { [number]: boolean },
	Sections: { [string]: Section },
	Glue: boolean,
	Tower: boolean,
	Thin: Vector3?,
	Health: number,
	BrokenAt: number?,
	Token: number,
	Crash: { [Instance]: number },
	Collapse: Types.Job?,
	Connections: { RBXScriptConnection },
	Base: number,
	Pending: { [number]: boolean },
}

export type State = {
	Context: Types.Context,
	Carve: Materials.Bucket,
	Split: Materials.Bucket,
	Carves: number,
	Breakables: { Breakable },
	PieceByPart: { [BasePart]: Piece },
	Structures: { Structure },
	ChunkByPart: { [BasePart]: Chunk },
	SectionByPart: { [BasePart]: Section },
	Loose: { Loose },
	Status: { Piece },
	RegrowJob: Types.Job?,
	StatusJob: Types.Job?,
	SmokeJob: Types.Job?,
	RebuildJob: Types.Job?,
	KeeperJob: Types.Job?,
}

return nil
