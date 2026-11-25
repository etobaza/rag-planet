--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Common = require(script.Parent.Common)
local Out = require(script.Parent.Parent.Out)
local Types = require(script.Parent.Parent.Types)
local Visuals = require(script.Parent.Parent.Visuals)

type State = Types.State
type Context = Common.Context

type Style = {
	Stream: string?,
	Loop: { string },
	Ray: boolean,
	Shake: number,
	Every: number,
	Burst: string?,
	Count: number,
}

local Streams = {}

local styles: { [string]: Style } = {
	Flamethrower = {
		Stream = "FlameJet",
		Loop = { "Element", "Flamethrower" },
		Ray = false,
		Shake = 0.05,
		Every = 0.28,
		Burst = "Embers",
		Count = 4,
	},
	BoilingWater = {
		Stream = "WaterJet",
		Loop = { "Element", "Pour" },
		Ray = false,
		Shake = 0.02,
		Every = Config.Water.SplashEvery,
		Burst = "Droplets",
		Count = 8,
	},
	FreezeRay = {
		Stream = "FrostJet",
		Loop = { "Element", "FreezeRay" },
		Ray = true,
		Shake = 0.02,
		Every = Config.Frost.MistEvery,
		Burst = "FrostMist",
		Count = 6,
	},
	Laser = {
		Loop = { "Gadget", "LaserLoop" },
		Ray = true,
		Shake = 0.015,
		Every = Config.Laser.SparkEvery,
		Burst = "Sparks",
		Count = 8,
	},
	GrowthRay = {
		Loop = { "Gadget", "RayLoop" },
		Ray = true,
		Shake = 0.03,
		Every = 0.25,
		Burst = "Glints",
		Count = 6,
	},
	ShrinkRay = {
		Loop = { "Gadget", "RayLoop" },
		Ray = true,
		Shake = 0.03,
		Every = 0.25,
		Burst = "Glints",
		Count = 6,
	},
	Magnet = { Loop = { "Gadget", "MagnetHum" }, Ray = true, Shake = 0.01, Every = 0.5, Count = 0 },
}

local function stop(state: State)
	local hold = state.Hold
	Visuals.Free(state, hold.Ray)
	hold.Ray = nil
	Out.Stop(state, hold.Loop)
	hold.Loop = nil
	if hold.Stop then
		hold.Stop()
		hold.Stop = nil
	end
	hold.Down, hold.Alt = false, false
end

local function start(state: State, tool: Types.Tool)
	local hold = state.Hold
	local style = styles[tool.Key]
	if not style or hold.Loop or hold.Ray then
		return
	end
	hold.Key = tool.Key
	hold.Since = state.Now
	hold.Last = 0
	if style.Ray then
		local rayKey = if tool.Key == "GrowthRay"
				and hold.Alt
				and not hold.Down
			then "ShrinkRay"
			elseif tool.Key == "ShrinkRay" and hold.Alt and not hold.Down then "GrowthRay"
			else tool.Key
		hold.Ray = Visuals.Ray(state, rayKey)
	end
	hold.Loop = Out.Loop(state, style.Loop[1], style.Loop[2], state.Nozzle)
	if style.Stream then
		local slot = Out.Hold(state, style.Stream, state.Nozzle)
		hold.Stop = function()
			Out.Free(state, slot)
		end
	end
end

function Streams.Use(state: State, _context: Context, tool: Types.Tool, down: boolean)
	local hold = state.Hold
	hold.Down = down
	if down then
		start(state, tool)
	elseif not hold.Alt then
		stop(state)
	end
end

function Streams.Alt(state: State, _context: Context, tool: Types.Tool, down: boolean)
	if tool.Key ~= "GrowthRay" and tool.Key ~= "ShrinkRay" then
		return
	end
	local hold = state.Hold
	hold.Alt = down
	if down and not hold.Down then
		start(state, tool)
	elseif not down and not hold.Down then
		stop(state)
	end
end

function Streams.Step(state: State, context: Context, tool: Types.Tool, _dt: number)
	local hold = state.Hold
	if not hold.Down and not hold.Alt then
		return
	end
	local style = styles[tool.Key]
	local muzzle, direction, point, hit = Common.Aim(context, tool.Range)
	Common.Point(state, muzzle, direction)
	if hold.Ray then
		Visuals.Aim(hold.Ray, muzzle, point, state.Now)
	end
	if state.Now >= hold.Next then
		hold.Next = state.Now + tool.Cooldown
		Packets.ToolFire:Fire(tool.Id, muzzle, direction, if hold.Down then 1 else 0)
		context.Feedback.Shake(style.Shake)
	end
	if hit and style.Burst and style.Count > 0 and state.Now - hold.Last >= style.Every then
		hold.Last = state.Now
		Out.Burst(state, style.Burst, hit.Position, hit.Normal, style.Count)
	end
end

function Streams.Unequip(state: State, _context: Context, _tool: Types.Tool)
	stop(state)
end

return Streams
