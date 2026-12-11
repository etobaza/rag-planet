--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local ToolArt = require(ReplicatedStorage.Sandbox.ToolArt)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Weapon = {}
local defaultGrip = CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0)

local function build(npc: Npc, key: string, hand: BasePart): Model?
	local tool = Tools.ByKey[key]
	if not tool then
		return nil
	end
	local model = ToolArt.Held(key, tool.Grip)
	model:ScaleTo(Sandbox.HeldScale * npc.Scale)
	model.Name = "Weapon"
	model:SetAttribute("Key", key)
	local handle = model.PrimaryPart :: BasePart
	local mount = hand:FindFirstChild("RightGripAttachment")
	local grip = handle:FindFirstChild("Grip")
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = hand, handle
	weld.C0 = if mount and mount:IsA("Attachment") then mount.CFrame else defaultGrip
	weld.C1 = if grip and grip:IsA("Attachment") then grip.CFrame else CFrame.identity
	weld.Parent = handle
	model.Parent = npc.Model
	return model
end

function Weapon.Clear(npc: Npc)
	local held = npc.Weapon
	npc.Weapon = nil
	if held then
		held:Destroy()
	end
end

function Weapon.Refresh(npc: Npc)
	local key = npc.Model:GetAttribute("Weapon")
	local hand: BasePart? = npc.Parts.RightHand
	local armed = type(key) == "string"
		and npc.Alive
		and hand ~= nil
		and hand.Parent == npc.Model
		and string.sub(npc.Limbs, 4, 4) ~= "x"
	local held = npc.Weapon
	if held and (not armed or held:GetAttribute("Key") ~= key) then
		Weapon.Clear(npc)
	end
	if armed and hand and not npc.Weapon then
		npc.Weapon = build(npc, key :: string, hand)
	end
end

return table.freeze(Weapon)
