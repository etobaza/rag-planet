--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Types = require(script.Parent.Types)

type View = Types.View
export type Session = {
	View: View,
	Started: number,
	From: CFrame,
	Yaw: number,
	Track: AnimationTrack?,
	Ik: IKControl?,
	Target: Attachment?,
	Face: boolean,
}

local Petting = {}
local talkId = Tools.ByKey.Talk and Tools.ByKey.Talk.Id or -1
local duration = Animals.Pets.Petted

local function talking(): boolean
	local character = Players.LocalPlayer.Character
	return character ~= nil and character:GetAttribute("Tool") == talkId
end

function Petting.Prompts(view: View, open: (view: View) -> (), pet: (view: View) -> ())
	local head = view.Rig.Parts[view.Rig.Index.Head or 1]
	local name = if view.Kind == "Cat" then "Cat" else "Dog"
	local main = Instance.new("ProximityPrompt")
	main.Name = "PetPrompt"
	main.ObjectText = name
	main.KeyboardKeyCode = Enum.KeyCode.E
	main.GamepadKeyCode = Enum.KeyCode.ButtonB
	main.HoldDuration = 0
	main.RequiresLineOfSight = false
	main.UIOffset = Vector2.new(0, 24)
	local more = Instance.new("ProximityPrompt")
	more.Name = "CommandPrompt"
	more.ObjectText = name
	more.ActionText = "Commands"
	more.KeyboardKeyCode = Enum.KeyCode.T
	more.GamepadKeyCode = Enum.KeyCode.None
	more.HoldDuration = 0
	more.RequiresLineOfSight = false
	more.MaxActivationDistance = Animals.Pets.Reach.Play
	local function refresh()
		local talk = talking()
		main.ActionText = if talk then "Talk" else "Pet"
		main.MaxActivationDistance = if talk then 22 else Animals.Pets.Prompt
	end
	refresh()
	main.PromptShown:Connect(refresh)
	main.Triggered:Connect(function()
		if talking() then
			open(view)
		else
			pet(view)
		end
	end)
	more.Triggered:Connect(function()
		open(view)
	end)
	main.Parent = head
	more.Parent = head
	view.Extra.Prompts = { main, more }
end

local function clip(name: string): Animation?
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local folder = rigs and rigs:FindFirstChild("Animations")
	local found = folder and folder:FindFirstChild(name)
	return if found and found:IsA("Animation") then found else nil
end

function Petting.Start(view: View, firstPerson: boolean): Session?
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character.PrimaryPart
	if not character or not humanoid or not root or character:GetAttribute("Ragdoll") == true then
		return nil
	end
	local head = view.Rig.Parts[view.Rig.Index.Head or 1]
	local offset = (head.Position - root.Position) * Vector3.new(1, 0, 1)
	local yaw = if offset.Magnitude > 0.1 then math.atan2(-offset.X, -offset.Z) else 0
	local session: Session = {
		View = view,
		Started = os.clock(),
		From = root.CFrame,
		Yaw = yaw,
		Track = nil,
		Ik = nil,
		Target = nil,
		Face = not firstPerson,
	}
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local animation = clip("Kneel")
	if animator and animation then
		local ok, track = pcall(animator.LoadAnimation, animator, animation)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action
			track:Play(0.25)
			session.Track = track
		end
	end
	local holding = (character:GetAttribute("Tool") :: number? or 0) ~= 0
	local side = if holding then "Left" else "Right"
	local chain = character:FindFirstChild(side .. "UpperArm")
	local hand = character:FindFirstChild(side .. "Hand")
	if chain and hand and chain:IsA("BasePart") and hand:IsA("BasePart") then
		local target = Instance.new("Attachment")
		target.Name = "PetHand"
		target.Position = Vector3.new(0, head.Size.Y * 0.5, 0)
		target.Parent = head
		local ik = Instance.new("IKControl")
		ik.Name = "PetReach"
		ik.Type = Enum.IKControlType.Position
		ik.ChainRoot = chain
		ik.EndEffector = hand
		ik.Target = target
		ik.Weight = 0
		ik.Parent = humanoid
		session.Ik, session.Target = ik, target
	end
	return session
end

function Petting.Stop(session: Session)
	if session.Track then
		session.Track:Stop(0.3)
	end
	if session.Ik then
		session.Ik:Destroy()
	end
	if session.Target then
		session.Target:Destroy()
	end
end

function Petting.Step(session: Session): boolean
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character.PrimaryPart
	local elapsed = os.clock() - session.Started
	if not character or not humanoid or not root or character:GetAttribute("Ragdoll") == true then
		return false
	end
	if elapsed > 0.35 and humanoid.MoveDirection.Magnitude > 0.1 then
		return false
	end
	if elapsed > duration or not session.View.Rig.Model.Parent then
		return false
	end
	if session.Face and elapsed <= 0.32 then
		local k = math.sin(math.min(1, elapsed / 0.3) * math.pi / 2)
		local _, fromYaw = session.From:ToOrientation()
		local delta = (session.Yaw - fromYaw + math.pi) % (math.pi * 2) - math.pi
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, fromYaw + delta * k, 0)
	end
	local ik = session.Ik
	if ik then
		local reach = math.sin(math.min(1, elapsed / 0.6) * math.pi / 2)
		local release = math.clamp((duration - elapsed) / 0.4, 0, 1)
		ik.Weight = reach * release
	end
	return true
end

return Petting
