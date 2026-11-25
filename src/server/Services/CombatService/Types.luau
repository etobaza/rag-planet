--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Tools = require(ReplicatedStorage.Sandbox.Tools)

export type Fighter = {
	Player: Player,
	Loadout: { number },
	Slot: number,
	Tool: Tools.Tool?,
	Used: { [number]: number },
	Rig: Ragdoll.Rig?,
	Grabbed: Model?,
	GrabbedPart: BasePart?,
	Held: Model?,
	RagdollUntil: number,
}

export type Context = {
	Services: { [string]: any },
	Fighters: { [Player]: Fighter },
}

export type Shot = {
	Tool: Tools.Tool,
	Owner: Player,
	Position: Vector3,
	Velocity: Vector3,
	Born: number,
	Ignore: { Instance },
}

return nil
