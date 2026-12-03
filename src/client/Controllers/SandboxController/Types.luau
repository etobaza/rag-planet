--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stance = require(ReplicatedStorage.Sandbox.Stance)
local Tools = require(ReplicatedStorage.Sandbox.Tools)

export type Feedback = {
	Kick: (weight: number) -> (),
	Shake: (trauma: number) -> (),
	Punch: (degrees: number) -> (),
	Stop: (seconds: number) -> (),
	Marker: (decisive: boolean) -> (),
	Haptic: (tier: "Light" | "Medium" | "Heavy" | "KO") -> (),
}

export type Context = {
	Controllers: { [string]: any },
	Aim: () -> (Vector3, Vector3),
	Target: (range: number) -> RaycastResult?,
	Muzzle: () -> Vector3,
	Character: () -> Model?,
	Feedback: Feedback,
	Act: (kind: Stance.Kind, side: number?, speed: number?, held: boolean?) -> (),
	Hold: (held: boolean) -> (),
	Rebound: () -> (),
	BulletForce: () -> number,
}

export type Family = {
	Equip: ((context: Context, tool: Tools.Tool) -> ())?,
	Unequip: ((context: Context, tool: Tools.Tool) -> ())?,
	Use: ((context: Context, tool: Tools.Tool, down: boolean) -> ())?,
	Alt: ((context: Context, tool: Tools.Tool, down: boolean) -> ())?,
	Step: ((context: Context, tool: Tools.Tool, dt: number) -> ())?,
}

return nil
