--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Parent.Types)

export type Handle = { Reset: () -> (), Stop: () -> () }

local Door = {}

local maxSpin = 4
local ejectSpin = 2
local coastSeconds = 6
local ejectCap = 160
local wingRadius = 5.6
local colors = Shape.Colors

local function upright(
	model: Model,
	name: string,
	height: number,
	diameter: number,
	y: number,
	color: Color3,
	collide: boolean
): Part
	return Shape.Cylinder(
		model,
		name,
		height,
		diameter,
		CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		Enum.Material.Metal,
		collide
	)
end

local function standIn(model: Model)
	upright(model, "Canopy", 1.2, 13.2, 11, colors.Dark, false)
	for _, x in { -6, 6 } do
		local wall = Shape.Part(
			model,
			"Frame",
			Vector3.new(0.4, 10.4, 8.3),
			CFrame.new(x, 5.2, 0),
			colors.Glass,
			Enum.Material.Glass
		)
		wall.Transparency = 0.5
		if x > 0 then
			wall:SetAttribute("Owner", "Frame")
		end
	end
	local post = upright(model, "Post", 9.4, 0.8, 4.9, colors.Steel, true)
	local wings = Shape.Part(
		model,
		"Wings",
		Vector3.new(11.2, 9, 0.3),
		CFrame.new(0, 4.9, 0),
		colors.Glass,
		Enum.Material.Glass
	)
	wings.Transparency = 0.4
	local cross = Shape.Part(
		model,
		"Wings",
		Vector3.new(0.3, 9, 11.2),
		CFrame.new(0, 4.9, 0),
		colors.Glass,
		Enum.Material.Glass
	)
	cross.Transparency = 0.4
	cross:SetAttribute("Owner", "Wings")
	local pivot = Shape.Root(model).CFrame * CFrame.new(0, 4.9, 0)
	Shape.Moving(wings, "Spin", Vector3.yAxis, 0, pivot)
	Shape.Moving(post, "Spin", Vector3.yAxis, 0, pivot)
	Shape.Marker(model, "In", CFrame.new(0, 0, -7))
	Shape.Marker(model, "Out", CFrame.new(0, 0, 7))
end

function Door.Build(context: Types.Context, parent: Model, at: CFrame): Handle
	local model = Shape.Spawn(context, "RevolvingDoor", at, parent, standIn)
	model.Name = "RevolvingDoor"
	local root = Shape.Root(model)
	local center = (at * CFrame.new(0, 4.9, 0)).Position
	local group = Motion.Group(model, { "Wings", "Post" })
	local sensor = Shape.Sensor(model, "Push", Vector3.new(12, 9, 12), CFrame.new(0, 4.6, 0))
	local spin = 0
	local peak = 0
	local ejected = 0
	local pusher: Player? = nil
	local job: Types.Job? = nil
	local touched: { [Instance]: number } = {}
	local used: { [string]: boolean } = {}

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function eject()
		local models, players = Crowd.Query(context, CFrame.new(center), Vector3.new(12, 9, 12), true)
		local speed = math.min(ejectCap, spin * math.pi * 2 * wingRadius)
		for _, dummy in models do
			local torso = Crowd.Torso(dummy)
			if torso and context.Busy[dummy] == nil then
				local radial = (torso.Position - center) * Vector3.new(1, 0, 1)
				local outward = if radial.Magnitude > 0.1 then radial.Unit else Vector3.xAxis
				local tangent = Vector3.new(outward.Z, 0, -outward.X)
				Crowd.Launch(
					context,
					dummy,
					tangent * speed + outward * speed * 0.35 + Vector3.new(0, 10, 0),
					pusher,
					"RevolvingDoor"
				)
				Crowd.Caption(dummy, "Room's spinning.")
				Crowd.Say(context, dummy, "Dizzy")
				Crowd.Fx(context, Wire.Swirl, torso.Position, outward, 2)
				ejected += 1
				if ejected >= 4 then
					stunt(pusher, "Ejected4")
				end
				break
			end
		end
		for _, player in players do
			local body = Crowd.Root(player)
			if body then
				local radial = (body.Position - center) * Vector3.new(1, 0, 1)
				local outward = if radial.Magnitude > 0.1 then radial.Unit else Vector3.xAxis
				Crowd.Knock(
					context,
					player,
					Vector3.new(outward.Z, 0, -outward.X) * speed * 0.5 + outward * 10,
					"SpinArm"
				)
			end
		end
	end

	local function finish()
		Motion.Park(group)
		Sfx.Loop(context, root, "World", "SpinLoop", false)
		if peak >= 1 then
			context.Best(pusher, "DoorRpm", math.round(peak * 60), nil)
		end
		spin, peak, ejected = 0, 0, 0
		job = nil
		table.clear(touched)
	end

	local function coast(dt: number): boolean
		spin = math.max(0, spin - peak / coastSeconds * dt)
		if spin <= 0.05 then
			finish()
			return false
		end
		Motion.Spin(group, spin * math.pi * 2, 8)
		Sfx.Loop(context, root, "World", "SpinLoop", true, 0.6 + spin * 0.25)
		if spin > ejectSpin then
			eject()
		end
		return true
	end

	local function push(speed: number, by: Player?)
		local target = math.clamp(speed * 0.02, 0.3, maxSpin)
		if target <= spin then
			spin = math.min(maxSpin, spin + 0.05)
		else
			spin = target
		end
		peak = math.max(peak, spin)
		if by then
			pusher = by
		end
		if spin > ejectSpin then
			stunt(pusher, "RevolvingDoor")
			Crowd.Seen(context, center, "Toy", 50)
		end
		Motion.Spin(group, spin * math.pi * 2, 8)
		if not job then
			job = Jobs.Every(context, "RevolvingDoor", 0.25, coast)
		end
	end

	local connection = sensor.Touched:Connect(function(other: BasePart)
		local player = Crowd.Victim(other)
		local dummy = if player then nil else Crowd.Npc(other)
		local source: Instance = if player then player elseif dummy then dummy else other
		local now = os.clock()
		if now - (touched[source] or 0) < 0.3 then
			return
		end
		touched[source] = now
		local speed: number
		if player then
			local body = Crowd.Root(player)
			speed = if body then body.AssemblyLinearVelocity.Magnitude else 0
		elseif dummy then
			local torso = Crowd.Torso(dummy)
			speed = if torso then torso.AssemblyLinearVelocity.Magnitude else 0
		elseif not other.Anchored then
			speed = other.AssemblyLinearVelocity.Magnitude
		else
			return
		end
		if speed > 4 then
			push(speed, player or (if dummy then nil else other:GetNetworkOwner()))
		end
	end)

	local function reset()
		Jobs.Stop(job)
		finish()
		table.clear(touched)
	end

	return {
		Reset = reset,
		Stop = function()
			reset()
			connection:Disconnect()
		end,
	}
end

return Door
