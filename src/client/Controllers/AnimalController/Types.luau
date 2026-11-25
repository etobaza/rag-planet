--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Rigs = require(script.Parent.Rigs)

export type View = {
	Kind: string,
	Spec: Animals.Kind,
	Rig: Rigs.Rig,
	Anchor: BasePart?,
	Root: CFrame,
	Goal: CFrame,
	GoalAt: number,
	Velocity: Vector3,
	Speed: number,
	Climb: number,
	Phase: number,
	State: string,
	Act: string,
	At: number,
	Victim: Model?,
	Look: Vector3?,
	Params: { [string]: number },
	Locals: { CFrame },
	Model: { CFrame },
	Body: CFrame,
	Lift: number,
	Fade: number,
	Leaving: boolean,
	Shown: boolean,
	Tier: number,
	Frame: number,
	Extra: { [string]: any },
	Puppet: boolean,
	Elapsed: number,
	Connections: { RBXScriptConnection },
}

export type Pose = (view: View, dt: number, now: number) -> ()

export type Puppet = {
	Pose: (self: Puppet, root: CFrame, stride: number, action: number, rear: number?) -> (),
	Hide: (self: Puppet) -> (),
	Free: (self: Puppet) -> (),
}

return nil
