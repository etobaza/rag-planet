--!strict

local Config = require("../Config/Sandbox").Summon

export type Track = { X: number, Z: number, Started: number, MovedAt: number }
export type Verdict = "Walk" | "Near" | "Stalled" | "Late"

local Summon = {}

function Summon.Start(x: number, z: number, now: number): Track
	return { X = x, Z = z, Started = now, MovedAt = now + Config.Rise }
end

function Summon.Step(track: Track, x: number, z: number, gap: number, now: number, reach: number?): Verdict
	if gap <= (reach or Config.Reach) then
		return "Near"
	end
	local dx, dz = x - track.X, z - track.Z
	if dx * dx + dz * dz >= Config.Step * Config.Step then
		track.X, track.Z, track.MovedAt = x, z, now
	end
	if now - track.Started >= Config.Deadline then
		return "Late"
	end
	return if now - track.MovedAt >= Config.Stall then "Stalled" else "Walk"
end

function Summon.Stand(feet: Vector3, look: Vector3, rise: number): CFrame
	local at = feet + Vector3.new(0, rise, 0)
	local ahead = Vector3.new(look.X, 0, look.Z)
	return if ahead.Magnitude > 1e-3 then CFrame.lookAt(at, at + ahead) else CFrame.new(at)
end

return table.freeze(Summon)
