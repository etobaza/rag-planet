--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Events = require(ReplicatedStorage.Config.Events)
local Figures = require(script.Parent.Figures)

export type Scene = {
	Frame: EventPlan.Frame,
	Def: Events.Event,
	Serial: number,
	Hidden: boolean,
	Store: { [string]: any },
	Parts: { BasePart },
	Emitters: { ParticleEmitter },
	Figures: { Figures.Figure },
	Stops: { () -> () },
}

export type Handler = {
	Start: ((scene: Scene) -> ())?,
	Step: (scene: Scene, t: number, previous: number, dt: number) -> (),
	Stop: ((scene: Scene) -> ())?,
}

return nil
