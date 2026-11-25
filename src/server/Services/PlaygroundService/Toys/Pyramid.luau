--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Member = {
	Model: Model,
	Slot: number,
	Level: number,
	Release: () -> (),
	Connections: { RBXScriptConnection },
}

local Pyramid = {}

local levels = { 1, 1, 1, 2, 2, 3 }
local poses = { "HandsUp", "Wave", "Cheer" }
local recruitRange = 90
local formSeconds = 30
local colors = Shape.Colors

local function standIn(model: Model)
	local stage = Shape.Part(
		model,
		"Stage",
		Vector3.new(30, 2.4, 18),
		CFrame.new(0, 1.2, 0),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Surfaces.Apply(stage, "Wood")
	Shape.Part(
		model,
		"Skirt",
		Vector3.new(30.6, 1.6, 18.6),
		CFrame.new(0, 0.9, 0),
		colors.Red,
		Enum.Material.Fabric,
		false
	)
	Shape.Part(
		model,
		"Steps",
		Vector3.new(6, 1.2, 3.1),
		CFrame.new(0, 0.6, -10.6),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Shape.Part(
		model,
		"BellPost",
		Vector3.new(0.6, 7, 0.6),
		CFrame.new(12.9, 5.8, -7.5),
		colors.Dark,
		Enum.Material.Metal
	)
	local bell =
		Shape.Ball(model, "Bell", 1.8, CFrame.new(12, 8.3, -7.5), colors.Yellow, Enum.Material.Metal, false)
	Shape.Moving(bell, "Hinge", Vector3.xAxis, 25, Shape.Root(model).CFrame * CFrame.new(12, 9.2, -7.5))
	Shape.Marker(model, "Bell", CFrame.new(12, 7.6, -7.5))
	local slots = {
		Vector3.new(-2.6, 2.4, 0),
		Vector3.new(0, 2.4, 0),
		Vector3.new(2.6, 2.4, 0),
		Vector3.new(-1.3, 5.8, 0),
		Vector3.new(1.3, 5.8, 0),
		Vector3.new(0, 9.2, 0),
	}
	for index, at in slots do
		Shape.Marker(model, "Slot" .. index, CFrame.new(at) * CFrame.Angles(0, math.pi, 0))
	end
end

function Pyramid.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "PyramidStage", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local stage = Shape.Need(model, "Stage")
	local bell = Motion.Group(model, { "Bell" })
	local slots = Shape.Numbered(model, "Slot")
	local steps = (Shape.Root(model).CFrame * CFrame.new(0, 0, -13)).Position
	local npcs = context.Services.NpcService
	local token = 0
	local state: string = "Idle"
	local members: { [number]: Member } = {}
	local walking: { [Model]: boolean } = {}
	local used: { [string]: boolean } = {}
	local prompt: ProximityPrompt

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function ring()
		Sfx.Play(context, root, "Event", "Bell")
		Motion.Swing(bell, 25, 12)
		task.delay(0.2, function()
			Motion.Swing(bell, -25, 12)
		end)
		task.delay(0.45, function()
			Motion.Park(bell)
		end)
	end

	local function drop(member: Member)
		for _, connection in member.Connections do
			connection:Disconnect()
		end
		table.clear(member.Connections)
		member.Release()
	end

	local function count(): number
		local total = 0
		for _ in members do
			total += 1
		end
		return total
	end

	local function finish(current: number)
		task.delay(6, function()
			if current ~= token then
				return
			end
			for slot, member in members do
				drop(member)
				members[slot] = nil
			end
			table.clear(walking)
			state = "Idle"
			prompt.Enabled = true
		end)
	end

	local function topple(hit: Member, by: Player?)
		if state ~= "Formed" and state ~= "Forming" then
			return
		end
		state = "Falling"
		local current = token
		local fallen = 0
		local function fall(member: Member, delay: number)
			fallen += 1
			task.delay(delay, function()
				if current ~= token or not member.Model.Parent then
					return
				end
				drop(member)
				members[member.Slot] = nil
				local push =
					Vector3.new(context.Random:NextNumber(-8, 8), 6, context.Random:NextNumber(-8, 8))
				Crowd.Launch(context, member.Model, push, by, "Pyramid")
				Crowd.Say(context, member.Model, if member.Level >= 3 then "Scream" else "Scared")
				if member.Level >= 3 then
					Crowd.Caption(member.Model, "😁 ... 😨")
				end
				Crowd.Fx(context, Wire.Dust, member.Model:GetPivot().Position, Vector3.yAxis, 2)
			end)
		end
		fall(hit, 0)
		for _, member in members do
			if member ~= hit and member.Level > hit.Level then
				fall(member, (member.Level - hit.Level) * 0.15)
			end
		end
		Sfx.Play(context, root, "Hit", "Crash")
		Crowd.Shake(context, stage.Position, 0.25)
		Crowd.Seen(context, stage.Position, "Toy", 70)
		task.delay(0.6, function()
			if current ~= token then
				return
			end
			Crowd.Caption(model, if fallen >= 4 then "Toppled with one throw!" else "Wobble... collapse!")
			if fallen >= 4 then
				stunt(by, "PyramidTopple")
			end
			for _, member in members do
				Crowd.Say(context, member.Model, "OhNo")
			end
		end)
		finish(current)
	end

	local function guard(member: Member)
		local dummy = member.Model
		local function hit(by: Player?)
			if members[member.Slot] == member then
				topple(member, by)
			end
		end
		table.insert(
			member.Connections,
			dummy:GetAttributeChangedSignal("Mode"):Connect(function()
				local mode = dummy:GetAttribute("Mode")
				if mode == "Down" or mode == "Held" or mode == "Dead" then
					hit(nil)
				end
			end)
		)
		table.insert(
			member.Connections,
			dummy:GetAttributeChangedSignal("HitPower"):Connect(function()
				local by = dummy:GetAttribute("HitBy")
				hit(if type(by) == "number" and by > 0 then Players:GetPlayerByUserId(by) else nil)
			end)
		)
		local torso = Crowd.Torso(dummy)
		if torso then
			table.insert(
				member.Connections,
				torso.Touched:Connect(function(other: BasePart)
					if other.Anchored or other.AssemblyLinearVelocity.Magnitude < 20 then
						return
					end
					local owner = Crowd.Npc(other)
					for _, each in members do
						if each.Model == owner then
							return
						end
					end
					local by = other:GetNetworkOwner()
					hit(if by then by else Crowd.Victim(other))
				end)
			)
		end
	end

	local function form(current: number)
		if current ~= token or state ~= "Forming" or count() < 3 then
			return
		end
		state = "Formed"
		ring()
		Crowd.Caption(model, "Ta-da!")
		Crowd.Seen(context, stage.Position, "Toy", 80)
		for _, member in members do
			Crowd.Say(context, member.Model, "Cheer")
		end
	end

	local function climb(dummy: Model, current: number)
		walking[dummy] = nil
		if current ~= token or state ~= "Forming" or not dummy.Parent then
			return
		end
		local slot: number? = nil
		for index = 1, #slots do
			if not members[index] then
				slot = index
				break
			end
		end
		if not slot then
			return
		end
		local level = levels[slot] or 1
		local release = Crowd.Strap(
			context,
			dummy,
			stage,
			stage.CFrame:ToObjectSpace(slots[slot] * CFrame.new(0, 3.6, 0)),
			false
		)
		Crowd.Hold(context, dummy, "Pyramid")
		local member = { Model = dummy, Slot = slot, Level = level, Release = release, Connections = {} }
		members[slot] = member
		guard(member)
		npcs:Emote(dummy, poses[level] or "Cheer", 60)
		Crowd.Fx(context, Wire.Pop, slots[slot].Position + Vector3.new(0, 3, 0), Vector3.yAxis, 1)
		if count() >= #slots then
			form(current)
		end
	end

	local function recruit(player: Player)
		if state ~= "Idle" then
			return
		end
		token += 1
		local current = token
		state = "Forming"
		prompt.Enabled = false
		stunt(player, "Pyramid")
		ring()
		Crowd.Caption(model, "Pyramid time!")
		Crowd.Seen(context, stage.Position, "Toy", recruitRange)
		local center = stage.Position
		local candidates: { Model } = {}
		for _, dummy in npcs:Each() do
			local part = dummy.PrimaryPart
			if part and Crowd.Calm(context, dummy) and (part.Position - center).Magnitude < recruitRange then
				table.insert(candidates, dummy)
			end
		end
		table.sort(candidates, function(a: Model, b: Model)
			return ((a.PrimaryPart :: BasePart).Position - center).Magnitude
				< ((b.PrimaryPart :: BasePart).Position - center).Magnitude
		end)
		for _ = #candidates + 1, #slots do
			local angle = context.Random:NextNumber(0, math.pi * 2)
			local made = npcs:Spawn(steps + Vector3.new(math.cos(angle) * 26, 0, math.sin(angle) * 26), nil)
			if made then
				table.insert(candidates, made)
			end
		end
		for index = 1, math.min(#candidates, #slots) do
			local dummy = candidates[index]
			walking[dummy] = true
			Crowd.Say(context, dummy, "Cheer")
			Crowd.Send(context, dummy, steps, function(ok: boolean)
				if ok then
					climb(dummy, current)
				else
					walking[dummy] = nil
				end
			end)
		end
		task.delay(formSeconds, function()
			if current ~= token or (state :: string) ~= "Forming" then
				return
			end
			if count() >= 3 then
				form(current)
			else
				Crowd.Caption(model, "Not enough volunteers.")
				for slot, member in members do
					drop(member)
					members[slot] = nil
				end
				state = "Idle"
				prompt.Enabled = true
			end
		end)
	end

	local marker = Shape.Attachment(model, "Bell") or root
	prompt = Shape.Prompt(marker, "Ring for a pyramid", "Pyramid stage", 0.3, 14, recruit)

	local function reset()
		token += 1
		for slot, member in members do
			drop(member)
			members[slot] = nil
		end
		for dummy in walking do
			Crowd.Free(context, dummy)
		end
		table.clear(walking)
		Motion.Park(bell)
		state = "Idle"
		prompt.Enabled = true
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Pyramid
