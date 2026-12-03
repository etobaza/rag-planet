--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Types = require(script.Parent.Types)

local Cuts = {}

local joints: { [string]: string } = {
	LowerTorso = "UpperTorso",
}

local function untouched(): Body.Outcome
	return Body.Outcome()
end

function Cuts.Apply(npc: Types.Npc, part: BasePart, impulse: Vector3, fx: any, now: number): Body.Outcome?
	local name = joints[part.Name] or part.Name
	local limb = Body.Parts[name]
	if not limb or name == "HumanoidRootPart" or part:GetAttribute("Severed") then
		return nil
	end
	if not Body.Severable(npc.Body, limb) then
		fx:Emit(Wire.Spark, part.Position, if impulse.Magnitude > 0 then impulse.Unit else Vector3.yAxis, 3)
		return Body.Hit(npc.Body, name, Body.Sharp, 1000, now, { Clean = true, Y = -1 })
	end
	local cut, parent, outer, inner = Ragdoll.Sever(npc.Rig, name)
	if not cut then
		return nil
	end
	local outcome = if npc.Body.Limbs[limb].Severed
		then untouched()
		else Body.Hit(npc.Body, name, Body.Sharp, 1000, now, { Clean = true, Y = -1 })
	local index = table.find(outcome.Severs, name)
	if index then
		table.remove(outcome.Severs, index)
	end
	cut:SetAttribute("Severed", true)
	local direction = if impulse.Magnitude > 0 then impulse.Unit else Vector3.yAxis
	fx:Emit(Wire.Spark, cut.Position, direction, 3)
	fx:Emit(Wire.Gush, cut.Position, direction, 1)
	fx:Mark(cut, Wire.Stump, outer)
	if parent then
		fx:Mark(parent, Wire.Burn, inner)
	end
	if impulse.Magnitude > 0 and not cut.Anchored then
		cut:ApplyImpulse(impulse * 0.04 * cut.AssemblyMass)
	end
	return outcome
end

return Cuts
