--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local FightRing = {}

local gatherSeconds = 25
local roundSeconds = 120
local downSeconds = 6
local celebrateSeconds = 4
local cheerSeconds = 9
local maxWatchers = 10
local maxFighters = 4
local reach = 4.5
local colors = Shape.Colors
local metal = Enum.Material.Metal

type Fighter = {
	Model: Model,
	Corner: CFrame,
	Points: number,
	Combo: number,
	Next: number,
	DownSince: number?,
	Out: boolean,
}

local function standIn(model: Model)
	Shape.Part(
		model,
		"Apron",
		Vector3.new(30, 4, 30),
		CFrame.new(0, 2, 0),
		colors.Dark,
		Enum.Material.Concrete
	)
	local canvas = Shape.Part(
		model,
		"Canvas",
		Vector3.new(28, 0.2, 28),
		CFrame.new(0, 4.1, 0),
		colors.Blue,
		Enum.Material.Fabric
	)
	Surfaces.Apply(canvas, "Rubber")
	for _, x in { -14, 14 } do
		for _, z in { -14, 14 } do
			Shape.Part(model, "Posts", Vector3.new(1, 4.4, 1), CFrame.new(x, 6.2, z), colors.Steel, metal)
			Shape.Part(
				model,
				"Pads",
				Vector3.new(1.4, 2.4, 1.4),
				CFrame.new(x, 6.6, z),
				colors.Red,
				Enum.Material.Fabric,
				false
			)
		end
	end
	for _, y in { 5.6, 7.4 } do
		for _, z in { -14, 14 } do
			Shape.Part(
				model,
				"Ropes",
				Vector3.new(28, 0.25, 0.25),
				CFrame.new(0, y, z),
				colors.White,
				Enum.Material.Fabric
			)
		end
		for _, x in { -14, 14 } do
			Shape.Part(
				model,
				"Ropes",
				Vector3.new(0.25, 0.25, 28),
				CFrame.new(x, y, 0),
				colors.White,
				Enum.Material.Fabric
			)
		end
	end
	Shape.Wedge(
		model,
		"Steps",
		Vector3.new(6, 4, 4),
		CFrame.new(0, 2, -17),
		colors.Concrete,
		Enum.Material.Concrete
	)
	Shape.Part(model, "BellPost", Vector3.new(0.6, 8, 0.6), CFrame.new(16.5, 4, -16.5), colors.Dark, metal)
	local bell = Shape.Cylinder(
		model,
		"Bell",
		1.2,
		1.8,
		CFrame.new(16.5, 7.2, -16.5) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Yellow,
		metal,
		false
	)
	Shape.Moving(bell, "Hinge", Vector3.xAxis, 25, Shape.Root(model).CFrame * CFrame.new(16.5, 8, -16.5))
	Shape.Marker(model, "Center", CFrame.new(0, 4.2, 0))
	for index, corner in
		{
			Vector3.new(-11, 4.2, -11),
			Vector3.new(11, 4.2, 11),
			Vector3.new(11, 4.2, -11),
			Vector3.new(-11, 4.2, 11),
		}
	do
		Shape.Marker(model, "Corner" .. index, CFrame.lookAt(corner, Vector3.new(0, 4.2, 0)))
	end
	Shape.Marker(model, "Bell", CFrame.new(16.5, 7.2, -16.5))
	for index, spot in
		{ Vector3.new(-19, 0, 0), Vector3.new(19, 0, 0), Vector3.new(0, 0, 19), Vector3.new(-12, 0, -19) }
	do
		Shape.Marker(model, "Spawn" .. index, CFrame.lookAt(spot, Vector3.zero))
	end
end

local function nameOf(model: Model): string
	local name = model:GetAttribute("Name")
	if type(name) == "string" and name ~= "" then
		return name
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.DisplayName ~= "" then
		return humanoid.DisplayName
	end
	return model.Name
end

local function standing(model: Model): boolean
	local mode = model:GetAttribute("Mode")
	return mode ~= "Down" and mode ~= "Dead" and mode ~= "Held" and model:GetAttribute("Alive") == true
end

function FightRing.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "FightRing", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local bell = Motion.Group(model, { "Bell" })
	local center = Shape.At(model, "Center")
	local corners = Shape.Numbered(model, "Corner")
	local spawns = Shape.Numbered(model, "Spawn")
	local token = 0
	local phase: string = "Ready"
	local fighters: { Fighter } = {}
	local watchers: { Model } = {}
	local job: Types.Job? = nil
	local used: { [number]: boolean } = {}
	local npcs = context.Services.NpcService
	local driven = npcs.Brawl ~= nil
	local paired = 0
	local prompt: ProximityPrompt
	local ringside: { CFrame } = {}
	for index = 0, 7 do
		local angle = index * math.pi / 4
		local at = center.Position + Vector3.new(math.cos(angle) * 22, -4.2, math.sin(angle) * 22)
		table.insert(ringside, CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z)))
	end
	Shape.Area(context, zone.Name, "Ring", center, Vector3.new(28, 12, 28), false)

	local function ring()
		Sfx.Play(context, root, "World", "Bell")
		Motion.Swing(bell, 25, 10)
		local current = token
		task.delay(0.2, function()
			if current == token then
				Motion.Swing(bell, -20, 10)
			end
		end)
		task.delay(0.45, function()
			if current == token then
				Motion.Park(bell)
			end
		end)
	end

	local function release()
		for _, fighter in fighters do
			if fighter.Model.Parent then
				Crowd.Free(context, fighter.Model)
			end
		end
		table.clear(fighters)
		table.clear(watchers)
		Jobs.Stop(job)
		job = nil
	end

	local function inside(body: Model): boolean
		local torso = Crowd.Torso(body)
		if not torso then
			return false
		end
		local offset = center:PointToObjectSpace(torso.Position)
		return math.abs(offset.X) < 15.5 and math.abs(offset.Z) < 15.5 and offset.Y > -3
	end

	local function finish(winner: Fighter?)
		phase = "Celebrate"
		ring()
		if winner and winner.Model.Parent then
			Crowd.Caption(model, `{nameOf(winner.Model)} wins!`)
			Crowd.Caption(winner.Model, "Champion!")
			Crowd.Say(context, winner.Model, "Victory")
			local torso = Crowd.Torso(winner.Model)
			if torso then
				Crowd.Fx(context, Wire.Confetti, torso.Position + Vector3.new(0, 4, 0), Vector3.yAxis, 12)
			end
			local humanoid = winner.Model:FindFirstChildOfClass("Humanoid")
			local current = token
			for beat = 0, 2 do
				task.delay(beat * 1.2, function()
					if humanoid and current == token and standing(winner.Model) then
						humanoid.Jump = true
					end
				end)
			end
		else
			Crowd.Caption(model, "It's a draw!")
		end
		for _, fighter in fighters do
			if fighter ~= winner and fighter.Model.Parent and fighter.Model:GetAttribute("Awake") == true then
				Crowd.Say(context, fighter.Model, "Defeat")
			end
		end
		for _, watcher in watchers do
			if watcher.Parent then
				Crowd.Say(context, watcher, "Cheer")
			end
		end
		Crowd.Seen(context, center.Position, "Cheer", 90)
		local current = token
		task.delay(celebrateSeconds, function()
			if current == token then
				release()
				phase = "Ready"
				prompt.Enabled = true
			end
		end)
	end

	local function punch(attacker: Fighter, target: Fighter, now: number)
		attacker.Next = now + 0.8 + context.Random:NextNumber(0, 0.3)
		local body = target.Model
		local head = body:FindFirstChild("Head")
		local torso = Crowd.Torso(body)
		local part = if head
				and head:IsA("BasePart")
				and context.Random:NextNumber() < 0.35
			then head
			else torso
		local from = Crowd.Torso(attacker.Model)
		if not part or not from then
			return
		end
		local direction = ((part.Position - from.Position) * Vector3.new(1, 0, 1)).Unit
		attacker.Points += 1
		attacker.Combo += 1
		Crowd.Hurt(context, body, part, Body.Blunt, context.Random:NextNumber(5, 10), Vector3.zero)
		Crowd.Fx(context, Wire.Thud, part.Position, -direction, 14)
		Sfx.Play(context, part, "Hit", "Punch")
		if attacker.Combo >= 3 then
			attacker.Combo = 0
			Crowd.Launch(context, body, direction * 26 + Vector3.yAxis * 12, nil, "Fight")
			Crowd.Shake(context, part.Position, 0.15)
			Crowd.Caption(body, "Knocked down!")
			Crowd.Say(context, body, "Hurt")
		elseif context.Random:NextNumber() < 0.3 then
			Crowd.Say(context, attacker.Model, "Fight")
		end
	end

	local function brawl(current: number, started: number): boolean?
		if current ~= token or phase ~= "Fight" then
			return false
		end
		local now = os.clock()
		local active: { Fighter } = {}
		for _, fighter in fighters do
			local body = fighter.Model
			if fighter.Out then
				continue
			end
			if not body.Parent or body:GetAttribute("Alive") ~= true or not inside(body) then
				fighter.Out = true
				if body.Parent then
					Crowd.Free(context, body)
					Crowd.Caption(
						body,
						if body:GetAttribute("Alive") == true then "Out of the ring!" else "K.O.!"
					)
				end
				continue
			end
			if standing(body) then
				fighter.DownSince = nil
			else
				fighter.DownSince = fighter.DownSince or now
				if now - (fighter.DownSince :: number) >= downSeconds then
					fighter.Out = true
					Crowd.Free(context, body)
					Crowd.Caption(body, "Down for the count!")
					continue
				end
			end
			table.insert(active, fighter)
		end
		if #active <= 1 or now - started >= roundSeconds then
			local winner: Fighter? = nil
			for _, fighter in active do
				if not winner or fighter.Points > (winner :: Fighter).Points then
					winner = fighter
				end
			end
			finish(winner)
			return false
		end
		if driven then
			if now - paired >= 4 then
				paired = now
				for index = 1, #active, 2 do
					local first, second = active[index], active[index + 1] or active[1]
					if first ~= second then
						npcs:Brawl(first.Model, second.Model)
					end
				end
			end
			for _, fighter in active do
				local body = npcs:Body(fighter.Model)
				fighter.Points = if body then body.Blood else 0
			end
		end
		for _, fighter in active do
			if driven or fighter.DownSince then
				continue
			end
			local torso = Crowd.Torso(fighter.Model)
			local humanoid = fighter.Model:FindFirstChildOfClass("Humanoid")
			local target: Fighter? = nil
			local gap = math.huge
			for _, other in active do
				local otherTorso = Crowd.Torso(other.Model)
				if other ~= fighter and torso and otherTorso then
					local distance = (otherTorso.Position - torso.Position).Magnitude
					if distance < gap then
						target, gap = other, distance
					end
				end
			end
			if target and humanoid and torso then
				local targetTorso = Crowd.Torso(target.Model)
				if targetTorso then
					humanoid.WalkSpeed = 12
					humanoid:MoveTo(targetTorso.Position)
					if gap <= reach and now >= fighter.Next then
						punch(fighter, target, now)
					end
				end
			end
		end
		if math.floor((now - started) / cheerSeconds) ~= math.floor((now - started - 0.4) / cheerSeconds) then
			for _ = 1, math.min(3, #watchers) do
				local watcher = watchers[context.Random:NextInteger(1, #watchers)]
				if watcher.Parent then
					Crowd.Say(context, watcher, "Cheer")
				end
			end
		end
		return true
	end

	local function begin(current: number)
		if current ~= token or phase ~= "Gather" then
			return
		end
		for index, fighter in fighters do
			local body = fighter.Model
			if body.Parent and not inside(body) then
				local torso = Crowd.Torso(body)
				Crowd.Fx(context, Wire.Pop, fighter.Corner.Position, Vector3.yAxis, 1)
				if torso then
					body:PivotTo(
						fighter.Corner
							* CFrame.new(0, 3, 0)
							* torso.CFrame:ToObjectSpace(body:GetPivot()).Rotation
					)
				end
			end
			if driven then
				Crowd.Free(context, body)
			else
				Crowd.Hold(context, body, "Fight")
			end
			fighter.Next = os.clock() + 1 + index * 0.2
		end
		paired = 0
		phase = "Fight"
		ring()
		Crowd.Caption(model, "FIGHT!")
		Crowd.Seen(context, center.Position, "Fight", 100)
		local started = os.clock()
		job = Jobs.Every(context, "FightRing", 0.4, function()
			return brawl(current, started)
		end)
	end

	local function gatherWatchers()
		local spots: { CFrame } = table.clone(context.Spots.Ring or {})
		for _, spot in ringside do
			table.insert(spots, spot)
		end
		local taken: { [number]: boolean } = {}
		for _, body in context.Services.NpcService:Each() do
			if #watchers >= maxWatchers then
				break
			end
			local torso = Crowd.Torso(body)
			if torso and Crowd.Calm(context, body) and (torso.Position - center.Position).Magnitude < 90 then
				local best, gap = nil, math.huge
				for index, spot in spots do
					local distance = (spot.Position - torso.Position).Magnitude
					if not taken[index] and distance < gap then
						best, gap = index, distance
					end
				end
				if best then
					taken[best] = true
					table.insert(watchers, body)
					Crowd.Send(context, body, spots[best].Position, function() end)
				end
			end
		end
	end

	local function recruit(): { Model }
		local chosen: { Model } = {}
		local models = Crowd.Query(context, center * CFrame.new(0, 3, 0), Vector3.new(28, 8, 28))
		for _, body in models do
			if #chosen < maxFighters and standing(body) and context.Busy[body] == nil then
				table.insert(chosen, body)
			end
		end
		if #chosen >= 2 then
			return chosen
		end
		local candidates: { { Model: Model, Distance: number } } = {}
		for _, body in context.Services.NpcService:Each() do
			local torso = Crowd.Torso(body)
			if torso and Crowd.Calm(context, body) and not table.find(chosen, body) then
				local distance = (torso.Position - center.Position).Magnitude
				if distance < 120 then
					table.insert(candidates, { Model = body, Distance = distance })
				end
			end
		end
		table.sort(candidates, function(a, b)
			return a.Distance < b.Distance
		end)
		for _, candidate in candidates do
			if #chosen >= 2 then
				break
			end
			table.insert(chosen, candidate.Model)
		end
		local index = 1
		while #chosen < 2 and index <= #spawns do
			local made = context.Services.NpcService:Spawn(spawns[index].Position, nil)
			if made then
				table.insert(chosen, made)
			end
			index += 1
		end
		return chosen
	end

	local function start(player: Player)
		if phase ~= "Ready" then
			Crowd.Caption(model, "Round in progress!")
			return
		end
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "FightRing")
		end
		local chosen = recruit()
		if #chosen < 2 then
			Crowd.Caption(model, "Need two fighters!")
			return
		end
		token += 1
		local current = token
		phase = "Gather"
		prompt.Enabled = false
		ring()
		Crowd.Caption(model, "Fighters, to your corners!")
		local waiting = #chosen
		for index, body in chosen do
			local corner = corners[(index - 1) % #corners + 1] or center
			local fighter: Fighter = {
				Model = body,
				Corner = corner,
				Points = 0,
				Combo = 0,
				Next = 0,
				DownSince = nil,
				Out = false,
			}
			table.insert(fighters, fighter)
			Crowd.Say(context, body, "Fight")
			if inside(body) then
				waiting -= 1
				Crowd.Hold(context, body, "Fight")
			else
				Crowd.Send(context, body, corner.Position, function()
					waiting -= 1
					if current == token then
						Crowd.Hold(context, body, "Fight")
						if waiting <= 0 then
							begin(current)
						end
					end
				end)
			end
		end
		gatherWatchers()
		if waiting <= 0 then
			task.delay(1, function()
				begin(current)
			end)
		end
		task.delay(gatherSeconds, function()
			begin(current)
		end)
	end

	prompt =
		Shape.Prompt(Shape.Attachment(model, "Bell") or root, "Ring the bell", "Fight ring", 0.3, 14, start)

	local function reset()
		token += 1
		release()
		Motion.Park(bell)
		phase = "Ready"
		prompt.Enabled = true
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return FightRing
