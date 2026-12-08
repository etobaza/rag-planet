--!strict

local Crowd = require(script.Parent.Parent.Crowd)
local Shape = require(script.Parent.Parent.Shape)

local TowerAccess = {}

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

return TowerAccess
