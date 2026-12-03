--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Parent.Utils.GlideRig)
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
local fallbackRadius = 5.6
local motorAcceleration = math.deg(8)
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
			Enum.Material.SmoothPlastic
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
		Enum.Material.SmoothPlastic
	)
	wings.Transparency = 0.4
	local cross = Shape.Part(
		model,
		"Wings",
		Vector3.new(0.3, 9, 11.2),
		CFrame.new(0, 4.9, 0),
		colors.Glass,
		Enum.Material.SmoothPlastic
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
	local touchParts: { BasePart } = {}
	for _, part in group.Parts do
		if part.CanCollide and (part.Name == "Wings" or part:GetAttribute("Owner") == "Wings") then
			table.insert(touchParts, part)
		end
	end
	local rotor = GlideRig.Group(group, true)
	local up = root.CFrame.UpVector
	local axisSign = math.sign(group.Axis:Dot(up))
	local marker = Shape.Attachment(model, "WingEdge")
	local wingRadius = if marker then (marker.WorldPosition - at.Position).Magnitude else fallbackRadius
	local diameter = (wingRadius + 0.55) * 2
	local spin = 0
	local peak = 0
	local ejected = 0
	local pusher: Player? = nil
	local job: Types.Job? = nil
	local touched: { [Instance]: number } = {}
	local lastEjected: { [Instance]: number } = {}
	local used: { [string]: boolean } = {}
	local contacts: { RBXScriptConnection } = {}

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function eject(models: { Model }, players: { Player })
		local angular = math.rad(GlideRig.Rate(rotor)) * axisSign
		if math.abs(angular) < ejectSpin * math.pi * 2 then
			return
		end
		local turn = CFrame.fromAxisAngle(up, math.rad(GlideRig.Value(rotor)) * axisSign)
		local blade = CFrame.new(center) * turn * root.CFrame.Rotation
		local now = os.clock()
		local function contact(key: Instance, body: BasePart, padding: number): Vector3?
			if now < (lastEjected[key] or 0) then
				return nil
			end
			local sample = blade:PointToObjectSpace(body.Position)
			local radial = (body.Position - center) * Vector3.new(1, 0, 1)
			if
				radial.Magnitude < 0.55
				or radial.Magnitude > wingRadius + 0.15
				or math.abs(sample.Y) > 4.7
				or math.min(math.abs(sample.X), math.abs(sample.Z)) > padding
			then
				return nil
			end
			lastEjected[key] = now + 1.3
			return radial
		end
		for _, dummy in models do
			local torso = Crowd.Torso(dummy)
			if torso and context.Busy[dummy] == nil then
				local radial = contact(dummy, torso, 1.3)
				if not radial then
					continue
				end
				local speed = math.min(ejectCap, math.abs(angular) * radial.Magnitude)
				local outward = radial.Unit
				local tangent = Vector3.new(outward.Z, 0, -outward.X) * math.sign(angular)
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
				local radial = contact(player, body, 1.45)
				if not radial then
					continue
				end
				local speed = math.min(ejectCap, math.abs(angular) * radial.Magnitude)
				local outward = radial.Unit
				Crowd.Knock(
					context,
					player,
					Vector3.new(outward.Z, 0, -outward.X) * (math.sign(angular) * speed * 0.5) + outward * 10,
					"SpinArm"
				)
			end
		end
	end

	local function finish()
		GlideRig.Snap(rotor, GlideRig.Value(rotor))
		Sfx.Loop(context, root, "World", "SpinLoop", false)
		if peak >= 1 then
			context.Best(pusher, "DoorRpm", math.round(peak * 60), nil)
		end
		spin, peak, ejected = 0, 0, 0
		job = nil
		table.clear(touched)
		table.clear(lastEjected)
	end

	local function drive()
		local now = GlideRig.Value(rotor)
		local current = GlideRig.Rate(rotor)
		local target = spin * 360
		local decay = peak * 360 / coastSeconds
		local rising = target >= current
		local catch = math.abs(target - current) / (motorAcceleration + (if rising then decay else -decay))
		local ramp = if rising then motorAcceleration else -motorAcceleration
		local joined = now + current * catch + ramp * catch * catch / 2
		local cruise = current + ramp * catch
		local stop = math.max(cruise - 0.05 * 360, 0) / math.max(decay, 1e-3)
		GlideRig.Play(rotor, {
			Glide.Fall(catch, now, joined, current),
			Glide.Fall(stop, joined, joined + cruise * stop - decay * stop * stop / 2, cruise),
		})
	end

	local push: (speed: number, by: Player?) -> ()

	local function inside(body: BasePart): boolean
		local offset = (body.Position - center) * Vector3.new(1, 0, 1)
		return offset.Magnitude <= wingRadius + 0.65 and math.abs(body.Position.Y - center.Y) <= 4.7
	end

	local function walkSpeed(body: BasePart, character: Model?): number
		local speed = (body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and not humanoid.PlatformStand then
			speed = math.max(speed, humanoid.WalkSpeed * 0.45)
		end
		return speed
	end

	local function sweep(models: { Model }, players: { Player })
		for _, player in players do
			local body = Crowd.Root(player)
			if body and player:GetAttribute("Walking") and inside(body) then
				local speed = walkSpeed(body, player.Character)
				if speed > 4 then
					push(speed, player)
				end
			end
		end
		for _, dummy in models do
			local torso = Crowd.Torso(dummy)
			if torso and inside(torso) then
				local speed = walkSpeed(torso, dummy)
				if speed > 4 then
					push(speed, nil)
				end
			end
		end
	end

	local function coast(dt: number): boolean
		spin = math.max(0, spin - peak / coastSeconds * dt)
		if spin <= 0.05 then
			finish()
			return false
		end
		Sfx.Loop(context, root, "World", "SpinLoop", true, 0.6 + spin * 0.25)
		local models, players =
			Crowd.Query(context, CFrame.new(center), Vector3.new(diameter, 9, diameter), true)
		if spin > ejectSpin then
			eject(models, players)
		end
		sweep(models, players)
		return true
	end

	push = function(speed: number, by: Player?)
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
		drive()
		if not job then
			job = Jobs.Every(context, "RevolvingDoor", 0.25, coast)
		end
	end

	local function onWing(other: BasePart)
		local player = Crowd.Victim(other)
		local dummy = if player then nil else Crowd.Npc(other)
		if not player and not dummy and other.Anchored then
			return
		end
		local source: Instance = if player then player elseif dummy then dummy else other
		local now = os.clock()
		if now - (touched[source] or 0) < 0.3 then
			return
		end
		touched[source] = now
		local body = if player then Crowd.Root(player) elseif dummy then Crowd.Torso(dummy) else other
		if not body or not body.Parent or (player and not player:GetAttribute("Walking")) then
			return
		end
		if not inside(body) then
			return
		end
		local speed = walkSpeed(body, if player then player.Character else dummy)
		if speed > 4 then
			push(speed, player or (if dummy then nil else other:GetNetworkOwner()))
		end
	end
	for _, part in touchParts do
		part.CanTouch = true
		table.insert(contacts, part.Touched:Connect(onWing))
	end

	local function reset()
		Jobs.Stop(job)
		finish()
		table.clear(touched)
	end

	return {
		Reset = reset,
		Stop = function()
			reset()
			for _, connection in contacts do
				connection:Disconnect()
			end
		end,
	}
end

return Door
