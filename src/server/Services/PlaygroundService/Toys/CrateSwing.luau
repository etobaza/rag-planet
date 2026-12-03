--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local CrateSwing = {}
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	local hinge = CFrame.new(0, 28, 0)
	local pivot = Shape.Root(model).CFrame * hinge
	for _, x in { -8.4, 8.4 } do
		Shape.Part(model, "Frame", Vector3.new(1.3, 29, 1.3), CFrame.new(x, 14.5, 0), colors.Yellow, metal)
		Shape.Part(model, "Footing", Vector3.new(2.7, 0.7, 8.5), CFrame.new(x, 0.35, 0), colors.Concrete)
	end
	Shape.Part(model, "Frame", Vector3.new(18.9, 1.5, 1.9), CFrame.new(0, 29.24, 0), colors.Yellow, metal)
	local chain = Shape.Part(
		model,
		"Chains",
		Vector3.new(0.4, 15.2, 0.4),
		CFrame.new(-2.03, 20.55, 0),
		colors.Dark,
		metal,
		false
	)
	Shape.Moving(chain, "Hinge", Vector3.xAxis, 55, pivot)
	local other = Shape.Part(
		model,
		"ChainB",
		Vector3.new(0.4, 15.2, 0.4),
		CFrame.new(2.03, 20.55, 0),
		colors.Dark,
		metal,
		false
	)
	other:SetAttribute("Owner", "Chains")
	local crate = Shape.Part(
		model,
		"Crate",
		Vector3.new(6.55, 6.04, 6.22),
		CFrame.new(0, 9.92, 0),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Shape.Moving(crate, "Hinge", Vector3.xAxis, 55, pivot)
	Shape.Part(model, "Deck", Vector3.new(14.6, 0.5, 25.4), CFrame.new(0, 6, 3.05), colors.Dark, metal)
	Shape.Part(
		model,
		"Ramp",
		Vector3.new(11.7, 0.46, math.sqrt(10 ^ 2 + 5.85 ^ 2)),
		CFrame.new(0, 3.095, -14.55) * CFrame.Angles(-math.atan(5.85 / 10), 0, 0),
		colors.Dark,
		metal
	)
	Shape.Marker(model, "Hinge", hinge)
	Shape.Marker(model, "Approach", CFrame.new(0, 0, -21.0))
	Shape.Marker(model, "Stand", CFrame.new(0, 6.25, -3.3))
	Shape.Marker(model, "Control", CFrame.new(10.8, 0, 5))
end

local function strikeAt(point: Vector3, half: Vector3, poses: { CFrame }): boolean
	for _, pose in poses do
		local at = pose:PointToObjectSpace(point)
		local x = math.max(0, math.abs(at.X) - half.X)
		local y = math.max(0, math.abs(at.Y) - half.Y)
		local z = math.max(0, math.abs(at.Z) - half.Z)
		if x * x + y * y + z * z < 1.21 then
			return true
		end
	end
	return false
end

local function sweep(
	context: Types.Context,
	crate: BasePart,
	previous: CFrame,
	current: CFrame,
	velocity: Vector3,
	operator: Player,
	hitAt: { [Instance]: number }
)
	local speed = velocity.Magnitude
	if speed <= 6 then
		return
	end
	local delta = current.Position - previous.Position
	local samples = math.max(1, math.ceil(delta.Magnitude / 1.7))
	local poses = table.create(samples)
	for index = 1, samples do
		poses[index] = previous:Lerp(current, index / samples)
	end
	local center = previous.Position:Lerp(current.Position, 0.5)
	local extent = crate.Size.Magnitude + 1.7
	local width = Vector3.new(math.abs(delta.X), math.abs(delta.Y), math.abs(delta.Z))
	local half = crate.Size / 2
	local models, people = Crowd.Query(context, CFrame.new(center), Vector3.one * extent + width, true)
	local now = os.clock()
	local fling = velocity * 1.06 + Vector3.yAxis * 8
	for index, body in models do
		local torso = Crowd.Torso(body)
		if torso and index <= 8 and (hitAt[body] or 0) <= now and strikeAt(torso.Position, half, poses) then
			hitAt[body] = now + 0.8
			Crowd.Strike(context, torso, fling, Body.Blunt, 10 + speed * 0.5, "Crate", operator)
			Crowd.Caption(body, "Swept off by a crate")
			Crowd.Say(context, body, "Flying")
			Crowd.Shake(context, crate.Position, math.min(speed / 220, 0.4))
			Crowd.Fx(context, Wire.Thud, torso.Position, velocity.Unit, math.min(speed, 50))
			Sfx.Play(context, crate, "Hit", "Wood")
		end
	end
	for _, person in people do
		local character, root = person.Character, Crowd.Root(person)
		if character and root and (hitAt[character] or 0) <= now and strikeAt(root.Position, half, poses) then
			if Crowd.Knock(context, person, fling, "Crate") then
				hitAt[character] = now + 0.8
			end
		end
	end
end

function CrateSwing.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "SwingCrate", base * CFrame.new(0, 0, 3), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local swing = Motion.Group(model, { "Chains", "Crate" })
	local crate = Shape.Need(model, "Crate")
	local approach = Shape.Attachment(model, "Approach")
		or Shape.Marker(model, "Approach", CFrame.new(0, 0, -12))
	local stand = Shape.Attachment(model, "Stand") or Shape.Marker(model, "Stand", CFrame.new(0, 0, -4))
	Shape.Spot(context, "Drop", stand.WorldCFrame)
	Shape.Spot(context, "Watch", approach.WorldCFrame)

	local joint = Instance.new("Weld")
	joint.Name = "CratePivot"
	joint.C0 = root.CFrame:ToObjectSpace(swing.Pivot)
	joint.C1 = swing.Primary.CFrame:ToObjectSpace(swing.Pivot)
	joint.Part0, joint.Part1 = root, swing.Primary
	joint.Parent = swing.Primary
	for _, part in swing.Parts do
		part.Anchored = false
	end
	local range = math.min(55, swing.Primary:GetAttribute("Range") :: number? or 55)
	local pendulum = GlideRig.Joint(joint, Vector3.xAxis, true)
	local hang = joint.C1:Inverse() * swing.Primary.CFrame:ToObjectSpace(crate.CFrame)
	local firstSwing = 1.17
	local halfSwing = 0.92
	local motion: { Glide.Segment } = {}
	local apexes: { { Time: number, Size: number } } = {}
	do
		local previousAngle, elapsed, size, sign = 0, 0, 1, -1
		while size > 0.035 do
			local seconds = if #motion == 0 then firstSwing else halfSwing
			table.insert(motion, Glide.Ease("SineInOut", seconds, previousAngle, sign * size * range))
			elapsed += seconds
			table.insert(apexes, { Time = elapsed, Size = size })
			previousAngle = sign * size * range
			sign = -sign
			size *= if #motion == 1 then 0.84 else 0.88
		end
		table.insert(motion, Glide.Ease("SineInOut", halfSwing, previousAngle, 0))
	end
	local function crateAt(): CFrame
		return root.CFrame * GlideRig.Pose(pendulum, GlideRig.Value(pendulum)) * hang
	end

	local token = 0
	local fetchToken = 0
	local busy = false
	local fetching = false
	local used: { [number]: boolean } = {}
	local hitAt: { [Instance]: number } = {}
	local job: Types.Job? = nil
	local control: Controls.Control

	local function swingIt(player: Player)
		if busy then
			return
		end
		busy = true
		token += 1
		local run = token
		control.Enable(false)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "CrateSwing")
		end
		table.clear(hitAt)
		Crowd.Caption(model, "Heads up!")
		Sfx.Play(context, root, "World", "Ratchet")
		Crowd.Seen(context, stand.WorldPosition, "Toy", 60)
		local previous = crateAt()
		job = Jobs.Every(context, "CrateSwing", 0.1, function(dt)
			if run ~= token then
				return false
			end
			local current = crateAt()
			sweep(
				context,
				crate,
				previous,
				current,
				(current.Position - previous.Position) / dt,
				player,
				hitAt
			)
			previous = current
			return true
		end)
		local length = GlideRig.Play(pendulum, motion)
		for _, apex in apexes do
			if apex.Size > 0.15 then
				task.delay(apex.Time, function()
					if run == token then
						Sfx.Play(context, crate, "Gadget", "RopeCreak", 0.6 * apex.Size, 0.75)
					end
				end)
			end
		end
		task.wait(firstSwing)
		if run ~= token then
			return
		end
		Sfx.Play(context, crate, "World", "Creak")
		Sfx.Play(context, crate, "World", "Whoosh")
		task.wait(length - firstSwing)
		if run ~= token then
			return
		end
		Jobs.Stop(job)
		job = nil
		busy = false
		control.Enable(true)
	end

	local function send()
		if fetching then
			return
		end
		fetching = true
		fetchToken += 1
		local request = fetchToken
		local function current(): boolean
			return fetching and request == fetchToken
		end
		Crowd.Fetch(context, {
			At = approach.WorldCFrame + Vector3.yAxis * 2,
			Walk = approach.WorldPosition,
			Near = 3.8,
			Owner = model,
			IsCurrent = current,
			Board = function(dummy: Model)
				Crowd.Send(context, dummy, stand.WorldPosition, function(ok: boolean)
					if not current() then
						return
					end
					fetching = false
					local torso = Crowd.Torso(dummy)
					if ok and torso and torso.Position.Y > stand.WorldPosition.Y + 1 then
						Crowd.Caption(dummy, "Made it up the ramp")
						Crowd.Say(context, dummy, "Calm")
					end
				end)
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	local button = if Shape.Attachment(model, "Control")
		then Shape.At(model, "Control")
		else root.CFrame * CFrame.new(10.5, 0, 6)
	control = Controls.Add(context, "Button", button, "Swing", "Crate swing", 0.3, swingIt)
	Shape.Prompt(approach, "Send a dummy up", "Crate swing", 0.3, 14, send)

	local function reset()
		token += 1
		fetchToken += 1
		busy = false
		fetching = false
		Jobs.Stop(job)
		job = nil
		table.clear(hitAt)
		GlideRig.Snap(pendulum, 0)
		control.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return CrateSwing
