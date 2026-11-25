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

local CrateSwing = {}

local pullBack = 70
local pullSpeed = 0.9
local swingSeconds = 7
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	local pivot = Shape.Root(model).CFrame * CFrame.new(0, 28, 0)
	Shape.Part(
		model,
		"Footing",
		Vector3.new(19.8, 0.8, 10),
		CFrame.new(0, 0.4, 0),
		colors.Concrete,
		nil,
		false
	)
	for _, x in { -9, 9 } do
		Shape.Part(model, "Frame", Vector3.new(1.2, 29, 1.2), CFrame.new(x, 14.5, 0), colors.Yellow, metal)
		Shape.Part(model, "Frame", Vector3.new(1, 1, 9), CFrame.new(x, 1, 0), colors.Yellow, metal)
	end
	Shape.Part(model, "Frame", Vector3.new(19.8, 1.2, 1.2), CFrame.new(0, 28.6, 0), colors.Yellow, metal)
	local chain = Shape.Part(
		model,
		"Chains",
		Vector3.new(0.4, 19.5, 0.4),
		CFrame.new(-1.6, 19.35, 0),
		colors.Dark,
		metal,
		false
	)
	Shape.Moving(chain, "Hinge", Vector3.xAxis, 60, pivot)
	local other = Shape.Part(
		model,
		"ChainB",
		Vector3.new(0.4, 19.5, 0.4),
		CFrame.new(1.6, 19.35, 0),
		colors.Dark,
		metal,
		false
	)
	other:SetAttribute("Owner", "Chains")
	local crate = Shape.Part(
		model,
		"Crate",
		Vector3.new(6, 6, 6),
		CFrame.new(0, 6.8, 0),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Shape.Moving(crate, "Hinge", Vector3.xAxis, 60, pivot)
	Shape.Marker(model, "Crate", CFrame.new(0, 6.8, 0))
	Shape.Marker(model, "Hinge", CFrame.new(0, 28, 0))
end

local function scaffoldStandIn(model: Model)
	local metal = Enum.Material.Metal
	for _, x in { -7.5, 7.5 } do
		for _, z in { -2.7, 2.7 } do
			Shape.Part(model, "Tubes", Vector3.new(0.6, 16, 0.6), CFrame.new(x, 8, z), colors.Steel, metal)
		end
	end
	Shape.Part(
		model,
		"Boards",
		Vector3.new(15.6, 0.6, 5.6),
		CFrame.new(0, 15.8, 0),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Shape.Part(
		model,
		"Braces",
		Vector3.new(14.7, 0.3, 0.3),
		CFrame.new(0, 8, 2.95) * CFrame.Angles(0, 0, 0.8),
		colors.Steel,
		metal,
		false
	)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Size = Vector3.new(2, 16, 2)
	ladder.CFrame = Shape.Root(model).CFrame * CFrame.new(5, 8, -3.6)
	ladder.Anchored = true
	ladder.CanTouch = false
	ladder.CastShadow = false
	ladder.Color = colors.Steel
	ladder.Parent = model
	Shape.Marker(model, "Ladder", CFrame.new(5, 0, -4.6))
	Shape.Marker(model, "Top", CFrame.new(0, 16.1, 0))
end

function CrateSwing.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "SwingCrate", base * CFrame.new(0, 0, 3), context.Root, standIn)
	model.Name = zone.Name
	local scaffold = Shape.Spawn(context, "Scaffold", base * CFrame.new(0, 0, -18.3), model, scaffoldStandIn)
	local root = Shape.Root(model)
	local swing = Motion.Group(model, { "Chains", "Crate" })
	local crate = Shape.Need(model, "Crate")
	local top = Shape.At(scaffold, "Top")
	local ladder = Shape.At(scaffold, "Ladder")
	Shape.Spot(context, "Drop", top)
	Shape.Spot(context, "Watch", top)
	Shape.Spot(context, "Climb", ladder)

	local token = 0
	local busy = false
	local fetching = false
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local hitAt: { [Instance]: number } = {}
	local job: Types.Job? = nil
	local control: Controls.Control

	local function settle(run: number)
		if run ~= token then
			return
		end
		Jobs.Stop(job)
		job = nil
		Motion.Swing(swing, 0, 0.5)
		task.delay(2.6, function()
			if run ~= token then
				return
			end
			Motion.Park(swing)
			busy = false
			control.Enable(true)
		end)
	end

	local function sweep(run: number)
		local born = os.clock()
		job = Jobs.Every(context, "CrateSwing", 0.1, function()
			if run ~= token then
				return false
			end
			local velocity = crate.AssemblyLinearVelocity
			local speed = velocity.Magnitude
			if speed > 6 then
				local models, people = Crowd.Query(context, crate.CFrame, Vector3.new(8, 8, 8), true)
				local now = os.clock()
				local fling = velocity * 1.1 + Vector3.yAxis * 8
				for index, body in models do
					local torso = Crowd.Torso(body)
					if torso and index <= 8 and (hitAt[body] or 0) < now then
						hitAt[body] = now + 1
						Crowd.Strike(context, torso, fling, Body.Blunt, 10 + speed * 0.5, "Crate", operator)
						Crowd.Caption(body, "Swept off by a crate")
						Crowd.Say(context, body, "Flying")
						Crowd.Shake(context, crate.Position, math.min(speed / 220, 0.4))
						Crowd.Fx(context, Wire.Thud, torso.Position, velocity.Unit, math.min(speed, 50))
						Sfx.Play(context, crate, "Hit", "Wood")
					end
				end
				for _, person in people do
					local character = person.Character
					if character and (hitAt[character] or 0) < now then
						hitAt[character] = now + 1
						Crowd.Knock(context, person, fling, "Crate")
					end
				end
			end
			if os.clock() - born > swingSeconds then
				settle(run)
				return false
			end
			return true
		end)
	end

	local function swingIt(player: Player)
		if busy then
			return
		end
		busy = true
		operator = player
		control.Enable(false)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "CrateSwing")
		end
		token += 1
		local run = token
		table.clear(hitAt)
		Crowd.Caption(model, "Heads up!")
		Sfx.Play(context, root, "World", "Ratchet")
		Motion.Swing(swing, -pullBack, pullSpeed)
		Crowd.Seen(context, top.Position, "Toy", 60)
		task.delay(math.rad(pullBack) / pullSpeed + 0.4, function()
			if run ~= token then
				return
			end
			Motion.Loose(swing)
			Sfx.Play(context, crate, "World", "Creak")
			Sfx.Play(context, crate, "World", "Whoosh")
			sweep(run)
		end)
	end

	local function send(player: Player)
		if fetching then
			return
		end
		fetching = true
		operator = player
		Crowd.Fetch(context, {
			At = top,
			Walk = ladder.Position,
			Near = 6,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				local spot = top * CFrame.new(context.Random:NextNumber(-5, 5), 3, 1.8)
				dummy:PivotTo(CFrame.new(spot.Position) * root.CFrame.Rotation)
				Crowd.Fx(context, Wire.Pop, spot.Position, Vector3.yAxis, 1)
				Crowd.Caption(dummy, "Nice view up here")
				Crowd.Say(context, dummy, "Calm")
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	control = Controls.Add(
		context,
		"Button",
		root.CFrame * CFrame.new(10.5, 0, 6),
		"Swing",
		"Crate swing",
		0.3,
		swingIt
	)
	Shape.Prompt(
		Shape.Attachment(scaffold, "Ladder") or Shape.Root(scaffold),
		"Send a dummy up",
		"Scaffold",
		0.3,
		14,
		send
	)

	local function reset()
		token += 1
		busy = false
		fetching = false
		Jobs.Stop(job)
		job = nil
		table.clear(hitAt)
		Motion.Park(swing)
		control.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return CrateSwing
