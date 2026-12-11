--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ArmsData = require(ReplicatedStorage.Sandbox.Arms)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local ToolArt = require(ReplicatedStorage.Sandbox.ToolArt)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Folders = require(script.Parent.Parent.Parent.Utils.SandboxFolders)
local Prefs = require(script.Parent.Prefs)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Gear = {}
local config = NpcConfig.Arms
local loose: { Model } = {}
local random = Random.new()
local owned: { Tools.Tool } = {}

local function prune()
	for index = #loose, 1, -1 do
		if loose[index].Parent == nil then
			table.remove(loose, index)
		end
	end
end

function Gear.Drop(key: string, frame: CFrame, velocity: Vector3): Model?
	local tool = Tools.ByKey[key]
	if not tool then
		return nil
	end
	prune()
	while #loose >= config.Loose do
		local oldest = table.remove(loose, 1) :: Model
		oldest:Destroy()
	end
	local model = ToolArt.Held(key, tool.Grip)
	model.Name = "Loose" .. key
	local handle = model.PrimaryPart :: BasePart
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide, item.CanQuery, item.CanTouch, item.Massless = true, true, false, false
		end
	end
	model:PivotTo(frame)
	model:SetAttribute("Loose", key)
	model.Parent = Folders.Get("Loose")
	handle:SetNetworkOwner(nil)
	handle.AssemblyLinearVelocity = velocity
	handle.AssemblyAngularVelocity = Vector3.new(random:NextNumber(-6, 6), random:NextNumber(-6, 6), 0)
	table.insert(loose, model)
	Debris:AddItem(model, config.LooseSeconds)
	return model
end

function Gear.Nearest(at: Vector3, radius: number): Model?
	prune()
	local best: Model?, gap = nil, radius
	for _, model in loose do
		local distance = (model:GetPivot().Position - at).Magnitude
		if distance < gap then
			best, gap = model, distance
		end
	end
	return best
end

function Gear.Take(model: Model): string?
	local index = table.find(loose, model)
	if not index or model.Parent == nil then
		return nil
	end
	table.remove(loose, index)
	local key = model:GetAttribute("Loose")
	model:Destroy()
	return if type(key) == "string" then key else nil
end

function Gear.Count(): number
	prune()
	return #loose
end

local function medic(npc: Npc): string
	return if npc.Defib then "Defibrillator" else "Medkit"
end

function Gear.Choose(npc: Npc, prefs: Prefs.Prefs, progress: any, by: Player?): string?
	if not prefs.Armed then
		return nil
	end
	local heavy = ArmsData.Heavy
	if npc.Role == "Brute" then
		return heavy[npc.Id // NpcConfig.Roles.Brute % #heavy + 1]
	end
	local every = NpcConfig.Roles.Armed
	if npc.Id % every ~= 0 then
		return if npc.Kit then medic(npc) else nil
	end
	local choice = ArmsData.Decode(prefs.With)
	if choice.Kind == "Clubs" or not by or not progress then
		local weapons = NpcConfig.ArmedWeapons
		return weapons[npc.Id // every % #weapons + 1]
	elseif choice.Kind == "Tool" then
		local tool = Tools.Get(choice.Tool)
		local row = tool and ArmsData.Row(tool.Key)
		return if tool and row and row.Use ~= "Bare" and progress:Owns(by, tool.Id) then tool.Key else nil
	end
	table.clear(owned)
	for _, tool in Tools.List do
		if progress:Owns(by, tool.Id) then
			table.insert(owned, tool)
		end
	end
	return ArmsData.Pick(choice, owned :: any, random:NextNumber())
end

return table.freeze(Gear)
