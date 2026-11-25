--!strict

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
	local name = if kind == "Button" then "ButtonPost" else "LeverPost"
	local model = Shape.Spawn(context, name, at, context.Root, if kind == "Button" then button else lever)
	local moving = Shape.Find(model, if kind == "Button" then "Cap" else "Lever")
	local group = if moving then Motion.Group(model, { moving.Name }) else nil
	local marker = Shape.Attachment(model, kind) or Shape.Root(model)
	local busy = false
	local function press()
		if busy then
			return
		end
		busy = true
		if group then
			if kind == "Button" then
				Motion.Shift(group, 0.35)
			else
				Motion.Turn(group, 40)
			end
		end
		Sfx.Play(context, Shape.Root(model), "UI", if kind == "Button" then "Press" else "Lever")
		task.delay(if kind == "Button" then 0.25 else 1.2, function()
			busy = false
			if group and model.Parent then
				Motion.Park(group)
			end
		end)
	end
	local prompt = Shape.Prompt(marker, action, object, hold, 12, function(player: Player)
		press()
		triggered(player)
	end)
	return {
		Model = model,
		Prompt = prompt,
		Press = press,
		Enable = function(on: boolean)
			prompt.Enabled = on
		end,
	}
end

return Controls
