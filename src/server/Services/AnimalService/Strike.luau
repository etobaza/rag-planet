--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Packets = require(ReplicatedStorage.Packets)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Combo = require(script.Parent.Combo)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Walker = Types.Walker

local Strike = {}
local rules: Combo.Rules = {
	Points = Animals.ComboPoints,
	Window = Animals.ComboWindow,
	Grace = Animals.Grace,
	Burst = Animals.Burst,
	Refill = Animals.BurstRefill,
}

local function setting(context: Context, player: Player, name: string): boolean
	local progress = context.Services.ProgressService
	return progress ~= nil and progress:Setting(player, name) == true
end

local function optedIn(context: Context, player: Player): boolean
	local cached = context.Opted[player]
	if cached and context.Now - cached.Checked < 2 then
		return cached.On
	end
	local on = setting(context, player, "AnimalsAttack") and not setting(context, player, "Untouchable")
	context.Opted[player] = { Checked = context.Now, On = on }
	return on
end

function Strike.Collect(context: Context)
	local list = context.Walkers
	table.clear(list)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 or player:GetAttribute("Walking") ~= true then
			continue
		end
		local down = character:GetAttribute("Ragdoll") == true
		if context.Downs[player] and not down then
			local victim = context.Combos[player]
			if victim then
				Combo.Stood(victim, context.Now)
			end
		end
		context.Downs[player] = down
		if down or not optedIn(context, player) then
			continue
		end
		table.insert(list, {
			Player = player,
			Root = root,
			Position = root.Position,
			Velocity = root.AssemblyLinearVelocity,
		})
	end
end

function Strike.Hit(
	context: Context,
	animal: Types.Animal,
	walker: Walker,
	name: string,
	from: Vector3
): boolean
	local attack = Animals.Attacks[name]
	local player = walker.Player
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not attack or not humanoid or humanoid.Health <= 0 then
		return false
	end
	animal.Cooldowns[player] = context.Now + attack.Cooldown
	local victim = context.Combos[player]
	if not victim then
		victim = Combo.New(rules, context.Now)
		context.Combos[player] = victim
	end
	local damage, down =
		Combo.Hit(victim, { Damage = attack.Damage, Points = attack.Points }, rules, context.Now)
	if damage > 0 then
		humanoid.Health = math.max(1, humanoid.Health - damage)
	end
	local flat = (walker.Position - from) * Vector3.new(1, 0, 1)
	local direction = if flat.Magnitude > 0.1 then flat.Unit else -walker.Root.CFrame.LookVector
	local velocity = direction * attack.Knock * (1 - attack.Lift * 0.5)
		+ Vector3.yAxis * attack.Knock * attack.Lift
	if down then
		Packets.SandboxKnock:FireClient(player, velocity, 0, 0, attack.Shake, 0.3)
	else
		Packets.SandboxKnock:FireClient(player, velocity * 0.35, 1e6, 0, attack.Shake * 0.5, 0)
	end
	context.Services.FxService:Emit(Wire.Thud, walker.Position, -direction, math.max(2, damage))
	return true
end

function Strike.Forget(context: Context, player: Player)
	context.Combos[player] = nil
	context.Opted[player] = nil
	context.Downs[player] = nil
end

function Strike.Setting(context: Context, player: Player, name: string): boolean
	return setting(context, player, name)
end

return Strike
