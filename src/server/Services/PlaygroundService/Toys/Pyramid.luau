--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local TowerAccess = require(script.Parent.TowerAccess)

type Member = {
	Model: Model,
	Slot: number,
	Level: number,
	Release: () -> (),
	Connections: { RBXScriptConnection },
}

local Pyramid = {}

local levels = { 1, 1, 1, 2, 2, 3 }
local poses = { "HandsUp", "Wave", "Cheer" }
local recruitRange = 90
local formSeconds = 30
local colors = Shape.Colors
local flat = Vector3.new(1, 0, 1)

local function standIn(model: Model)
	local stage = Shape.Part(
		model,
		"Stage",
		Vector3.new(30, 2.4, 18),
		CFrame.new(0, 1.2, 0),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Surfaces.Apply(stage, "Wood")
	Shape.Part(
		model,
		"Skirt",
		Vector3.new(30.6, 1.6, 18.6),
		CFrame.new(0, 0.9, 0),
		colors.Red,
		Enum.Material.Fabric,
		false
	)
	for i = 0, 3 do
		local y = 2.4 - i * 0.6
		Shape.Part(
			model,
			"Steps",
			Vector3.new(7.5, y, 1.13),
			CFrame.new(0, y / 2, -9.54 - i * 1.1),
			colors.Wood,
			Enum.Material.WoodPlanks
		)
	end
	Shape.Part(
		model,
		"BellPost",
		Vector3.new(0.6, 7, 0.6),
		CFrame.new(12.9, 5.8, -7.5),
		colors.Dark,
		Enum.Material.Metal
	)
	local bell =
		Shape.Ball(model, "Bell", 1.8, CFrame.new(12, 8.3, -7.5), colors.Yellow, Enum.Material.Metal, false)
	Shape.Moving(bell, "Hinge", Vector3.xAxis, 25, Shape.Root(model).CFrame * CFrame.new(12, 9.2, -7.5))
	Shape.Marker(model, "Bell", CFrame.new(12, 7.6, -7.5))
	Shape.Marker(model, "Approach", CFrame.new(0, 0, -15.1))
	Shape.Marker(model, "Landing", CFrame.new(0, 2.4, -7.7))
	local slots = {
		Vector3.new(-2.6, 2.4, 0),
		Vector3.new(0, 2.4, 0),
		Vector3.new(2.6, 2.4, 0),
		Vector3.new(-1.3, 5.8, 0),
		Vector3.new(1.3, 5.8, 0),
		Vector3.new(0, 9.2, 0),
	}
	for index, at in slots do
		Shape.Marker(model, "Slot" .. index, CFrame.new(at) * CFrame.Angles(0, math.pi, 0))
	end
end

function Pyramid.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "PyramidStage", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local stage = Shape.Need(model, "Stage")
	local bell = Motion.Group(model, { "Bell" })
	local slots = Shape.Numbered(model, "Slot")
	local entry = Shape.Attachment(model, "Approach")
	local top = Shape.Attachment(model, "Landing")
	local steps = if entry then entry.WorldPosition else (root.CFrame * CFrame.new(0, 0, -15.1)).Position
	local landing = if top then top.WorldPosition else (root.CFrame * CFrame.new(0, 2.4, -7.7)).Position
	local bellAt = Shape.At(model, "Bell")
	local bellTravel = bell.Primary:GetAttribute("Range") :: number? or 20
	local bellRig = GlideRig.Group(bell, true)
	local npcs = context.Services.NpcService
	local token = 0
	local state: string = "Idle"
	local members: { [number]: Member } = {}
	local walking: { [Model]: number } = {}
	local incoming: { [BasePart]: { At: number, Velocity: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
	local armedAt = math.huge
	local used: { [string]: boolean } = {}
	local prompt: ProximityPrompt
	local approach = Shape.Sensor(model, "PyramidApproach", Vector3.new(16, 13, 9), CFrame.new(0, 8.1, 0))
	approach.Touched:Connect(function(other: BasePart)
		if state ~= "Formed" or other.Anchored then
			return
		end
		local velocity = other.AssemblyLinearVelocity
		if velocity.Magnitude >= 30 then
			incoming[other.AssemblyRootPart or other] = { At = os.clock(), Velocity = velocity }
		end
	end)

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function ring()
		Sfx.Play(context, root, "Event", "Bell")
		GlideRig.Play(bellRig, { Glide.Buzz(0.7, bellTravel, 0, 24, 4) })
	end

	local function drop(member: Member)
		for _, connection in member.Connections do
			connection:Disconnect()
		end
		table.clear(member.Connections)
		member.Release()
	end

	local function count(): number
		local total = 0
		for _ in members do
			total += 1
		end
		return total
	end

	local function finish(current: number)
		task.delay(6, function()
			if current ~= token then
				return
			end
			for slot, member in members do
				drop(member)
				members[slot] = nil
			end
			table.clear(walking)
			state = "Idle"
			prompt.Enabled = true
		end)
	end

	local function topple(hit: Member, by: Player?)
		if state ~= "Formed" or os.clock() < armedAt then
			return
		end
		state = "Falling"
		local current = token
		local fallen = 0
		local function fall(member: Member, delay: number)
			fallen += 1
			task.delay(delay, function()
				if current ~= token or not member.Model.Parent then
					return
				end
				drop(member)
				members[member.Slot] = nil
				local push =
					Vector3.new(context.Random:NextNumber(-8, 8), 6, context.Random:NextNumber(-8, 8))
				Crowd.Launch(context, member.Model, push, by, "Pyramid")
				Crowd.Say(context, member.Model, if member.Level >= 3 then "Scream" else "Scared")
				if member.Level >= 3 then
					Crowd.Caption(member.Model, "😁 ... 😨")
				end
				Crowd.Fx(context, Wire.Dust, member.Model:GetPivot().Position, Vector3.yAxis, 2)
			end)
		end
		fall(hit, 0)
		for _, member in members do
			if member ~= hit and member.Level > hit.Level then
				fall(member, (member.Level - hit.Level) * 0.15)
			end
		end
		Sfx.Play(context, root, "Hit", "Crash")
		Crowd.Shake(context, stage.Position, 0.25)
		Crowd.Seen(context, stage.Position, "Toy", 70)
		task.delay(0.6, function()
			if current ~= token then
				return
			end
			Crowd.Caption(model, if fallen >= 4 then "Toppled with one throw!" else "Wobble... collapse!")
			if fallen >= 4 then
				stunt(by, "PyramidTopple")
			end
			for _, member in members do
				Crowd.Say(context, member.Model, "OhNo")
			end
		end)
		finish(current)
	end

	local function guard(member: Member)
		local dummy = member.Model
		local function hit(by: Player?)
			if members[member.Slot] == member then
				topple(member, by)
			end
		end
		table.insert(
			member.Connections,
			dummy:GetAttributeChangedSignal("Mode"):Connect(function()
				local mode = dummy:GetAttribute("Mode")
				if members[member.Slot] ~= member then
					return
				end
				if mode == "Held" then
					if state == "Formed" and os.clock() >= armedAt then
						hit(nil)
					else
						members[member.Slot] = nil
						drop(member)
					end
				elseif mode == "Dead" and state == "Forming" then
					members[member.Slot] = nil
					drop(member)
				end
			end)
		)
		table.insert(
			member.Connections,
			dummy:GetAttributeChangedSignal("Hit"):Connect(function()
				local power = dummy:GetAttribute("HitPower")
				local by = dummy:GetAttribute("HitBy")
				if type(power) == "number" and power >= 8 and type(by) == "number" and by > 0 then
					hit(Players:GetPlayerByUserId(by))
				end
			end)
		)
		local torso = Crowd.Torso(dummy)
		if torso then
			table.insert(
				member.Connections,
				torso.Touched:Connect(function(other: BasePart)
					if state ~= "Formed" or other.Anchored then
						return
					end
					local earlier = incoming[other.AssemblyRootPart or other]
					local velocity = if earlier and os.clock() - earlier.At < 0.5
						then earlier.Velocity
						else other.AssemblyLinearVelocity
					local toward = torso.Position - other.Position
					if
						velocity.Magnitude < 30
						or toward.Magnitude < 0.05
						or velocity:Dot(toward.Unit) < 15
					then
						return
					end
					local owner = Crowd.Npc(other)
					if owner then
						local mode = owner:GetAttribute("Mode")
						if mode ~= "Down" and mode ~= "Held" and mode ~= "Dead" then
							return
						end
					end
					for _, each in members do
						if each.Model == owner then
							return
						end
					end
					hit(
						if other:CanSetNetworkOwnership()
							then other:GetNetworkOwner()
							else Crowd.Victim(other)
					)
				end)
			)
		end
	end

	local function form(current: number)
		if current ~= token or state ~= "Forming" or count() < 3 then
			return
		end
		state = "Formed"
		armedAt = os.clock() + 0.75
		ring()
		Crowd.Caption(model, "Ta-da!")
		Crowd.Seen(context, stage.Position, "Toy", 80)
		for _, member in members do
			Crowd.Say(context, member.Model, "Cheer")
		end
	end

	local function occupy(dummy: Model, current: number)
		if current ~= token or state ~= "Forming" or not dummy.Parent then
			return
		end
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		local body = dummy:FindFirstChild("HumanoidRootPart")
		local torso = Crowd.Torso(dummy)
		if not humanoid or not body or not body:IsA("BasePart") or not torso then
			return
		end
		local slot: number? = nil
		for index = 1, #slots do
			if not members[index] then
				slot = index
				break
			end
		end
		if not slot then
			return
		end
		local level = levels[slot] or 1
		local rise = humanoid.HipHeight + body.Size.Y * 0.5
		local target = slots[slot] * CFrame.new(0, rise, 0) * body.CFrame:ToObjectSpace(torso.CFrame)
		local release = Crowd.Strap(context, dummy, stage, stage.CFrame:ToObjectSpace(target), false)
		local anchored = body.Anchored
		body.Anchored = true
		Crowd.Hold(context, dummy, "Pyramid")
		local member = {
			Model = dummy,
			Slot = slot,
			Level = level,
			Release = function()
				release()
				if body.Parent then
					body.Anchored = anchored
				end
			end,
			Connections = {},
		}
		members[slot] = member
		guard(member)
		npcs:Emote(dummy, poses[level] or "Cheer", 60)
		Crowd.Fx(context, Wire.Pop, slots[slot].Position + Vector3.new(0, 3, 0), Vector3.yAxis, 1)
		if count() >= #slots then
			form(current)
		end
	end

	local function climb(dummy: Model, current: number)
		local body = dummy:FindFirstChild("HumanoidRootPart")
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		if not body or not body:IsA("BasePart") or not humanoid then
			walking[dummy] = nil
			return
		end
		Crowd.Hold(context, dummy, "PyramidSteps")
		local speed, deadline = humanoid.WalkSpeed, os.clock() + 7
		humanoid.WalkSpeed = 7
		Jobs.Every(context, "Pyramid stairs", 0.1, function()
			local function stop()
				if walking[dummy] == current then
					walking[dummy] = nil
				end
				if context.Busy[dummy] == "PyramidSteps" then
					humanoid:Move(Vector3.zero)
					humanoid.WalkSpeed = speed
					Crowd.Free(context, dummy)
				end
			end
			if
				current ~= token
				or state ~= "Forming"
				or not dummy.Parent
				or context.Busy[dummy] ~= "PyramidSteps"
				or humanoid.Health <= 0
				or humanoid.PlatformStand
				or os.clock() > deadline
			then
				stop()
				return false
			end
			local delta = landing - body.Position
			local foot = body.Position.Y - body.Size.Y * 0.5 - humanoid.HipHeight
			if (delta * flat).Magnitude <= 1.5 and math.abs(foot - landing.Y) < 0.55 then
				stop()
				occupy(dummy, current)
				return false
			end
			humanoid:MoveTo(landing)
			return true
		end)
	end

	local function recruit(player: Player)
		if state ~= "Idle" or not TowerAccess.PlayerNear(player, bellAt, 15) then
			return
		end
		token += 1
		local current = token
		state = "Forming"
		prompt.Enabled = false
		stunt(player, "Pyramid")
		ring()
		Crowd.Caption(model, "Pyramid time!")
		Crowd.Seen(context, stage.Position, "Toy", recruitRange)
		local center = stage.Position
		local candidates: { Model } = {}
		for _, dummy in npcs:Each() do
			local part = dummy.PrimaryPart
			if part and Crowd.Calm(context, dummy) and (part.Position - center).Magnitude < recruitRange then
				table.insert(candidates, dummy)
			end
		end
		table.sort(candidates, function(a: Model, b: Model)
			return ((a.PrimaryPart :: BasePart).Position - center).Magnitude
				< ((b.PrimaryPart :: BasePart).Position - center).Magnitude
		end)
		for _ = #candidates + 1, #slots do
			local angle = context.Random:NextNumber(0, math.pi * 2)
			local made = npcs:Spawn(steps + Vector3.new(math.cos(angle) * 26, 0, math.sin(angle) * 26), nil)
			if made then
				table.insert(candidates, made)
			end
		end
		for index = 1, math.min(#candidates, #slots) do
			local dummy = candidates[index]
			walking[dummy] = current
			Crowd.Say(context, dummy, "Cheer")
			Crowd.Send(context, dummy, steps, function(ok: boolean)
				if current ~= token or walking[dummy] ~= current or (state :: string) ~= "Forming" then
					return
				end
				if ok then
					climb(dummy, current)
				else
					walking[dummy] = nil
				end
			end)
		end
		task.delay(formSeconds, function()
			if current ~= token or (state :: string) ~= "Forming" then
				return
			end
			if count() >= 3 then
				form(current)
			else
				Crowd.Caption(model, "Not enough volunteers.")
				for slot, member in members do
					drop(member)
					members[slot] = nil
				end
				state = "Idle"
				prompt.Enabled = true
			end
		end)
	end

	local marker = Shape.Attachment(model, "Bell") or root
	prompt = Shape.Prompt(marker, "Ring for a pyramid", "Pyramid stage", 0.3, 14, recruit)

	local function reset()
		token += 1
		armedAt = math.huge
		table.clear(incoming)
		for slot, member in members do
			drop(member)
			members[slot] = nil
		end
		for dummy in walking do
			if context.Busy[dummy] == "Errand" then
				Crowd.Free(context, dummy)
			end
		end
		table.clear(walking)
		GlideRig.Snap(bellRig, 0)
		state = "Idle"
		prompt.Enabled = true
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Pyramid
