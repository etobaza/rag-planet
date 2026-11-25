--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Types = require(script.Parent.Types)

type State = Types.State

local Forces = {}
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 96
local fieldRange = 400

local function scan(field: Types.Field, center: Vector3, radius: number)
	table.clear(field.Candidates)
	local sandbox = workspace:FindFirstChild("Sandbox")
	if not sandbox then
		return
	end
	overlap.FilterDescendantsInstances = { sandbox }
	local seen: { [BasePart]: boolean } = {}
	for _, part in workspace:GetPartBoundsInRadius(center, radius, overlap) do
		local root = part.AssemblyRootPart
		if root and not seen[root] and not root.Anchored and root.ReceiveAge == 0 then
			seen[root] = true
			if #field.Candidates < Config.Void.Candidates then
				table.insert(field.Candidates, root)
			end
		end
	end
end

local function pull(state: State, field: Types.Field, dt: number)
	local part = field.Part
	local radius = (part:GetAttribute("Radius") :: number?) or 30
	local frame = part.CFrame
	local center = frame.Position
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - center).Magnitude > fieldRange then
		return
	end
	local scanCenter = if field.Void then center else center + frame.LookVector * radius * 0.5
	if state.Now - field.Scanned >= Config.Void.Scan then
		field.Scanned = state.Now
		scan(field, scanCenter, if field.Void then radius else radius * 0.55)
	end
	local strength = (part:GetAttribute("Pull") :: number?) or Config.Void.Pull
	local cap = (part:GetAttribute("MaxSpeed") :: number?) or Config.Void.MaxSpeed
	local target = if field.Void then center else center + frame.LookVector * Config.Magnet.Stop
	local ramp = 1
	if field.Void then
		local opened = (part:GetAttribute("Opened") :: number?) or 0
		ramp = math.clamp((workspace:GetServerTimeNow() - opened) / Config.Void.Grow, 0, 1)
	end
	for _, root in field.Candidates do
		if not root.Parent or root.Anchored or root.ReceiveAge ~= 0 then
			continue
		end
		if
			not field.Void
			and not Fields.Cone(center, frame.LookVector, root.Position, radius, Config.Magnet.HalfAngle)
		then
			continue
		end
		root.AssemblyLinearVelocity =
			Fields.Pull(target - root.Position, root.AssemblyLinearVelocity, radius, strength * ramp, cap, dt)
	end
end

local function pairOf(state: State, portal: BasePart): BasePart?
	local owner, slot = portal:GetAttribute("Owner"), portal:GetAttribute("Slot")
	for other in state.Portals do
		if
			other ~= portal
			and other:GetAttribute("Owner") == owner
			and other:GetAttribute("Slot") ~= slot
		then
			return other
		end
	end
	return nil
end

local function cross(state: State, root: BasePart, model: Model?)
	if state.Now - (state.Crossed[root] or 0) < Config.Portal.Cooldown then
		return
	end
	local position, velocity = root.Position, root.AssemblyLinearVelocity
	for portal in state.Portals do
		if
			not Fields.Entering(portal.CFrame, Config.Portal.Size, Config.Portal.Depth, position, velocity)
		then
			continue
		end
		local exit = pairOf(state, portal)
		if not exit then
			return
		end
		local enter, out = portal.CFrame, exit.CFrame
		state.Crossed[root] = state.Now
		if model then
			model:PivotTo(Fields.Through(enter, out, model:GetPivot(), Config.Portal.Exit))
			for _, item in model:GetChildren() do
				if item:IsA("BasePart") and not item.Anchored and item.ReceiveAge == 0 then
					item.AssemblyLinearVelocity =
						Fields.Carry(enter, out, item.AssemblyLinearVelocity, Config.Portal.Exit * 2)
					state.Crossed[item] = state.Now
				end
			end
		else
			root.CFrame = Fields.Through(enter, out, root.CFrame, Config.Portal.Exit)
			root.AssemblyLinearVelocity = Fields.Carry(enter, out, velocity, Config.Portal.Exit * 2)
		end
		return
	end
end

local function portals(state: State)
	if next(state.Portals) == nil then
		return
	end
	local character = state.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and root and root:IsA("BasePart") then
		cross(state, root, character)
	end
	local grip = state.Grip
	if grip and grip.Part.Parent and grip.Part.ReceiveAge == 0 then
		local model = grip.Part:FindFirstAncestorOfClass("Model")
		cross(state, grip.Part, if model and model.Parent and model.Parent.Name == "Npcs" then model else nil)
	end
end

local function slip(state: State)
	if next(state.Peels) == nil or state.Now - state.Slipped < 2 then
		return
	end
	local character = state.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or state.Player:GetAttribute("Walking") ~= true then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local planar = Vector3.new(velocity.X, 0, velocity.Z)
	if planar.Magnitude < Config.Banana.MinSpeed then
		return
	end
	for peel in state.Peels do
		local offset = root.Position - peel.Position
		if math.abs(offset.Y) < 4 and Vector2.new(offset.X, offset.Z).Magnitude <= Config.Banana.Trip then
			state.Slipped = state.Now
			local forward = planar.Unit
			state.Controllers.SandboxController:Knock(
				forward * Config.Banana.Forward + Vector3.yAxis * Config.Banana.Up
			)
			root.AssemblyAngularVelocity += forward:Cross(Vector3.yAxis) * Config.Banana.Spin
			return
		end
	end
end

function Forces.Step(state: State, dt: number, tick: boolean)
	for _, field in state.Fields do
		pull(state, field, dt)
	end
	if tick then
		portals(state)
		slip(state)
	end
end

return Forces
