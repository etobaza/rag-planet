--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Cannon = {}

local fuse = 1.4
local reload = 2.85
local recoil = 2.2
local elevation = math.rad(38)
local fallbackRange = 300
local colors = Shape.Colors

type Load = { Model: Model?, Player: Player?, Release: () -> () }

local function standIn(model: Model)
	local root = Shape.Root(model).CFrame
	local direction = Vector3.new(0, math.sin(elevation), -math.cos(elevation))
	local breech = Vector3.new(0, 5.5, 4)
	local function along(distance: number): CFrame
		return CFrame.lookAlong(breech + direction * distance, direction)
	end
	local sideways = CFrame.Angles(0, math.pi / 2, 0)
	Shape.Part(
		model,
		"Carriage",
		Vector3.new(7, 3, 12),
		CFrame.new(0, 2.5, 1),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	for _, x in { -4.4, 4.4 } do
		Shape.Cylinder(model, "Wheels", 1, 5.4, CFrame.new(x, 2.7, 2), colors.Dark, Enum.Material.Metal)
	end
	local barrel =
		Shape.Cylinder(model, "Barrel", 14, 3.4, along(7) * sideways, colors.Dark, Enum.Material.Metal, false)
	local bands = Shape.Cylinder(
		model,
		"Bands",
		0.8,
		4,
		along(12.5) * sideways,
		colors.Yellow,
		Enum.Material.Metal,
		false
	)
	Shape.Moving(barrel, "Slide", direction, -recoil, root * along(0))
	Shape.Moving(bands, "Slide", direction, -recoil, root * along(0))
	Shape.Marker(model, "Muzzle", along(14.5))
	Shape.Marker(model, "Load", along(9))
	Shape.Marker(model, "Control", CFrame.new(7.5, 0, 6))
end

local function target(context: Types.Context): Vector3?
	for _, area in context.Areas do
		if area.Kind == "Water" and string.sub(area.Name, 1, 8) == "DeepPool" then
			return area.CFrame.Position + Vector3.new(0, area.Size.Y / 2, 0)
		end
	end
	return nil
end

local function aim(context: Types.Context, muzzle: CFrame): Vector3
	local gravity = workspace.Gravity
	local look = muzzle.LookVector
	local angle = math.asin(math.clamp(look.Y, -1, 1))
	local heading = (look * Vector3.new(1, 0, 1)).Unit
	local speed = math.sqrt(gravity * fallbackRange / math.sin(2 * angle))
	local goal = target(context)
	if goal then
		local offset = goal - muzzle.Position
		local planar = offset * Vector3.new(1, 0, 1)
		local range = planar.Magnitude
		local denominator = 2 * math.cos(angle) ^ 2 * (range * math.tan(angle) - offset.Y)
		if range > 20 and denominator > 0 and planar.Unit:Dot(heading) > 0.8 then
			local exact = math.sqrt(gravity * range * range / denominator)
			if exact > 40 and exact < 280 then
				speed, heading = exact, planar.Unit
			end
		end
	end
	return heading * speed * math.cos(angle) + Vector3.yAxis * speed * math.sin(angle)
end

function Cannon.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "Cannon", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local names = { "Barrel" }
	if Shape.Find(model, "Bands") then
		table.insert(names, "Bands")
	end
	local barrel = Motion.Group(model, names)
	local barrelPart = barrel.Primary
	local root = Shape.Root(model)
	local token = 0
	local state: string = "Ready"
	local loaded: Load? = nil
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local climb: ProximityPrompt

	local function ready()
		state = "Ready"
		control.Enable(true)
		climb.Enabled = true
	end

	local function fire(run: number)
		if run ~= token or not loaded then
			return
		end
		local load = loaded
		loaded = nil
		state = "Reload"
		local muzzle = Shape.At(model, "Muzzle")
		local velocity = aim(context, muzzle)
		load.Release()
		Motion.Slide(barrel, -recoil, recoil / 0.06)
		task.delay(0.06, function()
			if run == token then
				Motion.Slide(barrel, 0, recoil / 0.7)
			end
		end)
		task.delay(0.8, function()
			if run == token then
				Motion.Park(barrel)
			end
		end)
		Crowd.Fx(context, Wire.Blast, muzzle.Position, muzzle.LookVector, 6)
		Crowd.Fx(context, Wire.Smoke, muzzle.Position, muzzle.LookVector, 16)
		Crowd.Shake(context, muzzle.Position, 0.8)
		Sfx.Play(context, root, "Blast", "Cannon")
		Crowd.Seen(context, muzzle.Position, "Blast", 90)
		local body = load.Model
		local player = load.Player
		if body and body.Parent then
			local torso = Crowd.Torso(body)
			if torso then
				body:PivotTo(muzzle * torso.CFrame:ToObjectSpace(body:GetPivot()))
			end
			Crowd.Launch(context, body, velocity, operator, "Cannon", true)
			Crowd.Caption(body, "Fired from a cannon!")
			Crowd.Say(context, body, "Flying")
		elseif player and player.Character then
			player.Character:PivotTo(muzzle)
			Crowd.Knock(context, player, velocity, "Blast")
		end
		task.delay(reload, function()
			if run == token then
				ready()
			end
		end)
	end

	local function arm(load: Load)
		loaded = load
		state = "Loaded"
		control.Enable(false)
		climb.Enabled = false
		Sfx.Play(context, root, "World", "Fuse")
		Crowd.Caption(model, "Fuse lit!")
		Crowd.Fx(context, Wire.Spark, Shape.At(model, "Load").Position, Vector3.yAxis, 3)
		local run = token
		task.delay(fuse, function()
			fire(run)
		end)
	end

	local function board(dummy: Model)
		if state ~= "Ready" and state ~= "Fetching" then
			return
		end
		local seat = Shape.At(model, "Load") * CFrame.Angles(-math.pi / 2, 0, 0)
		local offset: CFrame = barrelPart.CFrame:ToObjectSpace(seat)
		local release = Crowd.Strap(context, dummy, barrelPart, offset, true)
		Crowd.Caption(dummy, "Loaded into the cannon")
		Crowd.Say(context, dummy, "Scared")
		arm({ Model = dummy, Player = nil, Release = release })
	end

	local function stunt(player: Player)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Cannon")
		end
	end

	local function request(player: Player)
		if state ~= "Ready" then
			return
		end
		operator = player
		stunt(player)
		state = "Fetching"
		control.Enable(false)
		local run = token
		Crowd.Fetch(context, {
			At = Shape.At(model, "Load"),
			Walk = (Shape.Place(context, zone) * CFrame.new(0, 0, 11)).Position,
			Near = 9,
			Owner = model,
			Board = board,
			Fail = function()
				if run == token and (state :: string) == "Fetching" then
					ready()
				end
			end,
		})
	end

	local function enter(player: Player)
		local character = player.Character
		local rootPart = Crowd.Root(player)
		if state ~= "Ready" or not character or not rootPart then
			return
		end
		operator = player
		stunt(player)
		character:PivotTo(Shape.At(model, "Load"))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = barrelPart
		weld.Part1 = rootPart
		weld.Parent = rootPart
		arm({
			Model = nil,
			Player = player,
			Release = function()
				weld:Destroy()
				pcall(rootPart.SetNetworkOwner, rootPart, player)
			end,
		})
	end

	local function reset()
		token += 1
		if loaded then
			loaded.Release()
			loaded = nil
		end
		Motion.Park(barrel)
		ready()
	end

	control =
		Controls.Add(context, "Button", Shape.At(model, "Control"), "Fire a dummy", "Cannon", 0.3, request)
	local loadMarker = Shape.Attachment(model, "Load") or root
	climb = Shape.Prompt(loadMarker, "Climb in", "Cannon", 0.3, 10, enter)

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Cannon
