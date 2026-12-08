--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)

type Vital = {
	Humanoid: Humanoid,
	Last: number,
	HurtAt: number,
	Links: { RBXScriptConnection },
}

local Vitals = {}
local spec = Sandbox.Regen
local vitals: { [Player]: Vital } = {}
local stepAt = 0

local function stock(item: Instance)
	if item.Name == "Health" and item:IsA("Script") then
		task.defer(item.Destroy, item)
	end
end

function Vitals.Release(player: Player)
	local vital = vitals[player]
	if vital then
		vitals[player] = nil
		for _, link in vital.Links do
			link:Disconnect()
		end
	end
end

function Vitals.Bind(player: Player, character: Model)
	Vitals.Release(player)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local vital: Vital = { Humanoid = humanoid, Last = humanoid.Health, HurtAt = 0, Links = {} }
	for _, item in character:GetChildren() do
		stock(item)
	end
	table.insert(vital.Links, character.ChildAdded:Connect(stock))
	table.insert(
		vital.Links,
		humanoid.HealthChanged:Connect(function(value: number)
			if value < vital.Last - 0.01 then
				vital.HurtAt = os.clock()
			end
			vital.Last = value
		end)
	)
	vitals[player] = vital
end

function Vitals.Step(now: number)
	if now < stepAt then
		return
	end
	stepAt = now + spec.Tick
	for _, vital in vitals do
		local humanoid = vital.Humanoid
		local health, most = humanoid.Health, humanoid.MaxHealth
		if health <= 0 or health >= most then
			continue
		end
		local rate = if now - vital.HurtAt >= spec.Rest then spec.Rested else spec.Rate
		vital.Last = math.min(most, health + most * rate * spec.Tick)
		humanoid.Health = vital.Last
	end
end

function Vitals.Clear()
	for player in vitals do
		Vitals.Release(player)
	end
end

return Vitals
