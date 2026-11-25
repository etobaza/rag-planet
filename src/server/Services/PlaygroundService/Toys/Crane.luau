--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Props = require(script.Parent.Parent.Props)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Beam = {
	Model: Model,
	Part: BasePart,
	Home: CFrame,
	Offset: CFrame,
	Falling: boolean,
	Since: number,
}

local Crane = {}

local reach = 20
local slewSpeed = 0.7
local beamLife = 20
local colors = Shape.Colors
local jibParts =
	{ "Jib", "JibLattice", "Ties", "Cab", "CabGlass", "Counterweight", "Apex", "Trolley", "Cable", "Hook" }

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	local root = Shape.Root(model).CFrame
	local slew = root * CFrame.new(0, 131, 0)
	Shape.Part(
		model,
		"Base",
		Vector3.new(16, 4, 16),
		CFrame.new(0, 2, 0),
		colors.Concrete,
		Enum.Material.Concrete
	)
	Shape.Part(model, "Mast", Vector3.new(7.4, 128, 7.4), CFrame.new(0, 66, 0), colors.Yellow, metal)
	Shape.Part(model, "Turntable", Vector3.new(7.2, 1.2, 7.2), CFrame.new(0, 130.4, 0), colors.Dark, metal)
	local spinning = {
		Shape.Part(model, "Jib", Vector3.new(4.6, 3.5, 68), CFrame.new(0, 133.15, -16), colors.Yellow, metal),
		Shape.Part(
			model,
			"Counterweight",
			Vector3.new(3.6, 2.6, 4.7),
			CFrame.new(0, 130.6, 14.6),
			colors.Concrete
		),
		Shape.Part(model, "Cab", Vector3.new(2.4, 2.8, 3), CFrame.new(3.4, 132.4, -2.6), colors.White, metal),
		Shape.Part(model, "Apex", Vector3.new(3.4, 9.4, 3.4), CFrame.new(0, 137, 0), colors.Yellow, metal),
	}
	for _, part in spinning do
		Shape.Moving(part, "Spin", Vector3.yAxis, 0, slew)
		part.CastShadow = false
	end
	local trolley = Shape.Part(
		model,
		"Trolley",
		Vector3.new(2.7, 1.1, 2.4),
		CFrame.new(0, 131.55, -10),
		colors.Dark,
		metal,
		false
	)
	Shape.Moving(trolley, "Slide", Vector3.new(0, 0, -1), 38, root * CFrame.new(0, 131.4, -10))
	local hookPivot = root * CFrame.new(0, 126, -10)
	local cable = Shape.Part(
		model,
		"Cable",
		Vector3.new(0.2, 4.3, 0.2),
		CFrame.new(0, 128.95, -10),
		colors.Dark,
		metal,
		false
	)
	Shape.Moving(cable, "Slide", Vector3.new(0, -1, 0), 100, hookPivot)
	local hook = Shape.Part(
		model,
		"Hook",
		Vector3.new(1.56, 3.38, 1),
		CFrame.new(0, 125.2, -10),
		colors.Red,
		metal,
		false
	)
	Shape.Moving(hook, "Slide", Vector3.new(0, -1, 0), 100, hookPivot)
	Shape.Marker(model, "Drop", CFrame.new(0, 130, -30))
	Shape.Marker(model, "Hook", CFrame.new(0, 124, -10))
	Shape.Marker(model, "Slew", CFrame.new(0, 131, 0))
	Shape.Marker(model, "TrolleyEnd", CFrame.new(0, 131.4, -48))
end

local function beamStandIn(model: Model)
	Shape.Part(model, "Beam", Vector3.new(2, 2, 24), CFrame.new(0, 1, 0), colors.Steel, Enum.Material.Metal)
	Shape.Part(model, "Plate", Vector3.new(0.24, 1.1, 2.4), CFrame.new(1.12, 1, 0), colors.Yellow, nil, false)
	Shape.Marker(model, "Center", CFrame.new(0, 1, 0))
	Shape.Marker(model, "Number", CFrame.new(1.25, 1, 0))
end

local function present(model: Model, names: { string }): { string }
	local found = {}
	for _, name in names do
		if Shape.Find(model, name) then
			table.insert(found, name)
		end
	end
	return found
end

function Crane.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "TowerCrane", base, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local hookNames = present(model, { "Trolley", "Cable", "Hook" })
	if #hookNames > 0 then
		Motion.Shift(Motion.Group(model, hookNames), reach)
	end
	local jib = Motion.Group(model, present(model, jibParts))
	local hook = Shape.Find(model, "Hook") or jib.Primary

	local beams: { Beam } = {}
	for index = 1, 2 do
		local home = base * CFrame.new(13, 0.05 + (index - 1) * 2.1, 9) * CFrame.Angles(0, math.pi / 2, 0)
		local beamModel = Shape.Spawn(context, "SteelBeam", home, model, beamStandIn)
		beamModel.Name = "SteelBeam" .. index
		local part = Shape.Need(beamModel, "Beam")
		for _, child in beamModel:GetChildren() do
			if
				child:IsA("BasePart")
				and child ~= part
				and child.Name ~= "Root"
				and not child:FindFirstChild("BeamWeld")
			then
				local weld = Instance.new("WeldConstraint")
				weld.Name = "BeamWeld"
				weld.Part0 = part
				weld.Part1 = child
				weld.Parent = child
				child.Massless = true
			end
		end
		table.insert(beams, {
			Model = beamModel,
			Part = part,
			Home = home,
			Offset = home:ToObjectSpace(part.CFrame),
			Falling = false,
			Since = 0,
		})
	end

	local token = 0
	local busy = false
	local count = 0
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local hitAt: { [Instance]: number } = {}
	local control: Controls.Control

	local function stack(beam: Beam)
		beam.Falling = false
		beam.Part.Anchored = true
		beam.Part.CanTouch = false
		beam.Part.AssemblyLinearVelocity = Vector3.zero
		beam.Part.AssemblyAngularVelocity = Vector3.zero
		beam.Model:PivotTo(beam.Home)
		beam.Part.CFrame = beam.Home * beam.Offset
	end

	local function strike(beam: Beam, part: BasePart)
		if not beam.Falling then
			return
		end
		local velocity = beam.Part.AssemblyLinearVelocity
		local speed = velocity.Magnitude
		if speed < 25 then
			return
		end
		local body = Crowd.Npc(part)
		local victim = if body then nil else Crowd.Victim(part)
		local key: Instance = body or (victim and victim.Character) or part
		local now = os.clock()
		if (hitAt[key] or 0) > now then
			return
		end
		hitAt[key] = now + 1
		if body or victim then
			local side = Vector3.new(context.Random:NextNumber(-1, 1), 0, context.Random:NextNumber(-1, 1))
			local fling = velocity * 0.2 + side * 15 + Vector3.yAxis * 10
			local struck = Crowd.Strike(context, part, fling, Body.Crush, 45, "Boulder", operator)
			if struck then
				Crowd.Caption(struck, `Beam #{beam.Model:GetAttribute("Number")} to the head`)
				Crowd.Say(context, struck, "Dizzy")
			end
			Sfx.Play(context, beam.Part, "Hit", "Clang")
		elseif part.Anchored then
			Props.Damage(context, part, Body.Blunt, 80, beam.Part.Position, operator)
		end
	end

	for _, beam in beams do
		beam.Part.Touched:Connect(function(part: BasePart)
			strike(beam, part)
		end)
	end

	local function pickBeam(): Beam
		local chosen = beams[1]
		for _, beam in beams do
			if not beam.Falling and beam.Since <= chosen.Since then
				chosen = beam
			end
		end
		return chosen
	end

	local function aim(): (number, Model?)
		local mast = root.Position
		local best: Model? = nil
		local gap = math.huge
		for _, body in context.Services.NpcService:Each() do
			local torso = Crowd.Torso(body)
			if torso then
				local planar = (torso.Position - mast) * Vector3.new(1, 0, 1)
				local miss = math.abs(planar.Magnitude - (reach + 10))
				if planar.Magnitude > 16 and planar.Magnitude < 48 and miss < gap then
					best, gap = body, miss
				end
			end
		end
		if best then
			local torso = Crowd.Torso(best) :: BasePart
			local offset = root.CFrame:PointToObjectSpace(torso.Position)
			return math.clamp(math.deg(math.atan2(-offset.X, -offset.Z)), -170, 170), best
		end
		return context.Random:NextNumber(-120, 120), nil
	end

	local function drop(run: number, target: Model?)
		if run ~= token then
			return
		end
		local beam = pickBeam()
		stack(beam)
		count += 1
		beam.Model:SetAttribute("Number", count)
		local along = (hook.Position - root.Position) * Vector3.new(1, 0, 1)
		local facing = if along.Magnitude > 1 then along.Unit else root.CFrame.LookVector
		beam.Model:PivotTo(CFrame.lookAlong(hook.Position - Vector3.yAxis * 4.2, facing))
		Crowd.Caption(beam.Model, `Beam #{count}`)
		if target then
			Crowd.Caption(target, "Look up!")
			Crowd.Say(context, target, "Curious")
		end
		Sfx.Play(context, beam.Part, "World", "Ratchet")
		task.delay(0.6, function()
			if run ~= token then
				return
			end
			beam.Falling = true
			beam.Since = os.clock()
			beam.Part.CanTouch = true
			beam.Part.Anchored = false
			pcall(beam.Part.SetNetworkOwner, beam.Part, nil)
			Sfx.Play(context, beam.Part, "Blast", "Whistle")
			Crowd.Seen(context, beam.Part.Position - Vector3.yAxis * 100, "Toy", 60)
			local fell = false
			Jobs.Every(context, "Crane", 0.1, function()
				if run ~= token or not beam.Falling then
					return false
				end
				local vy = beam.Part.AssemblyLinearVelocity.Y
				if vy < -30 then
					fell = true
				elseif fell and vy > -6 then
					local at = beam.Part.Position
					Crowd.Shake(context, at, 0.9)
					Crowd.Fx(context, Wire.Dust, at, Vector3.yAxis, 14)
					Crowd.Fx(context, Wire.Break, at, Vector3.yAxis, 6)
					Sfx.Play(context, beam.Part, "Hit", "Metal")
					Sfx.Play(context, beam.Part, "Hit", "ThudBig")
					Crowd.Seen(context, at, "Crash", 80)
					beam.Part.CanTouch = false
					task.delay(beamLife, function()
						if beam.Falling and os.clock() - beam.Since >= beamLife - 0.1 then
							Crowd.Fx(context, Wire.Dust, beam.Part.Position, Vector3.yAxis, 4)
							stack(beam)
						end
					end)
					return false
				end
				return os.clock() - beam.Since < 6
			end)
		end)
	end

	local function operate(player: Player)
		if busy then
			return
		end
		busy = true
		operator = player
		control.Enable(false)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Crane")
		end
		token += 1
		local run = token
		local angle, target = aim()
		local turn = math.rad(math.abs(angle)) / slewSpeed
		Crowd.Caption(model, "Beam incoming!")
		Sfx.Play(context, root, "World", "EngineStart")
		Sfx.Loop(context, jib.Primary, "World", "Motor", true, 0.7)
		Motion.Swing(jib, angle, slewSpeed)
		task.delay(turn + 0.3, function()
			if run ~= token then
				return
			end
			Sfx.Loop(context, jib.Primary, "World", "Motor", false)
			Sfx.Play(context, jib.Primary, "World", "Brakes")
			drop(run, target)
			task.delay(2.5, function()
				if run ~= token then
					return
				end
				Sfx.Loop(context, jib.Primary, "World", "Motor", true, 0.7)
				Motion.Swing(jib, 0, slewSpeed)
				task.delay(turn + 0.3, function()
					if run ~= token then
						return
					end
					Sfx.Loop(context, jib.Primary, "World", "Motor", false)
					Motion.Park(jib)
					busy = false
					control.Enable(true)
				end)
			end)
		end)
	end

	control = Controls.Add(
		context,
		"Button",
		base * CFrame.new(12, 0, -10),
		"Drop beam",
		"Tower crane",
		0.3,
		operate
	)

	local function reset()
		token += 1
		busy = false
		table.clear(hitAt)
		Sfx.Loop(context, jib.Primary, "World", "Motor", false)
		Motion.Park(jib)
		for _, beam in beams do
			stack(beam)
		end
		control.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Crane
