--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Packets = require(ReplicatedStorage.Packets)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crash = require(script.Parent.Crash)
local Impacts = require(script.Parent.Impacts)
local Seating = require(script.Parent.Seating)
local Rubble = require(script.Parent.Parent.Parent.Utils.Rubble)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context
type Panel = Types.Panel

local Wreck = {}

local damage = Vehicles.Damage
local charcoal = Color3.fromRGB(34, 32, 30)
local random = Random.new()
local blastScale = 40 / 14

local function owner(vehicle: Vehicle, player: Player?)
	for _, item in vehicle.Physical do
		if not item.Anchored then
			pcall(item.SetNetworkOwner, item, player)
		end
	end
end

function Wreck.Owner(vehicle: Vehicle, player: Player?)
	owner(vehicle, player)
end

local function hide(panel: Panel)
	local parts: { Instance } = panel.Part:GetDescendants()
	table.insert(parts, panel.Part)
	for _, item in parts do
		if item:IsA("BasePart") then
			table.insert(
				panel.Looks,
				{ Part = item, Transparency = item.Transparency, CanQuery = item.CanQuery }
			)
			item.Transparency = 1
			item.CanQuery = false
		end
	end
end

function Wreck.Detach(context: Context, vehicle: Vehicle, panel: Panel, strength: number)
	local index = table.find(vehicle.Panels, panel)
	if panel.Detached or not index then
		return
	end
	panel.Detached = true
	local part = panel.Part
	local away = part.Position - vehicle.Chassis.Position
	local flat = Vector3.new(away.X, 0, away.Z)
	local direction = (if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis) + Vector3.new(0, 0.8, 0)
	local spin = Vector3.new(random:NextNumber(-6, 6), random:NextNumber(-6, 6), random:NextNumber(-6, 6))
	hide(panel)
	Rubble.Send(
		vehicle.Model,
		{ index },
		vehicle.Chassis.AssemblyLinearVelocity + direction * strength,
		spin,
		0
	)
	context.Services.FxService:Emit(Wire.Spark, part.Position, direction.Unit, 4)
end

local function refresh(context: Context, vehicle: Vehicle)
	local row = vehicle.Row
	local stage = Crash.Stage(vehicle.Health, row.Health, damage.Light, damage.Heavy)
	if stage ~= vehicle.Stage then
		vehicle.Stage = stage
		vehicle.Model:SetAttribute("Stage", stage)
	end
	local loose = Crash.Panels(vehicle.Health, row.Health, damage.Panel, damage.PanelStep, #vehicle.Panels)
	local detached = 0
	for _, panel in vehicle.Panels do
		if panel.Detached then
			detached += 1
		end
	end
	for _, panel in vehicle.Panels do
		if detached >= loose then
			break
		end
		if not panel.Detached then
			Wreck.Detach(context, vehicle, panel, 14)
			detached += 1
		end
	end
end

local function launcher(vehicle: Vehicle, center: Vector3): (BasePart) -> Vector3
	return function(seat: BasePart): Vector3
		local away = seat.Position - center
		local flat = Vector3.new(away.X, 0, away.Z)
		local direction = if flat.Magnitude > 0.1 then flat.Unit else vehicle.Chassis.CFrame.RightVector
		return direction * 34 + Vector3.yAxis * 46
	end
end

function Wreck.Explode(context: Context, vehicle: Vehicle, by: Player?)
	if vehicle.Wrecked then
		return
	end
	local row = vehicle.Row
	local model = vehicle.Model
	local chassis = vehicle.Chassis
	local engine = chassis:FindFirstChild("Engine")
	local center = if engine and engine:IsA("Attachment") then engine.WorldPosition else chassis.Position
	vehicle.Wrecked = true
	vehicle.WreckedAt = os.clock()
	vehicle.Health = 0
	vehicle.Stage = 3
	model:SetAttribute("Health", 0)
	model:SetAttribute("Stage", 3)
	model:SetAttribute("Wrecked", true)
	for _, prompt in vehicle.Prompts do
		prompt.Enabled = false
	end
	local culprit = by or vehicle.Driver or vehicle.LastDriver
	Seating.Clear(context, vehicle, launcher(vehicle, center))
	owner(vehicle, if Site.Inside(chassis.Position, 0) then nil else vehicle.Driver or vehicle.Coast)
	Drive.Park(vehicle.Rig, row)
	for _, panel in vehicle.Panels do
		Wreck.Detach(context, vehicle, panel, 26)
	end
	for _, item in vehicle.Painted do
		item.Color = item.Color:Lerp(charcoal, 0.78)
	end
	local blast = row.Blast
	if blast[1] > 0 then
		local combat = context.Services.CombatService
		combat.Hits.Explode(
			combat:Context(),
			center,
			blast[1],
			Body.Blast,
			blast[2],
			blast[3] * blastScale,
			culprit
		)
	end
	local fx = context.Services.FxService
	fx:Emit(Wire.Fire, center, Vector3.yAxis, 12)
	fx:Emit(Wire.Smoke, center, Vector3.yAxis, 16)
	local mass = chassis.AssemblyMass
	chassis:ApplyImpulse(Vector3.yAxis * mass * (if blast[1] > 0 then 30 else 8))
	chassis:ApplyAngularImpulse(
		Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.3, 0.3), random:NextNumber(-1, 1))
			* mass
			* chassis.Size.Magnitude
			* 0.6
	)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and (root.Position - center).Magnitude < 260 then
			Packets.VehicleCue:FireClient(
				player,
				Impacts.Cue.Wreck,
				model,
				center,
				Vector3.new(blast[1], 0, 0)
			)
		end
	end
	if culprit and context.Stunt then
		context.Stunt(culprit, "Wreck")
	end
end

function Wreck.Damage(context: Context, vehicle: Vehicle, amount: number, by: Player?)
	if vehicle.Wrecked or amount <= 0 then
		return
	end
	vehicle.Health = math.max(0, vehicle.Health - amount)
	vehicle.Model:SetAttribute("Health", vehicle.Health)
	if vehicle.Health <= 0 then
		Wreck.Explode(context, vehicle, by)
	else
		refresh(context, vehicle)
	end
end

function Wreck.Repair(vehicle: Vehicle)
	local row = vehicle.Row
	vehicle.Wrecked = false
	vehicle.Health = row.Health
	vehicle.Stage = 0
	vehicle.Strikes = 0
	vehicle.Aimed = 0
	local model = vehicle.Model
	model:SetAttribute("Health", row.Health)
	model:SetAttribute("Stage", 0)
	model:SetAttribute("Wrecked", false)
	for _, item in vehicle.Painted do
		item.Color = vehicle.Paint
	end
	for _, prompt in vehicle.Prompts do
		prompt.Enabled = true
	end
	if vehicle.Rig.Align then
		vehicle.Rig.Align.Enabled = true
	end
	table.clear(vehicle.Contacts)
end

return Wreck
