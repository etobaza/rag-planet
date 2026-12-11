--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Folders = require(script.Parent.Parent.Parent.Parent.Utils.SandboxFolders)
local Charges = require(script.Parent.Parent.Charges)
local Projectiles = require(script.Parent.Parent.Projectiles)
local Shots = require(script.Parent.Parent.Shots)
local Types = require(script.Parent.Parent.Types)

type Live = Projectiles.Live
type Line = {
	Rope: RopeConstraint,
	Head: Attachment,
	Npc: Model?,
	Wall: boolean,
	Player: Player,
	Reeled: boolean,
}

local Launcher = {}
local lines: { [Types.Fighter]: Line } = setmetatable({} :: any, { __mode = "k" })
local tan = Color3.fromRGB(198, 164, 112)

local function cut(context: Types.Context, fighter: Types.Fighter)
	local line = lines[fighter]
	if not line then
		return
	end
	lines[fighter] = nil
	line.Rope:Destroy()
	line.Head:Destroy()
	if line.Npc then
		context.Services.NpcService:Release(line.Npc, line.Player)
	end
end

local function reel(context: Types.Context, fighter: Types.Fighter)
	local line = lines[fighter]
	if not line or not line.Rope.Parent then
		return
	end
	if line.Npc and not line.Reeled then
		line.Reeled = true
		context.Services.ProgressService:Stunt(line.Player, "HarpoonPull", 1)
	end
	local rope = line.Rope
	rope.WinchEnabled = true
	rope.WinchTarget = 2.5
	rope.WinchSpeed = if line.Wall then 45 else 30
	rope.WinchForce = 9000
	rope.WinchResponsiveness = 40
	task.delay(4, function()
		if lines[fighter] == line then
			cut(context, fighter)
		end
	end)
end

local function hook(context: Types.Context, fighter: Types.Fighter, result: RaycastResult)
	cut(context, fighter)
	local part = result.Instance
	local character = fighter.Player.Character
	local hand = character and character:FindFirstChild("RightHand")
	if not part:IsA("BasePart") or not hand or not hand:IsA("BasePart") then
		return
	end
	local grip = hand:FindFirstChild("HarpoonLine") :: Attachment?
	if not grip then
		local made = Instance.new("Attachment")
		made.Name = "HarpoonLine"
		made.Parent = hand
		grip = made
	end
	local head = Instance.new("Attachment")
	head.Name = "HarpoonHead"
	head.WorldPosition = result.Position
	head.Parent = part
	local rope = Instance.new("RopeConstraint")
	rope.Name = "HarpoonRope"
	rope.Attachment0, rope.Attachment1 = grip, head
	rope.Length = (hand.Position - result.Position).Magnitude + 3
	rope.Visible = true
	rope.Thickness = 0.07
	rope.Color = BrickColor.new(tan)
	rope.Parent = Folders.Get("Lines")
	local npcs = context.Services.NpcService
	local npc: Model? = npcs:Find(part)
	if npc and not npcs:Grab(npc, fighter.Player) then
		npc = nil
	end
	local line: Line =
		{ Rope = rope, Head = head, Npc = npc, Wall = part.Anchored, Player = fighter.Player, Reeled = false }
	lines[fighter] = line
	task.delay(20, function()
		if lines[fighter] == line then
			cut(context, fighter)
		end
	end)
end

local function lander(fighter: Types.Fighter, tool: Tools.Tool)
	local key = tool.Key
	if key == "Rocket" then
		return function(context: Types.Context, shot: Live, result: RaycastResult): boolean
			Charges.Blast(context, result.Position + result.Normal * 0.5, tool, shot.Owner)
			return false
		end
	elseif key == "Slingshot" then
		return Shots.Blunt
	elseif key == "Harpoon" then
		return function(context: Types.Context, shot: Live, result: RaycastResult): boolean
			local keep = Shots.Pierce(context, shot, result)
			if not keep then
				hook(context, fighter, result)
			end
			return keep
		end
	end
	return Shots.Pierce
end

function Launcher.Fire(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	local power, _, alt = Combat.Unpack(charge)
	if tool.Key == "Harpoon" then
		if alt then
			cut(context, fighter)
			return
		elseif lines[fighter] then
			reel(context, fighter)
			return
		end
	elseif alt then
		return
	end
	local draw = if tool.Hold > 0 then power else 1
	local speed = if tool.Key == "Rocket"
		then tool.Speed * 0.65
		elseif tool.Hold > 0 then tool.Speed * (0.35 + 0.65 * draw)
		else tool.Speed
	local velocity = direction * speed
	local player = fighter.Player
	Projectiles.Launch(context, player, tool, origin, velocity, {
		Power = draw,
		Solid = tool.Key == "Rocket",
		Land = lander(fighter, tool),
		Expire = if tool.Key == "Rocket"
			then function(expiring: Types.Context, shot: Live)
				Charges.Blast(expiring, shot.Position, tool, player)
			end
			else function() end,
	})
	if tool.Key == "Rocket" then
		context.Services.FxService:Emit(Wire.Smoke, origin - direction * 3, -direction, 8, player)
	end
	Shots.Relay(player, tool, origin, velocity)
end

return Launcher
