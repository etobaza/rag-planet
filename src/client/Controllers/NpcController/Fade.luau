--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Ghost = { Model: Model, Start: number, Targets: { Instance } }

local Fade = {}
local ghosts: { Ghost } = {}

function Fade.Blank(): Types.Fade
	return {
		From = 0,
		To = 0,
		Start = 0,
		Value = 0,
		Xray = false,
		Targets = {},
		LastRoot = Vector3.zero,
	}
end

local function collect(model: Instance, into: { Instance })
	table.clear(into)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			table.insert(into, item)
		end
	end
end

local function apply(targets: { Instance }, value: number, xray: boolean, head: BasePart?)
	for _, item in targets do
		local amount = value
		if xray then
			local headish = item == head or (item:IsA("Decal") and item.Parent == head)
			amount = math.max(amount, if headish then 0.86 else 0.6)
		end
		(item :: any).LocalTransparencyModifier = amount
	end
end

local function ease(t: number): number
	local clamped = math.clamp(t, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

function Fade.Start(npc: Npc, from: number, to: number, now: number)
	local fade = npc.Fade
	if #fade.Targets == 0 then
		collect(npc.Model, fade.Targets)
	end
	fade.From, fade.To, fade.Start = from, to, now
	fade.Value = from
	apply(fade.Targets, from, fade.Xray, npc.Head)
end

function Fade.Step(npc: Npc, now: number): boolean
	local fade = npc.Fade
	local t = (now - fade.Start) / NpcLook.FadeSeconds
	fade.Value = fade.From + (fade.To - fade.From) * ease(t)
	apply(fade.Targets, fade.Value, fade.Xray, npc.Head)
	if t < 1 then
		return true
	end
	if fade.Value <= 0 and not fade.Xray then
		table.clear(fade.Targets)
	end
	return false
end

function Fade.Xray(npc: Npc, on: boolean)
	local fade = npc.Fade
	fade.Xray = on
	if #fade.Targets == 0 then
		collect(npc.Model, fade.Targets)
	end
	apply(fade.Targets, fade.Value, on, npc.Head)
	if not on and fade.Value <= 0 then
		table.clear(fade.Targets)
	end
end

function Fade.Ghost(model: Model, now: number, parent: Instance)
	if #ghosts >= NpcLook.GhostLimit then
		return
	end
	local ok, copy = pcall(model.Clone, model)
	if not ok or not copy or not copy:FindFirstChildWhichIsA("BasePart") then
		return
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.CastShadow = false
		elseif item:IsA("Humanoid") or item:IsA("Constraint") or item:IsA("JointInstance") then
			item:Destroy()
		end
	end
	copy.Parent = parent
	local ghost: Ghost = { Model = copy :: Model, Start = now, Targets = {} }
	collect(copy, ghost.Targets)
	table.insert(ghosts, ghost)
end

function Fade.StepGhosts(now: number)
	for index = #ghosts, 1, -1 do
		local ghost = ghosts[index]
		local t = (now - ghost.Start) / NpcLook.FadeSeconds
		if t >= 1 then
			ghost.Model:Destroy()
			ghosts[index] = ghosts[#ghosts]
			ghosts[#ghosts] = nil
		else
			apply(ghost.Targets, ease(t), false, nil)
		end
	end
end

function Fade.Clear(npc: Npc)
	local fade = npc.Fade
	apply(fade.Targets, 0, false, nil)
	table.clear(fade.Targets)
	fade.Value, fade.To, fade.Xray = 0, 0, false
end

function Fade.Destroy()
	for _, ghost in ghosts do
		ghost.Model:Destroy()
	end
	table.clear(ghosts)
end

return Fade
