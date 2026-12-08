--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Spot = { Model: Model?, Arrived: boolean, Connection: RBXScriptConnection? }
type Chain = { Count: number, By: Player? }

local IceCream = {}

local cooldown = 60
local serveSeconds = 3
local lureRange = 200
local spillSeconds = 30
local tipDamage = 40
local colors = Shape.Colors
local pink = Color3.fromRGB(240, 160, 200)

local function truckStandIn(model: Model)
	Shape.Part(
		model,
		"Body",
		Vector3.new(7.6, 6.8, 16.8),
		CFrame.new(0, 6.4, -0.4),
		colors.White,
		Enum.Material.SmoothPlastic
	)
	Shape.Part(
		model,
		"Wheels",
		Vector3.new(7.7, 2.8, 13.4),
		CFrame.new(0, 1.4, -0.3),
		colors.Rubber,
		Enum.Material.SmoothPlastic
	)
	Shape.Part(
		model,
		"Trim",
		Vector3.new(7.8, 1, 12.4),
		CFrame.new(0, 4.4, 2),
		pink,
		Enum.Material.SmoothPlastic,
		false
	)
	Shape.Part(
		model,
		"Glass",
		Vector3.new(6.8, 1.6, 0.2),
		CFrame.new(0, 7.6, -8.85),
		colors.Glass,
		Enum.Material.SmoothPlastic,
		false
	).Transparency =
		0.4
	Shape.Part(
		model,
		"Counter",
		Vector3.new(0.9, 0.3, 6),
		CFrame.new(4.05, 5.05, 2),
		colors.Steel,
		Enum.Material.Metal,
		false
	)
	Shape.Cylinder(
		model,
		"Cone",
		2.8,
		2,
		CFrame.new(0, 11.2, 4) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Wood,
		Enum.Material.SmoothPlastic,
		false
	)
	Shape.Ball(model, "Scoop", 2.8, CFrame.new(0, 13.2, 4), pink, Enum.Material.SmoothPlastic, false)
	Shape.Marker(model, "Serve", CFrame.new(5.2, 0, 2))
	for index = 1, 10 do
		Shape.Marker(model, "Queue" .. index, CFrame.new(6.5 + (index - 1) * 2.4, 0, 2))
	end
end

local function railStandIn(model: Model)
	Shape.Part(
		model,
		"Post",
		Vector3.new(0.8, 3.4, 0.8),
		CFrame.new(-4, 1.7, 0),
		colors.Steel,
		Enum.Material.Metal
	)
	Shape.Part(
		model,
		"Belt",
		Vector3.new(7.9, 0.4, 0.08),
		CFrame.new(0.1, 2.9, 0),
		colors.Red,
		Enum.Material.Fabric
	)
	Shape.Marker(model, "Start", CFrame.new(-4, 0, 0))
	Shape.Marker(model, "End", CFrame.new(4, 0, 0))
end

function IceCream.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local home = place * CFrame.new(0, 0, 14) * CFrame.Angles(0, math.pi / 2, 0)
	local truck = Shape.Spawn(context, "IceCreamTruck", home, context.Root, truckStandIn)
	truck.Name = zone.Name
	local root = Shape.Root(truck)
	for _, side in { -1.8, 1.8 } do
		for index = 0, 2 do
			Shape.Spawn(
				context,
				"QueueRail",
				home * CFrame.new(10.5 + index * 8.75, 0, 2 + side),
				context.Root,
				railStandIn
			).Name = zone.Name
				.. "Rail"
		end
	end
	local serve = Shape.At(truck, "Serve")
	local slots = Shape.Numbered(truck, "Queue")
	local npcs = context.Services.NpcService
	local token = 0
	local ready = true
	local tipped = false
	local ringer: Player? = nil
	local spots: { Spot } = {}
	local job: Types.Job? = nil
	local patch: Part? = nil
	local slipJob: Types.Job? = nil
	local slipped: { [Instance]: number } = {}
	local connections: { RBXScriptConnection } = {}
	local used: { [string]: boolean } = {}
	local prompt: ProximityPrompt
	for index = 1, #slots do
		spots[index] = { Model = nil, Arrived = false, Connection = nil }
	end

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function facing(index: number): CFrame
		local at = slots[index].Position
		return CFrame.lookAt(at + Vector3.new(0, 3, 0), Vector3.new(serve.X, at.Y + 3, serve.Z))
	end

	local function vacate(index: number)
		local spot = spots[index]
		if spot.Connection then
			spot.Connection:Disconnect()
		end
		if spot.Model then
			Crowd.Free(context, spot.Model)
		end
		spot.Model, spot.Arrived, spot.Connection = nil, false, nil
	end

	local function disperse(mood: string?)
		for index, spot in spots do
			local dummy = spot.Model
			vacate(index)
			if dummy and mood then
				Crowd.Say(context, dummy, mood)
			end
		end
		Jobs.Stop(job)
		job = nil
	end

	local domino: (index: number, from: Vector3, current: number, chain: Chain) -> ()

	local function watchFall(index: number, current: number)
		local spot = spots[index]
		local dummy = spot.Model
		if not dummy then
			return
		end
		spot.Connection = dummy:GetAttributeChangedSignal("Mode"):Connect(function()
			local mode = dummy:GetAttribute("Mode")
			if spots[index].Model ~= dummy or (mode ~= "Down" and mode ~= "Held" and mode ~= "Dead") then
				return
			end
			local by = dummy:GetAttribute("HitBy")
			local torso = Crowd.Torso(dummy)
			domino(index, if torso then torso.Position else slots[index].Position, current, {
				Count = 0,
				By = if type(by) == "number" and by > 0 then Players:GetPlayerByUserId(by) else nil,
			})
		end)
	end

	local function requeue(list: { Model }, current: number)
		task.delay(7, function()
			if current ~= token or tipped then
				return
			end
			for _, dummy in list do
				if dummy.Parent and Crowd.Calm(context, dummy) then
					for index, spot in spots do
						if not spot.Model then
							spot.Model = dummy
							local target = slots[index].Position
							Crowd.Say(context, dummy, "QueueAngry")
							Crowd.Summon(context, dummy, {
								Target = target,
								IsCurrent = function()
									return spots[index].Model == dummy and current == token
								end,
								Arrive = function(ok: boolean)
									if not ok or spots[index].Model ~= dummy or current ~= token then
										if spots[index].Model == dummy then
											spots[index].Model = nil
										end
										return
									end
									Crowd.Hold(context, dummy, "Queue")
									dummy:PivotTo(facing(index))
									spots[index].Arrived = true
									watchFall(index, current)
								end,
							})
							break
						end
					end
				end
			end
		end)
	end

	domino = function(index: number, from: Vector3, current: number, chain: Chain)
		local spot = spots[index]
		local dummy = spot.Model
		if not dummy then
			return
		end
		vacate(index)
		chain.Count += 1
		Crowd.Say(context, dummy, "Scared")
		for _, near in { index - 1, index + 1 } do
			local neighbour = spots[near]
			local other = neighbour and neighbour.Model
			if other and neighbour.Arrived then
				task.delay(0.2, function()
					if current ~= token or spots[near].Model ~= other then
						return
					end
					local torso = Crowd.Torso(other)
					if not torso then
						return
					end
					local push = (torso.Position - from) * Vector3.new(1, 0, 1)
					local direction = if push.Magnitude > 0.1 then push.Unit else Vector3.xAxis
					domino(near, torso.Position, current, chain)
					Crowd.Launch(context, other, direction * 16 + Vector3.new(0, 4, 0), chain.By, "Queue")
				end)
			end
		end
		task.delay(1, function()
			if current == token and chain.Count >= 5 then
				Crowd.Caption(truck, `{chain.Count} in a row!`)
				stunt(chain.By, "Dominoes")
			end
		end)
		requeue({ dummy }, current)
	end

	local function advance(current: number)
		for index = 2, #spots do
			local spot = spots[index]
			local dummy = spot.Model
			if dummy and spot.Arrived and not spots[index - 1].Model then
				if spot.Connection then
					spot.Connection:Disconnect()
				end
				spots[index - 1].Model, spots[index - 1].Arrived = dummy, true
				spot.Model, spot.Arrived, spot.Connection = nil, false, nil
				dummy:PivotTo(facing(index - 1))
				watchFall(index - 1, current)
			end
		end
	end

	local function serveNext(current: number): boolean
		if current ~= token or tipped then
			return false
		end
		local first = spots[1]
		local dummy = first.Model
		if dummy and first.Arrived then
			vacate(1)
			npcs:Emote(dummy, "HoldItem", 4)
			Sfx.Play(context, root, "UI", "Purchase")
			if context.Random:NextNumber() < 0.6 then
				Crowd.Caption(dummy, "Brain freeze!")
				Crowd.Say(context, dummy, "Cold")
			else
				Crowd.Say(context, dummy, "Thanks")
			end
		end
		advance(current)
		for _, spot in spots do
			if spot.Model then
				return true
			end
		end
		job = nil
		return false
	end

	local function ring(player: Player)
		if not ready or tipped then
			return
		end
		ready = false
		token += 1
		local current = token
		ringer = player
		prompt.Enabled = false
		stunt(player, "IceCream")
		Sfx.Play(context, root, "World", "Jingle")
		Sfx.Play(context, root, "World", "Bell")
		Crowd.Caption(truck, "♪ Ice cream! ♪")
		Crowd.Seen(context, serve.Position, "Toy", lureRange)
		local center = serve.Position
		local candidates: { Model } = {}
		for _, dummy in npcs:Each() do
			local part = dummy.PrimaryPart
			if part and Crowd.Calm(context, dummy) and (part.Position - center).Magnitude < lureRange then
				table.insert(candidates, dummy)
			end
		end
		table.sort(candidates, function(a: Model, b: Model)
			return ((a.PrimaryPart :: BasePart).Position - center).Magnitude
				< ((b.PrimaryPart :: BasePart).Position - center).Magnitude
		end)
		for index = 1, math.min(#candidates, #slots) do
			local dummy = candidates[index]
			if not spots[index].Model then
				spots[index].Model = dummy
				Crowd.Say(context, dummy, "Wow")
				Crowd.Summon(context, dummy, {
					Target = slots[index].Position,
					IsCurrent = function()
						return spots[index].Model == dummy and current == token
					end,
					Arrive = function(ok: boolean)
						if not ok or spots[index].Model ~= dummy or current ~= token then
							if spots[index].Model == dummy then
								spots[index].Model = nil
							end
							return
						end
						Crowd.Hold(context, dummy, "Queue")
						dummy:PivotTo(facing(index))
						spots[index].Arrived = true
						Crowd.Say(context, dummy, "Queue")
						watchFall(index, current)
					end,
				})
			end
		end
		if not job then
			job = Jobs.Every(context, "IceCream", serveSeconds, function()
				return serveNext(current)
			end)
		end
		task.delay(cooldown, function()
			if current == token then
				ready = true
				prompt.Enabled = not tipped
			end
		end)
	end

	local function clearSpill()
		Jobs.Stop(slipJob)
		slipJob = nil
		if patch then
			patch:Destroy()
			patch = nil
		end
		table.clear(slipped)
	end

	local function upright()
		tipped = false
		truck:PivotTo(home)
		clearSpill()
		prompt.Enabled = ready
	end

	local function slip(): boolean
		local current = patch
		if not current then
			return false
		end
		local now = os.clock()
		local models, players =
			Crowd.Query(context, current.CFrame * CFrame.new(0, 3, 0), Vector3.new(12, 6, 10), true)
		for index, dummy in models do
			local torso = Crowd.Torso(dummy)
			if index <= 8 and torso and now - (slipped[dummy] or 0) > 4 and context.Busy[dummy] == nil then
				local planar = torso.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				if planar.Magnitude > 2 then
					slipped[dummy] = now
					Crowd.Launch(context, dummy, planar.Unit * 10 + Vector3.new(0, 22, 0), ringer, "Slip")
					Crowd.Caption(dummy, "Whoa!")
					Crowd.Say(context, dummy, "Trip")
					Sfx.Play(context, torso, "Gadget", "Slip")
				end
			end
		end
		for _, player in players do
			local body = Crowd.Root(player)
			if body and now - (slipped[player] or 0) > 3 then
				local planar = body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				if planar.Magnitude > 4 then
					slipped[player] = now
					Crowd.Knock(context, player, planar.Unit * 20 + Vector3.new(0, 8, 0), "Toy")
				end
			end
		end
		return true
	end

	local function tip(by: Player?)
		if tipped then
			return
		end
		tipped = true
		local current = token
		prompt.Enabled = false
		disperse("OhNo")
		truck:PivotTo(home * CFrame.new(-3, 3.5, 0) * CFrame.Angles(0, 0, math.rad(80)))
		Crowd.Shake(context, home.Position, 0.35)
		Crowd.Fx(context, Wire.Dust, home.Position, Vector3.yAxis, 8)
		Sfx.Play(context, root, "Hit", "Crash")
		Crowd.Caption(truck, "Sprinkles everywhere!")
		Crowd.Seen(context, home.Position, "Crash", 60)
		stunt(by, "IceCreamTip")
		local spill = Instance.new("Part")
		spill.Name = "Spill"
		spill.Size = Vector3.new(10, 0.2, 8)
		spill.CFrame = home * CFrame.new(9, 0.1, 0)
		spill.Anchored = true
		spill.CanTouch = false
		spill.CanQuery = false
		spill.CastShadow = false
		spill.Color = pink
		spill.Material = Enum.Material.SmoothPlastic
		spill.CustomPhysicalProperties = PhysicalProperties.new(1, 0.05, 0, 100, 1)
		spill.Parent = truck
		patch = spill
		slipJob = Jobs.Every(context, "IceCreamSpill", 0.5, slip)
		task.delay(spillSeconds, function()
			if current == token and tipped then
				upright()
			end
		end)
	end

	local function watch(target: Instance, name: string)
		local last = 1000
		target:SetAttribute(name, last)
		table.insert(
			connections,
			target:GetAttributeChangedSignal(name):Connect(function()
				local value = target:GetAttribute(name)
				if type(value) ~= "number" or value == last then
					return
				end
				target:SetAttribute(name, 1000)
				if last - value >= tipDamage then
					local by = target:GetAttribute("HitBy")
					tip(if type(by) == "number" then Players:GetPlayerByUserId(by) else nil)
				end
			end)
		)
	end
	watch(truck, "Health")
	local body = Shape.Find(truck, "Body")
	if body and body.Anchored and body.CanQuery then
		watch(body, "Breakable")
	end
	local marker = Shape.Attachment(truck, "Serve") or root
	prompt = Shape.Prompt(marker, "Ring the jingle", "Ice-cream truck", 0, 14, ring)

	local function reset()
		token += 1
		disperse(nil)
		ready = true
		upright()
	end

	local function stop()
		reset()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end

	return { Name = zone.Name, Model = truck, Reset = reset, Stop = stop }
end

return IceCream
