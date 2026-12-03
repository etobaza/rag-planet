--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local SubwayGrate = {}

local period = 20
local rumble = 1
local lift = 40
local sprintLift = 70
local nearby = 150
local colors = Shape.Colors

local function standIn(model: Model)
	Shape.Part(
		model,
		"Frame",
		Vector3.new(10, 0.6, 6),
		CFrame.new(0, 0.3, 0),
		colors.Dark,
		Enum.Material.DiamondPlate
	)
	Shape.Part(
		model,
		"Bars",
		Vector3.new(8.66, 0.27, 5.2),
		CFrame.new(0, 0.62, 0),
		colors.Steel,
		Enum.Material.Metal,
		false
	)
	Shape.Marker(model, "Vent", CFrame.new(0, 0.6, 0))
end

function SubwayGrate.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "SubwayGrate", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local vent = Shape.At(model, "Vent")
	local above = root.CFrame.Rotation + vent.Position + Vector3.yAxis * 3
	local npcs = context.Services.NpcService
	local token = 0
	local due = os.clock() + period
	local used: { [string]: boolean } = {}

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function blow(current: number)
		if current ~= token then
			return
		end
		local models, players = Crowd.Query(context, above, Vector3.new(10, 6, 6), true)
		Crowd.Fx(context, Wire.Steam, vent.Position, Vector3.yAxis, 10)
		Crowd.Fx(context, Wire.Dust, vent.Position, Vector3.yAxis, 4)
		Sfx.Play(context, root, "Gadget", "AirBlast")
		for index, dummy in models do
			if index > 8 then
				break
			end
			Crowd.Launch(context, dummy, Vector3.new(0, lift, 0), nil, "SubwayGrate")
			Crowd.Say(context, dummy, "Startle")
			task.delay(1.6, function()
				if dummy.Parent then
					Crowd.Caption(dummy, "...right on my bottom.")
				end
			end)
		end
		for _, player in players do
			local body = Crowd.Root(player)
			local running = body and (body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 20
			Crowd.Bounce(player, Vector3.new(0, if running then sprintLift else lift, 0), 0.15)
			stunt(player, "SubwayGrate")
		end
		if #models > 0 then
			Crowd.Caption(model, "WHOOSH")
			npcs:Incident(vent.Position, 8, 60)
		end
	end

	local function cycle()
		token += 1
		local current = token
		Sfx.Play(context, root, "World", "TrainLoop", 0.6)
		Crowd.Shake(context, vent.Position, 0.1)
		Crowd.Fx(context, Wire.Dust, vent.Position, Vector3.yAxis, 2)
		local curious = Crowd.Query(context, above, Vector3.new(16, 6, 12))
		for _, dummy in curious do
			Crowd.Say(context, dummy, "Curious")
		end
		task.delay(rumble, function()
			blow(current)
		end)
	end

	local job = Jobs.Every(context, "SubwayGrate", 2, function()
		local now = os.clock()
		if now < due then
			return true
		end
		due = now + period
		for _, player in Players:GetPlayers() do
			local body = Crowd.Root(player)
			if body and (body.Position - vent.Position).Magnitude < nearby then
				cycle()
				break
			end
		end
		return true
	end)

	local function reset()
		token += 1
		due = os.clock() + period
	end

	return {
		Name = zone.Name,
		Model = model,
		Reset = reset,
		Stop = function()
			reset()
			Jobs.Stop(job)
		end,
	}
end

return SubwayGrate
