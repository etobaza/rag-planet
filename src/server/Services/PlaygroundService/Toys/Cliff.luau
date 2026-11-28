--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Props = require(script.Parent.Parent.Props)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local TowerAccess = require(script.Parent.TowerAccess)
local Types = require(script.Parent.Parent.Types)

local Cliff = {}

local push = 14
local downhill = 16
local topSpeed = 55
local runLength = 125
local respawnAfter = 10
local tipCooldown = 1
local colors = Shape.Colors
local flat = Vector3.new(1, 0, 1)

local function standIn(model: Model)
	local slate = Enum.Material.Slate
	local rock = Shape.Part(model, "Rock", Vector3.new(44, 36, 26), CFrame.new(0, 18, 4), colors.Stone, slate)
	Surfaces.Apply(rock, "Rock")
	local scree =
		Shape.Wedge(model, "Rock", Vector3.new(44, 10, 8), CFrame.new(0, 5, -13), colors.Stone, slate)
	Surfaces.Apply(scree, "Rock")
	Shape.Part(
		model,
		"Top",
		Vector3.new(18, 0.6, 14),
		CFrame.new(0, 36.3, 4),
		colors.Green,
		Enum.Material.Grass
	)
	Shape.Part(
		model,
		"Walk",
		Vector3.new(6.56, 0.52, 16),
		CFrame.new(0, 36.34, 17.6),
		colors.Dark,
		Enum.Material.DiamondPlate
	)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Size = Vector3.new(2, 36, 2)
	ladder.CFrame = Shape.Root(model).CFrame * CFrame.new(0, 18, 26.3)
	ladder.Anchored = true
	ladder.CanTouch = false
	ladder.CastShadow = false
	ladder.Color = colors.Dark
	ladder.Parent = model
	local plank = Shape.Part(
		model,
		"Plank",
		Vector3.new(5.3, 0.36, 15.9),
		CFrame.new(6, 36.43, -10.93),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Shape.Moving(plank, "Hinge", Vector3.xAxis, 25, Shape.Root(model).CFrame * CFrame.new(6, 36.4, -3))
	Shape.Marker(model, "BoulderTop", CFrame.new(-5, 36.25, -1))
	Shape.Marker(model, "Climb", CFrame.new(0, 0, 27))
	Shape.Marker(model, "ClimbTop", CFrame.new(0, 36.6, 23))
	Shape.Marker(model, "PlankTip", CFrame.new(6, 36.61, -17))
	Shape.Marker(model, "Top", CFrame.new(0, 36.6, 4))
end

local function boulderStandIn(model: Model)
	local ball = Shape.Ball(model, "Rock", 9.5, CFrame.new(0, 4.75, 0), colors.Stone, Enum.Material.Slate)
	ball.CastShadow = true
	Shape.Marker(model, "Center", CFrame.new(0, 4.75, 0))
end

local function sensor(model: Model, at: CFrame, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "PlankSensor"
	part.Size = size
	part.CFrame = at
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = true
	part.Transparency = 1
	part.CastShadow = false
	part.Parent = model
	return part
end

function Cliff.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(
		context,
		"RockCliff",
		Shape.Place(context, zone) * CFrame.new(0, 0, -4),
		context.Root,
		standIn
	)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local front = root.CFrame.LookVector
	local plankGroup = Motion.Group(model, { "Plank" })
	local plankRange = plankGroup.Primary:GetAttribute("Range") :: number? or 25
	local plankPart = plankGroup.Primary
	local plank = GlideRig.Group(plankGroup, true)
	local top = Shape.At(model, "BoulderTop")
	local tip = Shape.At(model, "PlankTip")
	local climb = Shape.At(model, "Climb")
	local landing = Shape.At(model, "ClimbTop")
	local deck = Shape.At(model, "Top")
	TowerAccess.Install(model, climb, landing)
	Shape.Spot(context, "Drop", deck)
	Shape.Spot(context, "Drop", tip)
	Shape.Spot(context, "Climb", climb)

	local boulder = Shape.Spawn(context, "Boulder", top, model, boulderStandIn)
	boulder.Name = "Boulder"
	local rock = Shape.Need(boulder, "Rock")
	rock.CustomPhysicalProperties = PhysicalProperties.new(2.7, 0.7, 0.1, 1, 1)
	local rest = rock.CFrame
	local radius = math.max(rock.Size.X, rock.Size.Y) / 2
	local attachment = Instance.new("Attachment")
	attachment.Parent = rock
	local force = Instance.new("VectorForce")
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Enabled = false
	force.Parent = rock

	local token = 0
	local rolling = false
	local tipping = false
	local tipReady = 0
	local fetching = false
	local stopWalk: (() -> ())? = nil
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local hitAt: { [Instance]: number } = {}
	local touch: RBXScriptConnection? = nil
	local job: Types.Job? = nil
	local control: Controls.Control
	local rockPrompt: ProximityPrompt

	local function settle(run: number)
		if run ~= token then
			return
		end
		Jobs.Stop(job)
		job = nil
		if touch then
			touch:Disconnect()
			touch = nil
		end
		force.Enabled = false
		rock.CanTouch = false
		Sfx.Loop(context, rock, "World", "GrindLoop", false)
		task.delay(respawnAfter, function()
			if run ~= token then
				return
			end
			Crowd.Fx(context, Wire.Dust, rock.Position, Vector3.yAxis, 6)
			rock.Anchored = true
			rock.AssemblyLinearVelocity = Vector3.zero
			rock.AssemblyAngularVelocity = Vector3.zero
			rock.CFrame = rest
			Crowd.Fx(context, Wire.Dust, rest.Position, Vector3.yAxis, 6)
			Crowd.Caption(model, "The boulder is back on top")
			rolling = false
			control.Enable(true)
			rockPrompt.Enabled = true
		end)
	end

	local function hit(part: BasePart)
		local now = os.clock()
		local velocity = rock.AssemblyLinearVelocity
		local speed = velocity.Magnitude
		if speed < 5 then
			return
		end
		local body = Crowd.Npc(part)
		local key: Instance = body or part
		local victim = if body then nil else Crowd.Victim(part)
		if victim and victim.Character then
			key = victim.Character
		end
		if (hitAt[key] or 0) > now then
			return
		end
		hitAt[key] = now + 0.8
		if body or victim then
			local direction = Vector3.new(velocity.X, 0, velocity.Z)
			local out = if direction.Magnitude > 0.1 then direction.Unit else front
			local fling = out * speed * 0.9 + Vector3.yAxis * (8 + speed * 0.3)
			local struck =
				Crowd.Strike(context, part, fling, Body.Crush, 10 + speed * 0.9, "Boulder", operator)
			if struck then
				Crowd.Caption(struck, "Flattened by a boulder")
				Crowd.Say(context, struck, "Hurt")
			end
			Crowd.Shake(context, rock.Position, math.min(speed / 120, 0.6))
			Crowd.Fx(context, Wire.Thud, part.Position, out, math.min(speed, 60))
			Sfx.Play(context, rock, "Hit", "ThudBig")
		elseif part.Anchored then
			Props.Damage(context, part, Body.Blunt, speed * 2, rock.Position, operator)
		end
	end

	local function roll(player: Player?)
		if rolling then
			return
		end
		rolling = true
		operator = player
		control.Enable(false)
		rockPrompt.Enabled = false
		if player and not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Boulder")
		end
		local run = token
		table.clear(hitAt)
		Crowd.Caption(model, "Boulder loose!")
		Sfx.Play(context, rock, "World", "Creak")
		Sfx.Play(context, rock, "Hit", "Stone")
		Crowd.Seen(context, rock.Position, "Toy", 120)
		task.delay(0.6, function()
			if run ~= token then
				return
			end
			rock.Anchored = false
			rock.CanTouch = true
			pcall(rock.SetNetworkOwner, rock, nil)
			local start = front * push
			rock.AssemblyLinearVelocity = start
			rock.AssemblyAngularVelocity = Vector3.new(start.Z, 0, -start.X) / radius
			Sfx.Loop(context, rock, "World", "GrindLoop", true, 0.5)
			touch = rock.Touched:Connect(hit)
			local born = os.clock()
			local falling = false
			local still = 0
			local lastShake = 0
			job = Jobs.Every(context, "Cliff", 0.2, function(dt: number)
				if run ~= token then
					return false
				end
				local now = os.clock()
				local velocity = rock.AssemblyLinearVelocity
				local speed = velocity.Magnitude
				local travelled = (rock.Position - rest.Position):Dot(front)
				if velocity.Y < -20 then
					falling = true
				elseif falling and velocity.Y > -6 then
					falling = false
					Crowd.Shake(context, rock.Position, 0.6)
					Crowd.Fx(context, Wire.Dust, rock.Position - Vector3.yAxis * radius, Vector3.yAxis, 12)
					Sfx.Play(context, rock, "Hit", "Stone")
				end
				local low = rock.Position.Y < rest.Position.Y - 20
				local pushing = low and travelled < runLength and speed < topSpeed and now - born < 14
				force.Force = front * rock.AssemblyMass * downhill
				force.Enabled = pushing
				if low and now - lastShake > 0.4 and speed > 8 then
					lastShake = now
					Crowd.Shake(context, rock.Position, math.min(speed / 160, 0.35))
				end
				still = if speed < 2 and low then still + dt else 0
				if still > 1 or now - born > 20 or rock.Position.Y < context.Floor - 60 then
					settle(run)
					return false
				end
				return true
			end)
		end)
	end

	local function tipPlank(player: Player?)
		if tipping or os.clock() < tipReady then
			return
		end
		tipping = true
		local run = token
		Sfx.Play(context, plankPart, "World", "Creak")
		local models, people = Crowd.Query(context, tip, Vector3.new(5.1, 7, 5.1), true)
		for index, body in models do
			if index <= 8 then
				Crowd.Launch(context, body, front * 8 + Vector3.yAxis * 2, player, "Cliff")
				Crowd.Caption(body, "Walked the plank")
				Crowd.Say(context, body, "Flying")
			end
		end
		for _, person in people do
			Crowd.Knock(context, person, front * 16, "Tipper")
		end
		local length = GlideRig.Play(plank, {
			Glide.Ease("Smooth", 0.38, 0, -plankRange),
			Glide.Hold(0.57, -plankRange),
			Glide.Ease("Smooth", 0.57, -plankRange, 0),
		})
		task.delay(0.38, function()
			if run == token and model.Parent then
				GlideRig.Apply(plank, -plankRange)
			end
		end)
		task.delay(length, function()
			if run == token and model.Parent then
				GlideRig.Apply(plank, 0)
				tipping = false
				tipReady = os.clock() + tipCooldown
			end
		end)
	end

	local trigger = sensor(model, tip * CFrame.new(0, 2, 0), Vector3.new(5.1, 5, 3.5))
	trigger.Touched:Connect(function(part: BasePart)
		local dummy = Crowd.Npc(part)
		if
			not tipping
			and os.clock() >= tipReady
			and ((dummy and context.Busy[dummy] ~= "CliffPlank") or Crowd.Victim(part))
		then
			tipPlank(nil)
		end
	end)

	local function walkPlank(dummy: Model, player: Player, run: number)
		local body = dummy.PrimaryPart
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		if not body or not humanoid or humanoid.Health <= 0 then
			fetching = false
			return
		end
		local course = { deck.Position, (deck * CFrame.new(6, 0, 0)).Position, tip.Position }
		local point = 1
		local speed, started = humanoid.WalkSpeed, os.clock()
		Crowd.Hold(context, dummy, "CliffPlank")
		humanoid.WalkSpeed = 12
		local function release()
			humanoid:Move(Vector3.zero)
			humanoid.WalkSpeed = speed
			if context.Busy[dummy] == "CliffPlank" then
				Crowd.Free(context, dummy)
			end
			stopWalk = nil
			fetching = false
		end
		stopWalk = release
		Jobs.Every(context, "Cliff plank approach", 0.1, function()
			if run ~= token then
				return false
			end
			if
				not dummy.Parent
				or context.Busy[dummy] ~= "CliffPlank"
				or humanoid.Health <= 0
				or humanoid.PlatformStand
				or body.Position.Y < deck.Y
				or os.clock() - started > 12
			then
				release()
				return false
			end
			local offset = (course[point] - body.Position) * flat
			if offset.Magnitude > 1.0 then
				humanoid:Move(offset.Unit)
				return true
			end
			point += 1
			if point <= #course then
				return true
			end
			release()
			tipPlank(player)
			return false
		end)
	end

	local function plankDummy(player: Player)
		if fetching or tipping then
			return
		end
		fetching = true
		local run = token
		local approach = climb * CFrame.new(0, 0, 3.2)
		local function current(): boolean
			return run == token and model.Parent ~= nil
		end
		Crowd.Fetch(context, {
			At = approach,
			Walk = approach.Position,
			Near = 5,
			Owner = model,
			IsCurrent = current,
			Board = function(dummy: Model)
				if
					not TowerAccess.Climb(context, model, dummy, climb, landing, current, function(ok)
						if ok then
							walkPlank(dummy, player, run)
						else
							fetching = false
						end
					end)
				then
					fetching = false
				end
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	local side = root.CFrame * CFrame.new(30, 0, -16)
	control = Controls.Add(context, "Lever", side, "Release boulder", "Cliff", 0.5, roll)
	rockPrompt = Shape.Prompt(rock, "Push boulder", "Boulder", 0.5, 14, roll)
	Shape.Prompt(Shape.Attachment(model, "Climb") or root, "Walk the plank", "Cliff", 0.3, 14, plankDummy)

	local function reset()
		token += 1
		rolling = false
		tipping = false
		fetching = false
		if stopWalk then
			stopWalk()
		end
		Jobs.Stop(job)
		job = nil
		if touch then
			touch:Disconnect()
			touch = nil
		end
		force.Enabled = false
		Sfx.Loop(context, rock, "World", "GrindLoop", false)
		rock.Anchored = true
		rock.CanTouch = false
		rock.AssemblyLinearVelocity = Vector3.zero
		rock.AssemblyAngularVelocity = Vector3.zero
		rock.CFrame = rest
		GlideRig.Snap(plank, 0)
		operator = nil
		table.clear(hitAt)
		control.Enable(true)
		rockPrompt.Enabled = true
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Cliff
