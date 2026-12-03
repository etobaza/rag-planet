--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Crowd = require(script.Parent.Crowd)
local Jobs = require(script.Parent.Jobs)
local Types = require(script.Parent.Types)

local Stray = {}

local function candidate(context: Types.Context, root: BasePart): (Model?, Types.Area?)
	local look = root.CFrame.LookVector
	local best: Model? = nil
	local gap = math.huge
	for _, model in context.Services.NpcService:Each() do
		local part = model.PrimaryPart
		if part and Crowd.Calm(context, model) then
			local offset = part.Position - root.Position
			local distance = offset.Magnitude
			if distance > 12 and distance < 80 and look:Dot(offset.Unit) > 0.5 and distance < gap then
				best, gap = model, distance
			end
		end
	end
	if not best or not best.PrimaryPart then
		return nil, nil
	end
	local from = best.PrimaryPart.Position
	local area: Types.Area? = nil
	local near = 140
	for _, option in context.Areas do
		local distance = (option.CFrame.Position - from).Magnitude
		local raised = option.CFrame.Position.Y - option.Size.Y / 2 > context.Floor + 2
		if option.Deadly and not raised and distance < near then
			area, near = option, distance
		end
	end
	return best, area
end

local function wander(context: Types.Context)
	local players = Players:GetPlayers()
	if #players == 0 then
		return
	end
	local player = players[context.Random:NextInteger(1, #players)]
	local root = Crowd.Root(player)
	if not root then
		return
	end
	local model, area = candidate(context, root)
	if not model or not area then
		return
	end
	local inside = area.CFrame
		* CFrame.new(
			context.Random:NextNumber(-0.25, 0.25) * area.Size.X,
			0,
			context.Random:NextNumber(-0.25, 0.25) * area.Size.Z
		)
	Crowd.Say(context, model, "Curious")
	Crowd.Send(context, model, inside.Position, function() end)
end

function Stray.Start(context: Types.Context)
	local due = os.clock() + context.Random:NextNumber(NpcConfig.StraySeconds[1], NpcConfig.StraySeconds[2])
	Jobs.Every(context, "Stray", 5, function()
		local now = os.clock()
		if now >= due then
			due = now + context.Random:NextNumber(NpcConfig.StraySeconds[1], NpcConfig.StraySeconds[2])
			wander(context)
		end
		return true
	end)
end

return Stray
