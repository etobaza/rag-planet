--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Types = require(script.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context
type Prey = Types.Prey
type Walker = Types.Walker

local Act = {}
local flat = Vector3.new(1, 0, 1)

local function wrap(angle: number): number
	return (angle + math.pi) % (math.pi * 2) - math.pi
end

function Act.Enter(context: Context, animal: Animal, state: string, seconds: number?, act: string?)
	animal.State = state
	animal.Act = act or ""
	animal.Since = context.Now
	animal.Until = context.Now + (seconds or math.huge)
	animal.Step = 0
	animal.Next = 0
	local anchor = animal.Anchor
	anchor:SetAttribute("State", state)
	anchor:SetAttribute("Act", animal.Act)
	anchor:SetAttribute("At", workspace:GetServerTimeNow())
end

function Act.Elapsed(context: Context, animal: Animal): number
	return context.Now - animal.Since
end

function Act.Done(context: Context, animal: Animal): boolean
	return context.Now >= animal.Until
end

function Act.Every(context: Context, animal: Animal, seconds: number, first: number?): boolean
	if animal.Next == 0 then
		animal.Next = animal.Since + (first or seconds)
	end
	if context.Now >= animal.Next then
		animal.Next += seconds
		animal.Step += 1
		return true
	end
	return false
end

function Act.Look(animal: Animal, point: Vector3?)
	if animal.Look == point then
		return
	end
	animal.Look = point
	animal.Anchor:SetAttribute("Look", point)
end

function Act.Forward(animal: Animal): Vector3
	return Vector3.new(-math.sin(animal.Yaw), 0, -math.cos(animal.Yaw))
end

function Act.Root(animal: Animal): CFrame
	return CFrame.new(animal.Position) * CFrame.Angles(0, animal.Yaw, 0)
end

function Act.Point(animal: Animal, offset: Vector3): Vector3
	return Act.Root(animal) * (offset * animal.Spec.Scale)
end

function Act.Mouth(animal: Animal): Vector3
	return Act.Point(animal, animal.Spec.Mouth)
end

function Act.Turn(animal: Animal, toward: Vector3, dt: number, rate: number?): number
	local offset = (toward - animal.Position) * flat
	if offset.Magnitude < 0.05 then
		return 0
	end
	local want = math.atan2(-offset.X, -offset.Z)
	local diff = wrap(want - animal.Yaw)
	local step = (rate or animal.Spec.Turn) * dt
	animal.Yaw = wrap(animal.Yaw + math.clamp(diff, -step, step))
	return diff
end

function Act.Glide(animal: Animal, dt: number)
	animal.Position += Act.Forward(animal) * animal.Speed * dt
end

function Act.Go(animal: Animal, toward: Vector3, speed: number, dt: number, accel: number?): number
	local diff = Act.Turn(animal, toward, dt)
	local distance = ((toward - animal.Position) * flat).Magnitude
	local want = speed * math.clamp(1 - math.abs(diff) / (math.pi * 0.8), 0.2, 1)
	if dt > 0 then
		want = math.min(want, distance / dt)
	end
	local rate = (accel or math.max(speed * 2.5, 8)) * dt
	animal.Speed += math.clamp(want - animal.Speed, -rate, rate)
	Act.Glide(animal, dt)
	return distance
end

function Act.Approach(animal: Animal, target: Vector3, speed: number, dt: number, accel: number?): number
	local spec = animal.Spec
	local snout = -spec.Mouth.Z * spec.Scale
	local distance = ((target - animal.Position) * flat).Magnitude
	local close = distance < snout + 6
	local diff = Act.Turn(animal, target, dt, spec.Turn * (if close then 2.5 else 1))
	local align =
		math.clamp(1 - math.abs(diff) / (if close then 0.7 else math.pi * 0.8), if close then 0 else 0.2, 1)
	local want = speed * align
	if dt > 0 then
		want = math.clamp((distance - snout * 0.9) / dt, -speed * 0.3 * align, want)
	end
	local rate = (accel or math.max(speed * 2.5, 8)) * dt
	animal.Speed += math.clamp(want - animal.Speed, -rate, rate)
	Act.Glide(animal, dt)
	return distance
end

function Act.Halt(animal: Animal, dt: number, decel: number?)
	local rate = (decel or 30) * dt
	animal.Speed = math.max(0, animal.Speed - rate)
	Act.Glide(animal, dt)
end

function Act.Height(animal: Animal, y: number, dt: number, rate: number)
	local position = animal.Position
	local step = rate * dt
	animal.Position =
		Vector3.new(position.X, position.Y + math.clamp(y - position.Y, -step, step), position.Z)
end

function Act.Inside(pen: Types.Pen, position: Vector3, margin: number?): boolean
	local pad = margin or 0
	if pen.Radius then
		return ((position - pen.Center) * flat).Magnitude <= pen.Radius + pad
	end
	local offset = pen.CFrame:PointToObjectSpace(position)
	local half = pen.Size / 2
	return math.abs(offset.X) <= half.X + pad
		and math.abs(offset.Z) <= half.Z + pad
		and offset.Y >= -half.Y - pad - 2
		and offset.Y <= half.Y + pad + 4
end

function Act.Clamp(animal: Animal, inset: number)
	local pen = animal.Pen
	local position = animal.Position
	if pen.Radius then
		local offset = (position - pen.Center) * flat
		local limit = math.max(1, pen.Radius - inset)
		if offset.Magnitude > limit then
			local fixed = pen.Center + offset.Unit * limit
			animal.Position = Vector3.new(fixed.X, position.Y, fixed.Z)
		end
		return
	end
	local grow = if pen.Open then animal.Spec.Numbers.Roam or 0 else 0
	local local_ = pen.CFrame:PointToObjectSpace(position)
	local half = pen.Size / 2
	local x = math.clamp(local_.X, -half.X + inset - grow, half.X - inset + grow)
	local z = math.clamp(local_.Z, -half.Z + inset - grow, half.Z - inset + grow)
	if x ~= local_.X or z ~= local_.Z then
		local fixed = pen.CFrame:PointToWorldSpace(Vector3.new(x, local_.Y, z))
		animal.Position = Vector3.new(fixed.X, position.Y, fixed.Z)
	end
end

function Act.Spot(context: Context, animal: Animal, radius: number?, inset: number?): Vector3
	local pen = animal.Pen
	local pad = inset or 4
	if pen.Radius then
		local angle = context.Random:NextNumber(0, math.pi * 2)
		local reach =
			context.Random:NextNumber(0, math.max(1, math.min(radius or pen.Radius, pen.Radius) - pad))
		return pen.Center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach
	end
	local half = pen.Size / 2
	local limitX = math.max(0.5, half.X - pad)
	local limitZ = math.max(0.5, half.Z - pad)
	local x, z = context.Random:NextNumber(-limitX, limitX), context.Random:NextNumber(-limitZ, limitZ)
	if radius then
		local around = pen.CFrame:PointToObjectSpace(pen.Home)
		x = math.clamp(around.X + context.Random:NextNumber(-radius, radius), -limitX, limitX)
		z = math.clamp(around.Z + context.Random:NextNumber(-radius, radius), -limitZ, limitZ)
	end
	local point = pen.CFrame:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(point.X, pen.Floor, point.Z)
end

function Act.Prey(context: Context, animal: Animal, range: number?, from: Vector3?): Prey?
	local bold: number = animal.Data.Bold or 1
	if bold <= 0 then
		return nil
	end
	local origin = from or animal.Position
	local best: Prey? = nil
	local gap = (range or math.huge) * bold
	local pen = animal.Pen
	local now = context.Now
	for _, prey in context.Prey do
		if not pen.Inside[prey.Model] or context.Held[prey.Model] then
			continue
		end
		local skip = animal.Skip[prey.Model]
		if skip and skip > now then
			continue
		end
		local distance = (prey.Position - origin).Magnitude
		if distance < gap then
			best, gap = prey, distance
		end
	end
	return best
end

function Act.Fresh(context: Context, animal: Animal, prey: Prey?): Prey?
	if not prey then
		return nil
	end
	for _, current in context.Prey do
		if current.Model == prey.Model then
			if animal.Pen.Inside[current.Model] and not context.Held[current.Model] then
				return current
			end
			return nil
		end
	end
	return nil
end

function Act.Walker(context: Context, animal: Animal, range: number, from: Vector3?): Walker?
	local bold: number = animal.Data.Bold or 1
	if bold <= 0 then
		return nil
	end
	local origin = from or animal.Position
	local best: Walker? = nil
	local gap = range * bold
	local now = context.Now
	for _, walker in context.Walkers do
		local ready = animal.Cooldowns[walker.Player]
		if ready and ready > now then
			continue
		end
		if not Act.Inside(animal.Pen, walker.Position, 4) then
			continue
		end
		local distance = (walker.Position - origin).Magnitude
		if distance < gap then
			best, gap = walker, distance
		end
	end
	return best
end

function Act.Ignore(context: Context, animal: Animal, model: Model?)
	if model then
		animal.Skip[model] = context.Now + animal.Spec.Skip
	end
end

function Act.Hit(
	context: Context,
	part: BasePart,
	kind: number,
	amount: number,
	impulse: Vector3,
	detail: any?
): boolean
	return context.Services.NpcService:Hit(
		part,
		kind,
		amount,
		part.Position,
		impulse * 40,
		nil,
		false,
		detail
	)
end

function Act.Launch(context: Context, model: Model, velocity: Vector3)
	local npcs = context.Services.NpcService
	npcs:Ragdoll(model, 3)
	local torso = model:FindFirstChild("UpperTorso") or model.PrimaryPart
	if torso and torso:IsA("BasePart") then
		npcs:Hit(torso, 1, 0, torso.Position, velocity * 40, nil, false)
	end
end

function Act.Fx(context: Context, kind: number, position: Vector3, direction: Vector3, amount: number)
	context.Services.FxService:Emit(kind, position, direction, amount)
end

function Act.Splash(context: Context, animal: Animal, position: Vector3, amount: number)
	Act.Fx(context, if animal.Spec.Water then Wire.Splash else Wire.Dust, position, Vector3.yAxis, amount)
end

function Act.Caption(target: Instance, text: string)
	target:SetAttribute("Caption", text)
	target:SetAttribute("CaptionAt", workspace:GetServerTimeNow())
	if not CollectionService:HasTag(target, "SandboxCaption") then
		CollectionService:AddTag(target, "SandboxCaption")
	end
end

function Act.Scare(context: Context, position: Vector3, radius: number, seconds: number)
	local npcs = context.Services.NpcService
	if npcs.Scare then
		npcs:Scare(position, radius, seconds)
	end
end

function Act.Seen(context: Context, position: Vector3, radius: number, seconds: number?)
	local npcs = context.Services.NpcService
	if npcs.Incident then
		npcs:Incident(position, radius, seconds or 6)
	end
end

function Act.Say(context: Context, model: Model, key: string)
	local npcs = context.Services.NpcService
	if npcs.Say then
		npcs:Say(model, key, true)
	end
end

function Act.Range(context: Context, low: number, high: number): number
	return context.Random:NextNumber(low, high)
end

function Act.Pick(context: Context, animal: Animal, options: { string }): string
	local choice = options[context.Random:NextInteger(1, #options)]
	if choice == animal.Last then
		animal.Streak += 1
		if animal.Streak >= 2 then
			for _, other in options do
				if other ~= animal.Last then
					choice = other
					break
				end
			end
		end
	end
	if choice ~= animal.Last then
		animal.Streak = 1
	end
	animal.Last = choice
	return choice
end

function Act.Part(model: Model, name: string): BasePart?
	local part = model:FindFirstChild(name)
	return if part and part:IsA("BasePart") and not part:GetAttribute("Severed") then part else nil
end

return Act
