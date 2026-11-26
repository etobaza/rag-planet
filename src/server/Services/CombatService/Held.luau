--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local ToolArt = require(ReplicatedStorage.Sandbox.ToolArt)
local Types = require(script.Parent.Types)

type Cache = { Character: Model, Models: { [number]: Model } }

local Held = {}
local bare: { [string]: boolean } =
	{ Hand = true, Fists = true, Kick = true, Slam = true, CPR = true, Talk = true }
local caches: { [Types.Fighter]: Cache } = setmetatable({} :: any, { __mode = "k" })
local fallbacks: { [Model]: boolean } = setmetatable({} :: any, { __mode = "k" })
local defaultGrip = CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0)

local function build(key: string, grip: string, gilded: boolean, id: number): Model
	local model = ToolArt.Held(key, grip)
	if not ToolArt.Authored(key) then
		fallbacks[model] = true
	end
	model:ScaleTo(Sandbox.HeldScale)
	if gilded then
		ToolArt.Gild(model)
	end
	model.Name = "HeldTool"
	model:SetAttribute("Tool", id)
	CollectionService:AddTag(model, "HeldTool")
	return model
end

function Held.Attach(_context: Types.Context, fighter: Types.Fighter)
	local old = fighter.Held
	if old and old.Parent then
		old.Parent = nil
	end
	fighter.Held = nil
	local tool = fighter.Tool
	local character = fighter.Player.Character
	local hand = character and character:FindFirstChild("RightHand")
	if not tool or bare[tool.Key] or not character or not hand or not hand:IsA("BasePart") then
		return
	end
	local previous = caches[fighter]
	local cache: Cache = if previous and previous.Character == character
		then previous
		else { Character = character, Models = {} }
	caches[fighter] = cache
	local gilded = tool.Gold and fighter.Player:GetAttribute("Gold") == true
	local slot = tool.Id * 2 + (if gilded then 1 else 0)
	local cached: Model? = cache.Models[slot]
	local stale = cached ~= nil and fallbacks[cached] == true and ToolArt.Authored(tool.Key)
	if cached and stale then
		cached:Destroy()
	end
	local model = if cached and not stale then cached else build(tool.Key, tool.Grip, gilded, tool.Id)
	cache.Models[slot] = model
	local handle = model.PrimaryPart :: BasePart
	local weld = handle:FindFirstChild("HeldWeld") :: Weld?
	if not weld then
		local made = Instance.new("Weld")
		made.Name = "HeldWeld"
		made.Parent = handle
		weld = made
	end
	local mount = hand:FindFirstChild("RightGripAttachment")
	local grip = handle:FindFirstChild("Grip")
	local joint = weld :: Weld
	joint.Part0, joint.Part1 = hand, handle
	joint.C0 = if mount and mount:IsA("Attachment") then mount.CFrame else defaultGrip
	joint.C1 = if grip and grip:IsA("Attachment") then grip.CFrame else CFrame.identity
	model.Parent = character
	fighter.Held = model
end

return Held
