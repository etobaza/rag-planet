--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Progress = require(ReplicatedStorage.Config.Progress)
local Shapes = require(ReplicatedStorage.Sandbox.Shapes)

export type Prefs = {
	Shape: Shapes.Shape,
	Face: number?,
	Head: Color3?,
	Body: Color3?,
	Armed: boolean,
	Undying: boolean,
	Severing: boolean,
	Keep: boolean,
	Grave: boolean,
	Bystander: boolean,
}

local Prefs = {}

local defaults: Prefs = table.freeze({
	Shape = NpcConfig.Shapes.Standard,
	Face = nil,
	Head = nil,
	Body = nil,
	Armed = false,
	Undying = false,
	Severing = true,
	Keep = false,
	Grave = true,
	Bystander = true,
})

local function shape(value: any, id: number): Shapes.Shape
	local types = Progress.BodyTypes
	local index = if type(value) == "number" then value else 1
	if types[index] == "Mixed" then
		index = (id * 5) % (#types - 1) + 1
	end
	local shapes: { [string]: Shapes.Shape } = NpcConfig.Shapes :: any
	return shapes[types[index] or "Standard"] or NpcConfig.Shapes.Standard
end

local function face(value: any, id: number): number?
	local faces = Progress.DummyFaces
	local index = if type(value) == "number" then value else 1
	if faces[index] == "Mixed" then
		local pick = (id * 3) % (#faces - 1)
		return if pick == 0 then nil else pick + 2
	end
	return if index > 2 and faces[index] then index else nil
end

local function outfit(value: any): Color3?
	if type(value) ~= "number" or value == Progress.SettingByName.OutfitColor.Default then
		return nil
	end
	return Color3.fromRGB(value // 65536 % 256, value // 256 % 256, value % 256)
end

local function skin(value: any): Color3?
	local entry = if type(value) == "number" then Progress.Skins[value] else nil
	return if entry then entry.Color else nil
end

local armed: Prefs = table.clone(defaults)
armed.Armed = true
table.freeze(armed)

function Prefs.Read(progress: any, by: Player?, id: number): Prefs
	if not progress then
		return defaults
	elseif not by then
		return if progress:Forced("Armed") == true then armed else defaults
	end
	local function get(name: string): any
		return progress:Setting(by, name)
	end
	local clothes, tone = outfit(get("OutfitColor")), skin(get("DummySkin"))
	return {
		Shape = shape(get("BodyType"), id),
		Face = face(get("DummyFace"), id),
		Head = tone or clothes,
		Body = clothes or tone,
		Armed = get("Armed") == true,
		Undying = get("CantDie") == true,
		Severing = get("Severing") ~= false,
		Keep = get("KeepBodies") == true,
		Grave = get("Graves") ~= false,
		Bystander = get("Bystanders") ~= false,
	}
end

function Prefs.Paint(model: Model, prefs: Prefs)
	local head, body = prefs.Head, prefs.Body
	if not head and not body then
		return
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			local color = if part.Name == "Head" then head else body
			if color then
				part.Color = color
			end
		end
	end
end

return table.freeze(Prefs)
