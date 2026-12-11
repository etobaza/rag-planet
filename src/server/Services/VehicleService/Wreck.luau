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
local Dents = require(script.Parent.Dents)
local Impacts = require(script.Parent.Impacts)
local Loose = require(script.Parent.Loose)
local Parts = require(script.Parent.Parts)
local Seating = require(script.Parent.Seating)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context

local Wreck = {}

local damage = Vehicles.Damage
local charcoal = Color3.fromRGB(34, 32, 30)
local random = Random.new()
local blastScale = 40 / 14
local fuse = 0

local function shed(context: Context, vehicle: Vehicle, panel: Types.Piece, strength: number)
	local away = panel.Part.Position - vehicle.Chassis.Position
	local flat = Vector3.new(away.X, 0, away.Z)
	local direction = (if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis) + Vector3.new(0, 0.8, 0)
	Parts.Detach(context, vehicle, panel, direction * strength)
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
		if panel.Gone then
			detached += 1
		end
	end
	for _, panel in vehicle.Panels do
		if detached >= loose then
			break
		end
		if not panel.Gone then
			shed(context, vehicle, panel, 14)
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
	vehicle.Burning = nil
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
	local holder = vehicle.Driver or vehicle.Coast or Loose.Holder(vehicle)
	if Site.Inside(chassis.Position, 0) then
		holder = nil
	elseif holder then
		vehicle.Loose = math.max(vehicle.Loose or 0, vehicle.WreckedAt + Vehicles.Loose.Wake)
	end
	Loose.Own(vehicle, holder)
	Loose.Topple(vehicle)
	Drive.Park(vehicle.Rig, row)
	Parts.Scatter(context, vehicle, 26)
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
	local skew = Vector3.new(random:NextNumber(-0.15, 0.15), 0, random:NextNumber(-0.15, 0.15))
	Loose.Push(
		vehicle,
		Vector3.yAxis * mass * (if blast[1] > 0 then 30 else 8),
		chassis.CFrame * (chassis.Size * skew)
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
	if context.Wrecked then
		context.Wrecked(model, culprit)
	end
end

local function ignite(context: Context, vehicle: Vehicle, by: Player?)
	fuse += 1
	local token = fuse
	vehicle.Burning = token
	vehicle.Stage = 3
	vehicle.Model:SetAttribute("Stage", 3)
	local engine = vehicle.Chassis:FindFirstChild("Engine")
	local center = if engine and engine:IsA("Attachment")
		then engine.WorldPosition
		else vehicle.Chassis.Position
	context.Services.FxService:Emit(Wire.Fire, center, Vector3.yAxis, 5)
	task.delay(Vehicles.Parts.Fuse, function()
		if vehicle.Burning == token and context.ByModel[vehicle.Model] == vehicle then
			Wreck.Explode(context, vehicle, by)
		end
	end)
end

function Wreck.Damage(context: Context, vehicle: Vehicle, amount: number, by: Player?, kind: number?)
	if vehicle.Wrecked or amount <= 0 then
		return
	end
	local burning = vehicle.Burning ~= nil
	vehicle.Health = math.max(0, vehicle.Health - amount)
	vehicle.Model:SetAttribute("Health", vehicle.Health)
	if vehicle.Health > 0 then
		refresh(context, vehicle)
	elseif kind ~= Body.Bullet then
		Wreck.Explode(context, vehicle, by)
	elseif not burning then
		ignite(context, vehicle, by)
	end
end

function Wreck.Repair(vehicle: Vehicle)
	local row = vehicle.Row
	vehicle.Wrecked = false
	vehicle.Burning = nil
	Parts.Restore(vehicle)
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
	Loose.Righten(vehicle)
	table.clear(vehicle.Contacts)
	Dents.Clear(vehicle)
end

return Wreck
