--!strict

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Motion = require(script.Parent.Motion)
local Shape = require(script.Parent.Shape)
local Sfx = require(script.Parent.Sfx)
local Types = require(script.Parent.Types)

export type Control = {
	Model: Model,
	Prompt: ProximityPrompt,
	Press: () -> (),
	Enable: (on: boolean) -> (),
}

local Controls = {}
local colors = Shape.Colors

local feel = {
	Button = { StrokeTime = 0.085, Dwell = 0.075, ReturnTime = 0.16, Strike = "Press", Release = "Lever" },
	Lever = { StrokeTime = 0.14, Dwell = 0.17, ReturnTime = 0.23, Strike = "Lever", Release = "Press" },
}

local function button(model: Model)
	Shape.Cylinder(
		model,
		"Post",
		3.6,
		1.6,
		CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Dark
	)
	Shape.Part(model, "Stripe", Vector3.new(1.7, 0.4, 1.7), CFrame.new(0, 3, 0), colors.Yellow, nil, false)
	Shape.Cylinder(
		model,
		"Bezel",
		0.33,
		1.72,
		CFrame.new(0, 3.68, 0) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Dark,
		nil,
		false
	)
	local cap = Shape.Cylinder(
		model,
		"Cap",
		0.7,
		1.5,
		CFrame.new(0, 4.1, 0) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Red,
		nil,
		false
	)
	Shape.Moving(cap, "Slide", Vector3.new(0, -1, 0), 0.35, CFrame.new(cap.Position))
	Shape.Marker(model, "Button", CFrame.new(0, 4.3, 0))
	Shape.Marker(model, "Top", CFrame.new(0, 4.5, 0))
end

local function lever(model: Model)
	Shape.Part(model, "Box", Vector3.new(3, 2.4, 2), CFrame.new(0, 1.2, 0), colors.Dark)
	local handle =
		Shape.Part(model, "Lever", Vector3.new(0.4, 3, 0.4), CFrame.new(0, 3.6, 0), colors.Red, nil, false)
	Shape.Moving(handle, "Hinge", Vector3.xAxis, 40, Shape.Root(model).CFrame * CFrame.new(0, 2.4, 0))
	Shape.Marker(model, "Lever", CFrame.new(0, 4.2, 0))
end

function Controls.Add(
	context: Types.Context,
	kind: "Button" | "Lever",
	at: CFrame,
	action: string,
	object: string,
	hold: number,
	triggered: (player: Player) -> ()
): Control
	local isButton = kind == "Button"
	local name = if isButton then "ButtonPost" else "LeverPost"
	local model = Shape.Spawn(context, name, at, context.Root, if isButton then button else lever)
	local moving = Shape.Need(model, if isButton then "Cap" else "Lever")
	local names = { moving.Name }
	if not isButton and Shape.Find(model, "Knob") then
		table.insert(names, "Knob")
	end
	local group = Motion.Group(model, names)
	local travel = moving:GetAttribute("Range") :: number
	local root = Shape.Root(model)
	local axis = group.Pivot:VectorToObjectSpace(group.Axis)
	local rest = root.CFrame:ToObjectSpace(group.Pivot)
	local stroke = if isButton
		then CFrame.new(axis * travel)
		else CFrame.fromAxisAngle(axis, math.rad(travel))
	local joint = Instance.new("Weld")
	joint.Name = "ControlJoint"
	joint.C0 = rest
	joint.C1 = moving.CFrame:ToObjectSpace(group.Pivot)
	joint.Part0 = root
	joint.Part1 = moving
	joint.Parent = moving
	for _, part in group.Parts do
		part.Anchored = false
	end
	local marker = Shape.Attachment(model, kind) or root
	local profile = feel[kind]
	local pressTween = TweenService:Create(
		joint,
		TweenInfo.new(
			profile.StrokeTime,
			if isButton then Enum.EasingStyle.Quad else Enum.EasingStyle.Sine,
			Enum.EasingDirection.In
		),
		{ C0 = rest * stroke }
	)
	local returnTween = TweenService:Create(
		joint,
		TweenInfo.new(profile.ReturnTime, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out),
		{ C0 = rest }
	)
	local busy = false
	local enabled = true
	local function press(player: Player?)
		if busy or not model.Parent then
			return
		end
		busy = true
		pressTween:Play()
		task.spawn(function()
			task.wait(profile.StrokeTime)
			if not model.Parent then
				return
			end
			joint.C0 = rest * stroke
			Sfx.Play(
				context,
				marker,
				"UI",
				profile.Strike,
				if isButton then 0.63 else 0.7,
				if isButton then 1.08 else 0.91
			)
			if player and player.Parent == Players and enabled then
				task.spawn(triggered, player)
			end
			task.wait(profile.Dwell)
			if not model.Parent then
				return
			end
			returnTween:Play()
			task.wait(profile.ReturnTime)
			if not model.Parent then
				return
			end
			joint.C0 = rest
			Sfx.Play(
				context,
				marker,
				"UI",
				profile.Release,
				if isButton then 0.15 else 0.22,
				if isButton then 1.33 else 0.81
			)
			busy = false
		end)
	end
	local prompt = Shape.Prompt(marker, action, object, hold, 12, function(player: Player)
		if enabled then
			press(player)
		end
	end)
	return {
		Model = model,
		Prompt = prompt,
		Press = press,
		Enable = function(on: boolean)
			enabled = on
			prompt.Enabled = on
		end,
	}
end

return Controls
