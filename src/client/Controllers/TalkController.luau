--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Talk = require(ReplicatedStorage.Sandbox.Talk)
local Packets = require(ReplicatedStorage.Packets)

local TalkController = { Name = "TalkController" }

local tune = NpcConfig.Minds
local localPlayer = Players.LocalPlayer
local controllers: { [string]: any } = {}
local offer = Vide.source(nil :: Model?)
local target = Vide.source(nil :: Model?)
local nearby: { Model } = {}
local prompt: ProximityPrompt? = nil
local loop: thread? = nil
local attendedAt = 0
local physical = { Down = true, Dead = true, Held = true, Frozen = true, Crawl = true }
local attend: Talk.Intent =
	{ Kind = Talk.Kinds.Unknown, Code = 0, Words = 0, Polite = false, Group = false, Rude = false }

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function eligible(model: Model?): boolean
	if not model or not model.Parent or not rootOf(model) then
		return false
	end
	local mode = model:GetAttribute("Mode")
	return model:GetAttribute("Alive") ~= false
		and model:GetAttribute("Awake") ~= false
		and model:GetAttribute("Zombie") ~= true
		and model:GetAttribute("Law") == nil
		and not (type(mode) == "string" and physical[mode])
end

local function body(): BasePart?
	local character = localPlayer.Character
	local root = character and character.PrimaryPart
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return nil
	end
	local sandbox = controllers.SandboxController
	if not sandbox or not sandbox:IsWalking() or sandbox:IsHolding() then
		return nil
	end
	return root
end

local function reach(model: Model): number
	local scale = model:GetAttribute("Scale")
	return tune.OfferRange * math.max(1, if type(scale) == "number" then scale else 1)
end

local function pick(root: BasePart): Model?
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame else root.CFrame
	local best, bestGap, looked = nil, math.huge, false
	for _, model in controllers.NpcController:Near(root.Position, tune.OfferRange, nearby) do
		local npcRoot = rootOf(model)
		if npcRoot and eligible(model) then
			local offset = npcRoot.Position - root.Position
			local gap = offset.Magnitude
			local flat = offset * Vector3.new(1, 0, 1)
			local toward = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zero
			local seen = (npcRoot.Position - eye.Position).Unit:Dot(eye.LookVector) >= tune.OfferLook
			local facing = root.CFrame.LookVector:Dot(toward) >= tune.OfferFacing
				or npcRoot.CFrame.LookVector:Dot(-toward) >= tune.OfferFacing
			if
				gap <= reach(model)
				and (seen or facing)
				and ((seen and not looked) or (seen == looked and gap < bestGap))
			then
				best, bestGap, looked = model, gap, seen
			end
		end
	end
	return best
end

local function place(model: Model?)
	local current = prompt
	if not current then
		return
	end
	if not model then
		current.Parent = nil
		return
	end
	local name = controllers.NpcController:DisplayName(model)
	current.ObjectText = name or ""
	current.MaxActivationDistance = reach(model) * tune.OfferKeep
	current.Parent = rootOf(model)
end

local function refresh()
	local root = body()
	local talking = Vide.untrack(target)
	local ui = controllers.UIController
	if talking and not ui:IsOpen("Talk") then
		target(nil)
		talking = nil
	end
	if talking then
		local npcRoot = rootOf(talking)
		local gone = not root
			or not npcRoot
			or not eligible(talking)
			or (npcRoot.Position - root.Position).Magnitude > reach(talking) * tune.OfferKeep
		if gone then
			TalkController:Close()
			talking = nil
		end
	end
	local chosen = talking or (if root then pick(root) else nil)
	if chosen ~= Vide.untrack(offer) then
		offer(chosen)
		place(chosen)
	end
end

function TalkController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function TalkController.Start(_self: any)
	local made = Instance.new("ProximityPrompt")
	made.Name = "TalkPrompt"
	made.ActionText = "Talk"
	made.Style = Enum.ProximityPromptStyle.Custom
	made.KeyboardKeyCode = Enum.KeyCode.T
	made.GamepadKeyCode = Enum.KeyCode.DPadUp
	made.HoldDuration = 0
	made.RequiresLineOfSight = false
	made.ClickablePrompt = false
	made.Triggered:Connect(function()
		TalkController:Toggle()
	end)
	prompt = made
	loop = task.spawn(function()
		while true do
			refresh()
			task.wait(tune.OfferEvery)
		end
	end)
end

function TalkController.Destroy(_self: any)
	if loop then
		task.cancel(loop)
		loop = nil
	end
	if prompt then
		prompt:Destroy()
		prompt = nil
	end
	offer(nil)
	target(nil)
end

function TalkController.Open(_self: any, model: Model?)
	local chosen = model or Vide.untrack(offer)
	if not chosen or not eligible(chosen) then
		return
	end
	if Vide.untrack(target) == nil then
		controllers.AudioController:Play("UI/Talk")
	end
	target(chosen)
	offer(chosen)
	place(chosen)
	controllers.UIController:Open("Talk")
	local now = os.clock()
	if now - attendedAt >= 1 then
		attendedAt = now
		local kind, code, flags = Talk.Pack(attend)
		Packets.NpcTalk:Fire(chosen, kind, code, flags)
	end
end

function TalkController.Close(_self: any)
	target(nil)
	controllers.UIController:Close("Talk")
end

function TalkController.Toggle(self: any)
	if Vide.untrack(target) then
		self:Close()
	else
		self:Open(nil)
	end
end

function TalkController.GetTarget(_self: any): Model?
	return target()
end

function TalkController.GetOffer(_self: any): Model?
	return offer()
end

return TalkController
