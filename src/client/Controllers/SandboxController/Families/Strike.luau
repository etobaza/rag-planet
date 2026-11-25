--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Types = require(script.Parent.Parent.Types)

export type Sight = { Aiming: boolean, Zoom: number, Scoped: boolean }

type Watch = { Model: Model, Limbs: string, Until: number, Tool: Tools.Tool, Melee: boolean, Charge: number }

local Strike = {}
local tracks: { [Animator]: { [string]: AnimationTrack | false } } = setmetatable({} :: any, { __mode = "k" })
local watches: { Watch } = {}
local speedShown: { [Humanoid]: number } = setmetatable({} :: any, { __mode = "k" })
local holds: { [string]: string } = { Pistol = "AimPistol", Rifle = "AimRifle", Heavy = "AimRifle" }
local bare: { [string]: boolean } = { Fists = true, Kick = true, Slam = true }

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

function Strike.Animator(context: Types.Context): Animator?
	local character = context.Character()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	return animator
end

function Strike.Track(context: Types.Context, name: string): AnimationTrack?
	local animator = Strike.Animator(context)
	if not animator then
		return nil
	end
	local cache = tracks[animator]
	if not cache then
		cache = {}
		tracks[animator] = cache
	end
	local track = cache[name]
	if track == nil then
		local rigs = ReplicatedStorage:FindFirstChild("Rigs")
		local folder = rigs and rigs:FindFirstChild("Animations")
		local animation = folder and folder:FindFirstChild(name)
		local loaded: AnimationTrack | false = false
		if animation and animation:IsA("Animation") then
			local ok, made = pcall(animator.LoadAnimation, animator, animation)
			if ok and made then
				made.Priority = if string.sub(name, 1, 3) == "Aim" or name == "HoldItem"
					then Enum.AnimationPriority.Action
					else Enum.AnimationPriority.Action3
				made.Looped = string.sub(name, 1, 3) == "Aim" or name == "HoldItem"
				loaded = made
			end
		end
		cache[name] = loaded
		track = loaded
	end
	if track == false or track == nil then
		return nil
	end
	return track :: AnimationTrack
end

function Strike.Play(context: Types.Context, name: string, speed: number?, fade: number?): AnimationTrack?
	local track = Strike.Track(context, name)
	if track then
		track:Play(fade or 0.08, 1, speed or 1)
	end
	return track
end

function Strike.Hold(context: Types.Context, tool: Tools.Tool, on: boolean)
	if bare[tool.Key] then
		return
	end
	local track = Strike.Track(context, holds[tool.Grip] or "HoldItem")
	if not track then
		return
	end
	if on and not track.IsPlaying then
		track:Play(0.15)
	elseif not on and track.IsPlaying then
		track:Stop(0.15)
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
	local goal = if sight.Aiming then 1 else 0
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
	aim: Vector3
): Vector3
	local along = math.max(0, (muzzle - eye):Dot(aim))
	local start = eye + aim * along
	local hit = workspace:Raycast(start, aim * range, params)
	local point = if hit then hit.Position else start + aim * range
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
