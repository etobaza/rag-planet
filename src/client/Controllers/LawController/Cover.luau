--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Packets = require(ReplicatedStorage.Packets)

export type State = {
	Params: RaycastParams,
	Exclude: { Instance },
	At: number,
	FilterAt: number,
	Folder: Instance?,
}

local Cover = {}
local tune = Config.Tactics
local player = Players.LocalPlayer
local lift = Vector3.yAxis * tune.Muzzle
local hidden = { "Npcs", "Law", "Vehicles", "Charges", "Zones", "Gadgets", "Animals" }

function Cover.New(): State
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return { Params = params, Exclude = {}, At = 0, FilterAt = 0, Folder = nil }
end

local function refresh(state: State, clock: number)
	if clock < state.FilterAt then
		return
	end
	state.FilterAt = clock + 1
	local list = state.Exclude
	table.clear(list)
	local sandbox = workspace:FindFirstChild("Sandbox")
	state.Folder = sandbox and sandbox:FindFirstChild("Npcs")
	if sandbox then
		for _, name in hidden do
			local folder = sandbox:FindFirstChild(name)
			if folder then
				table.insert(list, folder)
			end
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(list, other.Character)
		end
	end
	state.Params.FilterDescendantsInstances = list
end

function Cover.Step(state: State, clock: number)
	if clock < state.At then
		return
	end
	state.At = clock + tune.Sight.Veil / 2
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	refresh(state, clock)
	local folder = state.Folder
	if not folder then
		return
	end
	local goal = root.Position + lift
	local id = player.UserId
	for _, model in folder:GetChildren() do
		if model:GetAttribute("Look") ~= id or model:GetAttribute("Law") == nil then
			continue
		end
		local body = model:FindFirstChild("HumanoidRootPart")
		if not body or not body:IsA("BasePart") then
			continue
		end
		local from = body.Position + lift
		local hit = workspace:Raycast(from, goal - from, state.Params)
		if hit then
			Packets.LawCover:Fire(model, hit.Position)
		end
	end
end

return Cover
