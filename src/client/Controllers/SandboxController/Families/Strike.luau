--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Stance = require(ReplicatedStorage.Sandbox.Stance)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Types = require(script.Parent.Parent.Types)

export type Sight = { Aiming: boolean, Zoom: number, Scoped: boolean }

type Watch = { Model: Model, Limbs: string, Until: number, Tool: Tools.Tool, Melee: boolean, Charge: number }

local Strike = {}
local watches: { Watch } = {}
local vehicles: Instance? = nil
local speedShown: { [Humanoid]: number } = setmetatable({} :: any, { __mode = "k" })

function Strike.Npc(part: Instance): Model?
	local model = part.Parent
	if model and model:IsA("Model") and model:GetAttribute("Npc") ~= nil then
		return model
	end
	return nil
end

function Strike.Body(part: Instance): Model?
	local model = Strike.Npc(part)
	if model then
		return model
	end
	local parent = part.Parent
	if parent and parent:IsA("Model") and parent:FindFirstChildOfClass("Humanoid") then
		return parent
	end
	return nil
end

function Strike.Loose(part: BasePart): boolean
	if not part.Anchored then
		return true
	end
	if not vehicles or not vehicles.Parent then
		local sandbox = workspace:FindFirstChild("Sandbox")
		vehicles = sandbox and sandbox:FindFirstChild("Vehicles")
	end
	return vehicles ~= nil and part:IsDescendantOf(vehicles)
end

function Strike.Breakable(part: BasePart): boolean
	return part.Anchored and part:GetAttribute("Breakable") ~= nil
end

function Strike.Act(context: Types.Context, kind: Stance.Kind, side: number?, speed: number?, held: boolean?)
	context.Act(kind, side, speed, held)
	local npcs = context.Controllers.NpcController
	if kind == "Shot" and npcs then
		npcs:Hear(context.Muzzle())
	end
end

function Strike.Sound(
	context: Types.Context,
	path: string,
	at: Vector3 | Instance | nil,
	volume: number?,
	pitch: number?
)
	local audio = context.Controllers.AudioController
	if audio then
		audio:Play(path, at, volume, pitch)
	end
end

function Strike.Loop(context: Types.Context, path: string, at: Instance?): () -> ()
	local audio = context.Controllers.AudioController
	if audio then
		return audio:Loop(path, at)
	end
	return function() end
end

function Strike.Fx(context: Types.Context): any
	return context.Controllers.FxController
end

function Strike.Effect(
	context: Types.Context,
	kind: number,
	position: Vector3,
	direction: Vector3,
	amount: number
)
	local fx = Strike.Fx(context)
	if fx then
		fx:Play(kind, position, direction, amount)
	end
end

function Strike.Impact(
	context: Types.Context,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3,
	direction: Vector3
)
	if Strike.Body(part) then
		local splash = if kind == Body.Bullet then 3 elseif kind == Body.Sharp then 5 else amount / 5
		local effect = if kind == Body.Blunt or kind == Body.Fall then Wire.Thud else Wire.Goo
		Strike.Effect(context, effect, point, -direction, math.clamp(splash, 1, 14))
		if effect == Wire.Thud and amount >= 40 then
			Strike.Effect(context, Wire.Goo, point, -direction, math.clamp(amount / 8, 1, 10))
		end
	else
		local metal = part.Material == Enum.Material.Metal
			or part.Material == Enum.Material.DiamondPlate
			or part.Material == Enum.Material.CorrodedMetal
		Strike.Effect(
			context,
			if kind == Body.Bullet or metal then Wire.Spark else Wire.Dust,
			point,
			-direction,
			2
		)
	end
end

function Strike.Folk(
	context: Types.Context,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	reach: number,
	width: number,
	seen: { [any]: boolean }?
): Vector3?
	local folk = context.Controllers.CityFolkController
	local point: Vector3? = if folk then folk:Strike(origin, direction, reach, width, seen) else nil
	if point then
		local blunt = tool.Kind == Body.Blunt
		Strike.Effect(
			context,
			if blunt then Wire.Thud else Wire.Goo,
			point,
			-direction,
			if blunt then 8 else 4
		)
	end
	return point
end

function Strike.Push(part: BasePart, direction: Vector3, impulse: number)
	if part.Anchored or part.ReceiveAge ~= 0 or impulse <= 0 then
		return
	end
	local model = Strike.Npc(part)
	local unit = if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis
	if model then
		Ragdoll.Shove(model, part, unit * impulse * Sandbox.ImpulseScale * Ragdoll.Mass(model))
	else
		part:ApplyImpulseAtPosition(
			unit * impulse * Sandbox.ImpulseScale * math.min(part.AssemblyMass, 60),
			part.Position
		)
	end
end

local function feel(tool: Tools.Tool, charge: number): Combat.Weighted
	return {
		Weight = math.min(10, tool.Weight + 3 * charge),
		Auto = tool.Auto,
		Pellets = tool.Pellets,
		Cooldown = tool.Cooldown,
		Charge = tool.Charge,
		Knock = tool.Knock,
	}
end

function Strike.Confirm(
	context: Types.Context,
	tool: Tools.Tool,
	part: BasePart?,
	melee: boolean,
	charge: number
)
	local feedback = context.Feedback
	local weighted = feel(tool, charge)
	local stop = Combat.HitStop(weighted, melee)
	if stop > 0 then
		feedback.Stop(stop)
	end
	feedback.Kick(math.min(4.5, tool.Kick * (1 + 0.5 * charge)))
	feedback.Shake(Combat.Trauma(weighted, melee))
	local punch = Combat.FovPunch(weighted, melee, false)
	if punch > 0 then
		feedback.Punch(punch)
	end
	feedback.Haptic(Combat.Haptic(weighted, false))
	feedback.Marker(false)
	local model = part and Strike.Npc(part)
	if model and #watches < 12 and model:GetAttribute("Alive") ~= false then
		local limbs = model:GetAttribute("Limbs")
		table.insert(watches, {
			Model = model,
			Limbs = if type(limbs) == "string" then limbs else "",
			Until = os.clock() + Combat.DecisiveWindow + 0.25,
			Tool = tool,
			Melee = melee,
			Charge = charge,
		})
	end
end

local function decisive(watch: Watch): boolean
	local model = watch.Model
	if model:GetAttribute("Alive") == false then
		return true
	end
	local limbs = model:GetAttribute("Limbs")
	if type(limbs) ~= "string" or limbs == watch.Limbs then
		return false
	end
	local before = select(2, string.gsub(watch.Limbs, "[xb]", ""))
	local after = select(2, string.gsub(limbs, "[xb]", ""))
	watch.Limbs = limbs
	return after > before
end

function Strike.Step(context: Types.Context)
	if #watches == 0 then
		return
	end
	local now = os.clock()
	for index = #watches, 1, -1 do
		local watch = watches[index]
		if now > watch.Until or watch.Model.Parent == nil then
			table.remove(watches, index)
		elseif decisive(watch) then
			table.remove(watches, index)
			local feedback = context.Feedback
			local weighted = feel(watch.Tool, watch.Charge)
			feedback.Marker(true)
			feedback.Haptic("KO")
			feedback.Kick(math.min(4.5, watch.Tool.Kick * 1.5))
			local punch = Combat.FovPunch(weighted, watch.Melee, true)
			if punch > 0 then
				feedback.Punch(punch)
			end
			Strike.Sound(context, "UI/Decisive", nil, 0.8, 0.85)
		end
	end
end

function Strike.Speed(context: Types.Context, scale: number)
	local character = context.Character()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and speedShown[humanoid] ~= scale then
		speedShown[humanoid] = scale
		humanoid:SetAttribute("ToolSpeed", scale)
	end
end

function Strike.Zoom(sight: Sight, tool: Tools.Tool, dt: number)
	local goal = if sight.Aiming and tool.Zoom >= 3 then 1 else 0
	sight.Zoom += (goal - sight.Zoom) * math.min(1, dt * 12)
	if goal == 0 and sight.Zoom < 0.01 then
		sight.Zoom = 0
	end
	local camera = workspace.CurrentCamera
	if camera and sight.Zoom > 0 then
		local factor = 1 + (tool.Zoom - 1) * sight.Zoom
		local half = math.rad(camera.FieldOfView * 0.5)
		camera.FieldOfView = math.deg(2 * math.atan(math.tan(half) / factor))
	end
	local scoped = tool.Zoom >= 3 and sight.Zoom >= 0.6
	if scoped ~= sight.Scoped then
		sight.Scoped = scoped
		Players.LocalPlayer:SetAttribute("Scoped", scoped)
	end
end

function Strike.Unsight(sight: Sight)
	sight.Aiming, sight.Zoom = false, 0
	if sight.Scoped then
		sight.Scoped = false
		Players.LocalPlayer:SetAttribute("Scoped", false)
	end
end

function Strike.Aimed(
	params: RaycastParams,
	range: number,
	muzzle: Vector3,
	eye: Vector3,
	aim: Vector3,
	context: Types.Context?
): Vector3
	local along = math.max(0, (muzzle - eye):Dot(aim))
	local start = eye + aim * along
	local hit = workspace:Raycast(start, aim * range, params)
	local folk = context and context.Controllers.CityFolkController
	local traffic = context and context.Controllers.TrafficController
	local far = if hit then hit.Distance else range
	far = if traffic then traffic:Aim(start, aim, far) else far
	local point = start + aim * (if folk then folk:Aim(start, aim, far) else far)
	local offset = point - muzzle
	return if offset.Magnitude > 0.5 then offset.Unit else aim
end

function Strike.Root(context: Types.Context): BasePart?
	local character = context.Character()
	local root = character and character.PrimaryPart
	return root
end

function Strike.Held(context: Types.Context): Model?
	local character = context.Character()
	local held = character and character:FindFirstChild("HeldTool")
	return if held and held:IsA("Model") then held else nil
end

return Strike
