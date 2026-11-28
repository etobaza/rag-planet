--!strict

local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local TowerAccess = {}
local flat = Vector3.new(1, 0, 1)

function TowerAccess.Install(model: Model, bottom: CFrame, top: CFrame)
	if Shape.Find(model, "Ladder") then
		return
	end
	local height = math.max(2, math.floor((top.Y - bottom.Y) / 2) * 2)
	local edge = Shape.Attachment(model, "ClimbEdge")
	local side = if edge then math.floor((edge.WorldPosition - bottom.Position).Magnitude + 0.05) else 1
	for i = 1, side do
		local truss = Instance.new("TrussPart")
		truss.Name = if i == math.ceil(side / 2) then "Ladder" else "LadderSide" .. i
		truss.Size = Vector3.new(2, height, 2)
		truss.CFrame = bottom * CFrame.new(2 * i - side - 1, height / 2, -0.62)
		truss.Anchored = true
		truss.Transparency = 1
		truss.CanTouch, truss.CanQuery, truss.CastShadow = false, false, false
		truss.Parent = model
	end
end

function TowerAccess.PlayerNear(player: Player, at: CFrame, radius: number): boolean
	local character = player.Character
	local body = Crowd.Root(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return player:GetAttribute("Walking") == true
		and body ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and not humanoid.PlatformStand
		and (body.Position - at.Position).Magnitude <= radius
end

function TowerAccess.Climb(
	context: Types.Context,
	model: Model,
	dummy: Model,
	base: CFrame,
	landing: CFrame,
	current: () -> boolean,
	done: (boolean) -> ()
): boolean
	local root = dummy:FindFirstChild("HumanoidRootPart")
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local reason = model.Name .. "Climb"
	Crowd.Hold(context, dummy, reason)
	local speed = humanoid.WalkSpeed
	local climbState = Enum.HumanoidStateType.Climbing
	local enabled = humanoid:GetStateEnabled(climbState)
	local owned = root:CanSetNetworkOwnership()
	local automatic = owned and root:GetNetworkOwnershipAuto()
	local previousOwner = if owned then root:GetNetworkOwner() else nil
	if owned then
		root:SetNetworkOwner(nil)
	end
	humanoid:SetStateEnabled(climbState, true)
	humanoid.WalkSpeed = 15
	local start = os.clock()
	local peak, progressAt = root.Position.Y, start
	Jobs.Every(context, "Tower climb", 0.1, function()
		local function finish(ok: boolean)
			local busy = context.Busy[dummy]
			if busy == reason or busy == nil then
				humanoid:SetStateEnabled(climbState, enabled)
				humanoid:Move(Vector3.zero)
				humanoid.WalkSpeed = speed
				if owned and root.Parent and root:CanSetNetworkOwnership() then
					if automatic or (previousOwner and not previousOwner.Parent) then
						root:SetNetworkOwnershipAuto()
					else
						root:SetNetworkOwner(previousOwner)
					end
				end
			end
			if busy == reason then
				Crowd.Free(context, dummy)
			end
			if current() then
				done(ok)
			end
		end
		if
			not (current() and dummy.Parent and context.Busy[dummy] == reason and humanoid.Health > 0)
			or humanoid.PlatformStand
		then
			finish(false)
			return false
		end
		local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
		local reachedDeck = feet >= landing.Y - 0.45
		local offset = (landing.Position - root.Position) * flat
		if reachedDeck and offset.Magnitude < 1.7 then
			finish(true)
			return false
		end
		local now = os.clock()
		if root.Position.Y > peak + 0.35 then
			peak, progressAt = root.Position.Y, now
		end
		if now - progressAt > (if peak < base.Y + 6 then 8 else 5) or now - start > 36 then
			finish(false)
			return false
		end
		local lane = base:PointToObjectSpace(root.Position)
		local direction = if reachedDeck
			then offset
			else base.LookVector - base.RightVector * math.clamp(lane.X * 0.38, -1.5, 1.5)
		humanoid:Move(if direction.Magnitude > 0.2 then direction.Unit else Vector3.zero)
		if
			not reachedDeck
			and math.abs(lane.X) <= 1.0
			and lane.Z >= 0
			and lane.Z <= 1.3
			and humanoid:GetState() ~= climbState
		then
			humanoid:ChangeState(climbState)
		end
		return true
	end)
	return true
end

return TowerAccess
