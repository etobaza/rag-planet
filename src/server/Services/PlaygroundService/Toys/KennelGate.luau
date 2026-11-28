--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local KennelGate = {}

export type Gate = { Open: () -> (), Stop: () -> () }

local travelTime = 0.42
local openTime = 4
local range = 12

function KennelGate.Build(context: Types.Context, house: Model, passage: CFrame): Gate?
	local leaf = Shape.Find(house, "Gate")
	local hinge = Shape.Attachment(house, "GateHinge")
	if not leaf or not hinge then
		return nil
	end
	local root = Shape.Root(house)
	local group = Motion.Group(house, { "Gate" })
	local neutral = root.CFrame:ToObjectSpace(hinge.WorldCFrame)
	local axis = hinge.WorldCFrame:VectorToObjectSpace(group.Axis)
	local swing = leaf:GetAttribute("Range") :: number? or 95
	local weld = Instance.new("Weld")
	weld.Name = "KennelGateJoint"
	weld.C0 = neutral
	weld.C1 = leaf.CFrame:ToObjectSpace(hinge.WorldCFrame)
	weld.Part0, weld.Part1 = root, leaf
	weld.Parent = leaf
	local colliders = {}
	for _, part in group.Parts do
		part.Anchored = false
		if part.CanCollide then
			table.insert(colliders, part)
		end
	end
	local function collide(on: boolean)
		for _, part in colliders do
			part.CanCollide = on
		end
	end

	local gate = GlideRig.Joint(weld, axis, true)
	local function move(angle: number)
		GlideRig.Play(gate, { Glide.Ease("SineInOut", travelTime, GlideRig.Value(gate), angle) })
	end
	local marker = Shape.Attachment(house, "GateControl")
		or Shape.Marker(house, "GateControl", root.CFrame:ToObjectSpace(passage))
	local state = "Closed"
	local deadline = 0
	local token = 0
	local prompt: ProximityPrompt
	local open: () -> ()

	local function occupied(): boolean
		local animals = context.Services.AnimalService
		if animals and animals:KennelGateNeeded() then
			return true
		end
		local sweep = passage * CFrame.new(0, 2.8, -5)
		local dummies, people = Crowd.Query(context, sweep, Vector3.new(14, 6, 14), true)
		return #dummies > 0 or #people > 0
	end

	local function tryClose(current: number)
		if current ~= token or state ~= "Open" then
			return
		end
		local remaining = deadline - os.clock()
		if remaining > 0 or occupied() then
			task.delay(math.max(remaining, 0.65), tryClose, current)
			return
		end
		state = "Closing"
		collide(false)
		Sfx.Play(context, leaf, "World", "GateCreak")
		move(0)
		task.delay(travelTime / 2, function()
			if current == token and occupied() then
				open()
			end
		end)
		task.delay(travelTime, function()
			if current ~= token then
				return
			end
			if occupied() then
				open()
				return
			end
			GlideRig.Apply(gate, 0)
			collide(true)
			state = "Closed"
			prompt.Enabled = true
		end)
	end

	open = function()
		deadline = os.clock() + openTime
		if state == "Open" then
			return
		end
		token += 1
		local current = token
		state = "Open"
		prompt.Enabled = false
		collide(false)
		Sfx.Play(context, leaf, "World", "GateCreak")
		move(swing)
		task.delay(travelTime, function()
			if token == current then
				GlideRig.Apply(gate, swing)
				collide(true)
				tryClose(current)
			end
		end)
	end

	prompt = Shape.Prompt(marker, "Open gate", "Kennel", 0.2, range, function(player: Player)
		local walker = Crowd.Root(player)
		if
			state == "Closed"
			and walker
			and player:GetAttribute("Walking") == true
			and (walker.Position - marker.WorldPosition).Magnitude <= range + 1
		then
			open()
		end
	end)
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY

	return {
		Open = open,
		Stop = function()
			token += 1
			GlideRig.Play(gate, { Glide.Hold(0, GlideRig.Value(gate)) })
			prompt.Enabled = false
		end,
	}
end

return KennelGate
