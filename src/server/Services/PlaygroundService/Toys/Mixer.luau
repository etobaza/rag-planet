--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Rider = {
	Model: Model,
	Release: () -> (),
}

local Mixer = {}

local runSeconds = 30
local spinSpeed = 3
local capacity = 2
local colors = Shape.Colors
local drumAxis = Vector3.new(0, 0.309, 0.951)

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	local root = Shape.Root(model).CFrame
	Shape.Part(model, "Frame", Vector3.new(4.4, 1.2, 14), CFrame.new(0, 2.2, -1), colors.Dark, metal)
	Shape.Part(model, "Frame", Vector3.new(0.6, 0.6, 4), CFrame.new(0, 1.4, -8.5), colors.Dark, metal)
	Shape.Part(model, "Frame", Vector3.new(3, 3.4, 2.6), CFrame.new(0, 4.4, -5.6), colors.Orange, metal)
	for _, x in { -2.85, 2.85 } do
		Shape.Cylinder(
			model,
			"Wheels",
			0.6,
			2.6,
			CFrame.new(x, 1.3, 0.2),
			colors.Rubber,
			Enum.Material.Rubber
		)
	end
	local center = Vector3.new(0, 5.4, 0.5)
	local up = Vector3.new(0, 0.951, -0.309)
	local frame = CFrame.fromMatrix(center, drumAxis, up, drumAxis:Cross(up))
	local drum = Shape.Cylinder(model, "Drum", 10, 6, frame, colors.Orange, metal)
	Shape.Moving(drum, "Spin", drumAxis, 0, root * CFrame.new(center))
	local lip =
		Shape.Cylinder(model, "DrumLip", 0.4, 4.2, frame * CFrame.new(5.1, 0, 0), colors.Rubber, metal, false)
	lip:SetAttribute("Owner", "Drum")
	Shape.Marker(
		model,
		"Mouth",
		CFrame.fromMatrix(
			Vector3.new(0, 6.791, 4.78),
			-Vector3.xAxis,
			Vector3.new(0, 0.951, -0.309),
			-drumAxis
		)
	)
end

function Mixer.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "CementMixer", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local drum = Motion.Group(model, { "Drum" })
	local mouth = Shape.At(model, "Mouth")
	local out = mouth.LookVector
	local collide: { [BasePart]: boolean } = {}
	for _, part in drum.Parts do
		collide[part] = part.CanCollide
	end

	local token = 0
	local running = false
	local fetching = false
	local riders: { Rider } = {}
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local job: Types.Job? = nil
	local control: Controls.Control

	local function solid(on: boolean)
		for part, original in collide do
			part.CanCollide = on and original
		end
	end

	local function feed(dummy: Model)
		if #riders >= capacity then
			return
		end
		for _, rider in riders do
			if rider.Model == dummy then
				return
			end
		end
		solid(false)
		local slot = #riders
		local offset = drum.Primary.CFrame:ToObjectSpace(
			mouth * CFrame.new(if slot == 0 then 1.1 else -1.1, 0, 1.6) * CFrame.Angles(math.pi / 2, 0, 0)
		)
		local release = Crowd.Strap(context, dummy, drum.Primary, offset, true)
		table.insert(riders, { Model = dummy, Release = release })
		Crowd.Caption(dummy, "In the mix")
		Crowd.Say(context, dummy, "Scared")
		Sfx.Play(context, drum.Primary, "Goo", "Squelch")
	end

	local function spit(run: number)
		if run ~= token then
			return
		end
		for _, rider in riders do
			rider.Release()
			if rider.Model.Parent then
				Crowd.Launch(context, rider.Model, out * 30 + Vector3.yAxis * 10, operator, "Mixer")
				Crowd.Caption(rider.Model, "Thoroughly mixed")
				Crowd.Say(context, rider.Model, "Dizzy")
			end
		end
		table.clear(riders)
		Crowd.Fx(context, Wire.Dust, mouth.Position, out, 8)
		Crowd.Shake(context, mouth.Position, 0.25)
		Sfx.Play(context, drum.Primary, "Hit", "Thunk")
		Motion.Park(drum)
		solid(true)
	end

	local function finish(run: number)
		if run ~= token then
			return
		end
		running = false
		Jobs.Stop(job)
		job = nil
		Sfx.Loop(context, drum.Primary, "World", "GrindLoop", false)
		Sfx.Loop(context, root, "World", "Motor", false)
		Motion.Spin(drum, 0, spinSpeed * 2)
		task.delay(1.2, spit, run)
		task.delay(1.4, function()
			if run == token then
				control.Enable(true)
			end
		end)
	end

	local function start(player: Player?)
		if running then
			return
		end
		running = true
		operator = player
		control.Enable(false)
		if player and not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Mixer")
		end
		token += 1
		local run = token
		Crowd.Caption(model, "Mixing...")
		Sfx.Play(context, root, "World", "EngineStart")
		Sfx.Loop(context, root, "World", "Motor", true)
		Crowd.Seen(context, mouth.Position, "Toy", 50)
		task.delay(0.8, function()
			if run ~= token then
				return
			end
			if #riders > 0 then
				solid(false)
			end
			Motion.Spin(drum, spinSpeed, 2)
			Sfx.Loop(context, drum.Primary, "World", "GrindLoop", true, 0.6)
			local elapsed, bruise = 0, 0
			job = Jobs.Every(context, "Mixer", 0.5, function(dt: number)
				if run ~= token then
					return false
				end
				elapsed += dt
				bruise += dt
				local models = Crowd.Query(context, mouth, Vector3.new(5, 5, 5))
				for _, body in models do
					if context.Busy[body] == nil then
						feed(body)
					end
				end
				if bruise >= 1 then
					bruise = 0
					for _, rider in riders do
						local torso = Crowd.Torso(rider.Model)
						if torso then
							Crowd.Hurt(context, rider.Model, torso, Body.Blunt, 3, Vector3.zero, operator)
						end
						if context.Random:NextNumber() < 0.3 then
							Crowd.Say(context, rider.Model, "Dizzy")
						end
					end
				end
				if elapsed >= runSeconds then
					finish(run)
					return false
				end
				return true
			end)
		end)
	end

	local function send(player: Player)
		if fetching or #riders >= capacity then
			return
		end
		fetching = true
		operator = player
		Crowd.Fetch(context, {
			At = mouth,
			Walk = Vector3.new(mouth.Position.X, context.Floor, mouth.Position.Z) + out * 4,
			Near = 5,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				feed(dummy)
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	local function toggle(player: Player)
		if running then
			finish(token)
		else
			start(player)
		end
	end

	control = Controls.Add(
		context,
		"Button",
		root.CFrame * CFrame.new(4.2, 0, -5),
		"Mixer on/off",
		"Cement mixer",
		0.3,
		toggle
	)
	Shape.Prompt(Shape.Attachment(model, "Mouth") or root, "Feed a dummy", "Cement mixer", 0.3, 14, send)

	local function reset()
		token += 1
		running = false
		fetching = false
		Jobs.Stop(job)
		job = nil
		for _, rider in riders do
			rider.Release()
		end
		table.clear(riders)
		Sfx.Loop(context, drum.Primary, "World", "GrindLoop", false)
		Sfx.Loop(context, root, "World", "Motor", false)
		Motion.Park(drum)
		solid(true)
		control.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Mixer
