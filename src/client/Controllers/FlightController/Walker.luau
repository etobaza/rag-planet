--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Pilot = require(script.Parent.Pilot)

export type Body = { Rig: Pilot.Rig?, Humanoid: Humanoid?, Walking: boolean }
local Walker = {}
local s = Planet.SurfaceScale
local head, rise = 1.5, 2.5

local function apply(body: Body)
	local rig, humanoid = body.Rig, body.Humanoid
	if not rig or not humanoid then
		return
	end
	local flying = not body.Walking
	rig.Root.Anchored = flying
	humanoid.PlatformStand = flying
	local animate = rig.Model:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		animate.Enabled = not flying
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if flying and animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			track:Stop(0)
		end
	end
	Pilot.Rest(rig)
end

function Walker.Create(cleanup: typeof(Trove.new())): Body
	local body: Body = { Rig = nil, Humanoid = nil, Walking = false }
	local player = Players.LocalPlayer
	local function adopt(character: Model)
		body.Rig, body.Humanoid = nil, nil
		local humanoid = character:WaitForChild("Humanoid", 10)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		local deadline = os.clock() + 4
		while not character:FindFirstChild("RightFoot") and os.clock() < deadline do
			task.wait()
		end
		if player.Character ~= character or not root or not (humanoid and humanoid:IsA("Humanoid")) then
			return
		end
		body.Rig, body.Humanoid = Pilot.Bind(character), humanoid
		apply(body)
	end
	cleanup:Add(player.CharacterAdded:Connect(adopt))
	if player.Character then
		task.spawn(adopt, player.Character)
	end
	cleanup:Add(function()
		local rig = body.Rig
		body.Walking = true
		apply(body)
		Walker.Raise(body, 0)
		if rig then
			for _, plume in rig.Trails do
				plume:Destroy()
			end
		end
	end)
	return body
end

function Walker.Land(body: Body, at: Vector3, yaw: number, velocity: Vector3)
	body.Walking = true
	apply(body)
	local rig, camera = body.Rig, workspace.CurrentCamera
	if rig then
		rig.Root.CFrame = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
		rig.Root.AssemblyLinearVelocity = velocity
		rig.Root.AssemblyAngularVelocity = Vector3.zero
	end
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = body.Humanoid
	end
end

function Walker.Lift(body: Body)
	body.Walking = false
	apply(body)
end

function Walker.Sprint(body: Body, fast: boolean)
	local humanoid = body.Humanoid
	local scale = if humanoid then humanoid:GetAttribute("SpeedScale") else nil
	local tool = if humanoid then humanoid:GetAttribute("ToolSpeed") else nil
	local speed = (if fast then 26 else 16)
		* (if type(scale) == "number" then scale else 1)
		* (if type(tool) == "number" then tool else 1)
	if humanoid and humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
end

function Walker.Raise(body: Body, weight: number)
	local rig, humanoid = body.Rig, body.Humanoid
	if not rig or not humanoid then
		return
	end
	local offset = Vector3.zero
	if weight > 1e-3 then
		local up = rig.Root.CFrame:VectorToObjectSpace(Vector3.yAxis)
		offset = (up * (head + rise) - Vector3.yAxis * head) * weight
	end
	if humanoid.CameraOffset ~= offset then
		humanoid.CameraOffset = offset
	end
end

function Walker.Read(body: Body): (number, number, number, Vector3)
	local rig = body.Rig
	if not rig then
		return 0, 0, 0, Vector3.zero
	end
	local root = rig.Root
	local floor = Planet.RenderHeight + (Planet.Shelf - 8) * s
	if root.Position.Y < floor then
		root.CFrame = CFrame.new(root.Position.X, Planet.RenderHeight + 12, root.Position.Z)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local at = root.Position
	return at.X / s, (at.Y - Planet.RenderHeight) / s, at.Z / s, root.AssemblyLinearVelocity / s
end

return Walker
