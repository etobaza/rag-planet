--!strict

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Swim = {}
local flat = Vector3.new(1, 0, 1)

local function findExit(at: Vector3, level: number): (Vector3?, Vector3)
	local closest: Vector3? = nil
	local point = at
	local distance = 8
	for _, surface in CollectionService:GetTagged("SandboxLiquid") do
		if
			not surface:IsA("BasePart")
			or surface:GetAttribute("Liquid") ~= "Water"
			or math.abs(surface.Position.Y + surface.Size.Y / 2 - level) > 0.3
		then
			continue
		end
		local pool = surface.Parent
		local origin = pool and pool:IsA("Model") and pool.PrimaryPart
		if not origin then
			continue
		end
		for _, exit in origin:GetChildren() do
			if not exit:IsA("Attachment") or string.sub(exit.Name, 1, 4) ~= "Exit" then
				continue
			end
			local climb = origin:FindFirstChild("Climb" .. string.sub(exit.Name, 5))
			local entry = if climb and climb:IsA("Attachment")
				then climb.WorldPosition
				else exit.WorldPosition
			local gap = ((entry - at) * flat).Magnitude
			if gap < distance then
				local spot = surface.CFrame:PointToObjectSpace(exit.WorldPosition)
				local across = math.abs(spot.X) / surface.Size.X > math.abs(spot.Z) / surface.Size.Z
				local side = if across
					then Vector3.xAxis * math.sign(spot.X)
					else Vector3.zAxis * math.sign(spot.Z)
				closest, distance, point = surface.CFrame:VectorToWorldSpace(side), gap, exit.WorldPosition
			end
		end
	end
	return closest, point
end

local function track(character: Model, humanoid: Humanoid): AnimationTrack?
	local animate = character:FindFirstChild("Animate")
	local swim = animate and animate:FindFirstChild("swim")
	local clip = swim and swim:FindFirstChildOfClass("Animation")
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator or not clip then
		return nil
	end
	local result = animator:LoadAnimation(clip)
	result.Priority = Enum.AnimationPriority.Action
	result.Looped = true
	return result
end

function Swim.Bind(character: Model, humanoid: Humanoid, root: BasePart, walking: () -> boolean): () -> ()
	local attachment = Instance.new("Attachment")
	attachment.Name = "SwimSupport"
	attachment.Parent = root
	local force = Instance.new("VectorForce")
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Enabled = false
	force.Parent = root
	local step: RBXScriptConnection? = nil
	local clip: AnimationTrack? = nil
	local loaded = false
	local jumped = 0
	local exit: Vector3? = nil
	local exitGoal = Vector3.zero
	local exitHeight = 0
	local crossing = false

	local function animate(on: boolean, moving: boolean)
		if on and not loaded then
			loaded = true
			clip = track(character, humanoid)
		end
		if not clip then
			return
		end
		if on then
			if not clip.IsPlaying then
				clip:Play(0.18)
			end
			clip:AdjustSpeed(if moving then 1 else 0.36)
		elseif clip.IsPlaying then
			clip:Stop(0.15)
		end
	end

	local function update()
		local level = character:GetAttribute("PlaygroundWaterSurface")
		local state = humanoid:GetState()
		if exit then
			local gap = (exitGoal - root.Position):Dot(exit)
			local velocity = root.AssemblyLinearVelocity
			if os.clock() >= jumped or not walking() or humanoid.Health <= 0 or gap <= 0.14 then
				if crossing then
					root.AssemblyLinearVelocity = velocity - exit * math.max(0, velocity:Dot(exit))
				end
				exit = nil
			elseif crossing or root.Position.Y >= exitHeight then
				crossing = true
				root.AssemblyLinearVelocity = exit * math.clamp(gap * 12, 3, 24) + Vector3.yAxis * velocity.Y
			end
		end
		if type(level) ~= "number" and not exit and step then
			step:Disconnect()
			step = nil
		end
		local on = type(level) == "number"
			and root.Position.Y < level + 0.65
			and os.clock() >= jumped
			and walking()
			and humanoid.Health > 0
			and not humanoid.Sit
			and not humanoid.PlatformStand
			and not root.Anchored
			and state ~= Enum.HumanoidStateType.Climbing
			and state ~= Enum.HumanoidStateType.Physics
			and state ~= Enum.HumanoidStateType.Flying
		local input = humanoid.MoveDirection
		force.Enabled = on
		animate(on, input.Magnitude > 0.1)
		if not on or type(level) ~= "number" then
			return
		end
		local velocity = root.AssemblyLinearVelocity
		local target = input * humanoid.WalkSpeed
		local x = math.clamp((target.X - velocity.X) * 6, -65, 65)
		local z = math.clamp((target.Z - velocity.Z) * 6, -65, 65)
		local height = level - 0.72 - root.Position.Y
		local gravity = workspace.Gravity
		local y = math.clamp(gravity + height * 13 - velocity.Y * 6, 0, gravity + 95)
		force.Force = Vector3.new(x, y, z) * root.AssemblyMass
	end

	local function changed()
		if type(character:GetAttribute("PlaygroundWaterSurface")) == "number" or exit then
			if not step then
				step = RunService.PreSimulation:Connect(update)
			end
			update()
		elseif step then
			step:Disconnect()
			step = nil
			force.Enabled = false
			animate(false, false)
		end
	end

	local water = character:GetAttributeChangedSignal("PlaygroundWaterSurface"):Connect(changed)
	local jump = UserInputService.JumpRequest:Connect(function()
		local level = character:GetAttribute("PlaygroundWaterSurface")
		if type(level) == "number" and force.Enabled and root.Position.Y >= level - 2.2 then
			local outward, ledge = findExit(root.Position, level)
			local vertical = 18
			if outward then
				exit = outward
				exitGoal = ledge + outward * 0.25
				crossing = false
				exitHeight = ledge.Y + humanoid.HipHeight + root.Size.Y / 2 + 0.08
				vertical = math.sqrt(2 * workspace.Gravity * math.max(4, exitHeight + 1.85 - root.Position.Y))
			end
			jumped = os.clock() + (if outward then 0.85 else 0.54)
			force.Enabled = false
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = (if outward then Vector3.zero else v * flat)
				+ Vector3.yAxis * math.max(vertical, v.Y)
		end
	end)
	changed()

	return function()
		water:Disconnect()
		jump:Disconnect()
		if step then
			step:Disconnect()
		end
		if clip then
			clip:Stop(0)
			clip:Destroy()
		end
		force:Destroy()
		attachment:Destroy()
	end
end

return Swim
