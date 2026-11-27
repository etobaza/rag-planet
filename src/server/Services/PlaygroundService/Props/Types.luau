--!strict

local Motion = require(script.Parent.Parent.Motion)
local Types = require(script.Parent.Parent.Types)
local Materials = require(script.Parent.Materials)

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
}

export type Breakable = {
	Name: string,
	Kind: string,
	Model: Model,
	Pieces: { Piece },
	Health: number,
	BrokenAt: number?,
	Tree: Motion.Group?,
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
	Fragments: Model?,
	Origin: CFrame,
	Splintered: boolean,
	BrokenAt: number?,
	Patient: boolean,
	Token: number,
	Touched: number,
	Connections: { RBXScriptConnection },
}

export type Record = {
	Piece: Piece,
	Born: number,
	Still: number,
	Settled: boolean,
	Life: number,
	Fade: number,
}

export type State = {
	Context: Types.Context,
	Folder: Folder,
	Debris: { Record },
	Flying: number,
	Bucket: Materials.Bucket,
	Carve: Materials.Bucket,
	Carves: number,
	Breakables: { Breakable },
	Loose: { Loose },
	Status: { Piece },
	DebrisJob: Types.Job?,
	RegrowJob: Types.Job?,
	StatusJob: Types.Job?,
	SmokeJob: Types.Job?,
	KeeperJob: Types.Job?,
}

return nil
