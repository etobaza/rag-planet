--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Cues = require(script.Parent.Cues)
local Emitters = require(script.Parent.Emitters)
local Marks = require(script.Parent.Marks)
local Stuck = require(script.Parent.Stuck)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Body = Types.Body
type StageLook = { Recipe: string, Cue: string, Count: number }

local Status = {}
local nearDistance = 200
local farDistance = 230
local tick = 0.25
local burnRate = 8
local upward = CFrame.Angles(math.pi / 2, 0, 0)
local burning, frozen, shocked, zombie, scalded = 1, 2, 4, 8, 16
local watched: { [string]: number } =
	{ Burning = burning, Frozen = frozen, Shocked = shocked, Zombie = zombie, Scald = scalded, Poison = 0 }
local stageLooks: { [string]: StageLook } = {
	Quicksand = { Recipe = "Dirt", Cue = Cues.Surfaces.Sand, Count = 8 },
	Honey = { Recipe = "Honey", Cue = Cues.Honey, Count = 6 },
	Lava = { Recipe = "Embers", Cue = Cues.Sizzle, Count = 8 },
	Acid = { Recipe = "Fizz", Cue = Cues.Acid, Count = 10 },
	Water = { Recipe = "Droplets", Cue = Cues.Splash, Count = 6 },
}

local function level(model: Model, name: string): number
	local value = model:GetAttribute(name)
	return if type(value) == "number" then math.max(value, 0) elseif value == true then 60 else 0
end

function Status.New(): Types.Status
	return { Bodies = {}, Clock = 0, Attached = 0, Connections = {} }
end

local function flagsOf(model: Model): number
	local flags = 0
	for name, bit in watched do
		if bit ~= scalded and bit > 0 and model:GetAttribute(name) == true then
			flags += bit
		end
	end
	return if level(model, "Scald") > 0 then flags + scalded else flags
end

local function has(flags: number, bit: number): boolean
	return bit32.band(flags, bit) ~= 0
end

local function release(context: Context, body: Body)
	if #body.Streams > 0 or #body.Stops > 0 then
		context.Status.Attached -= 1
	end
	for _, slot in body.Streams do
		Emitters.Free(context, slot)
	end
	for _, stop in body.Stops do
		stop()
	end
	table.clear(body.Streams)
	table.clear(body.Stops)
end

local function hold(context: Context, body: Body, name: string, part: BasePart?, rate: number?)
	if part then
		table.insert(body.Streams, Emitters.Hold(context, name, part, upward, rate))
	end
end

local function attach(context: Context, body: Body)
	local flags = body.Flags
	local steaming = body.Steam > context.Now or has(flags, scalded)
	local coughing = body.Cough > context.Now
	local cap = if context.Settings.Low then 4 else 8
	if not body.Near or (flags == 0 and not steaming and not coughing) or context.Status.Attached >= cap then
		return
	end
	local torso, head = body.Torso, body.Head
	if has(flags, burning) then
		hold(context, body, "Flames", torso, 14)
		hold(context, body, "Flames", head, 6)
		hold(context, body, "Embers", torso, 4)
		hold(context, body, "Smoke", head, 2.5)
		if torso then
			table.insert(body.Stops, context.Audio:Loop(Cues.Burn, torso, 0.8))
		end
	end
	if has(flags, frozen) then
		hold(context, body, "FrostMist", torso, 3)
	end
	if has(flags, shocked) then
		hold(context, body, "Arc", torso, 10)
		hold(context, body, "Arc", head, 8)
		hold(context, body, "Arc", body.Shin, 8)
		if torso then
			table.insert(body.Stops, context.Audio:Loop(Cues.Shock, torso, 0.7))
		end
	end
	if steaming then
		hold(context, body, "Steam", torso, 6)
		hold(context, body, "Steam", head, 4)
	end
	if coughing then
		hold(context, body, "Fumes", head, 3)
	end
	if #body.Streams > 0 or #body.Stops > 0 then
		context.Status.Attached += 1
	end
end

local function refresh(context: Context, body: Body)
	release(context, body)
	attach(context, body)
end

local function burst(context: Context, body: Body, name: string, count: number)
	local torso = body.Torso
	if torso and body.Near then
		Emitters.Burst(context, name, torso.CFrame, count)
	end
end

local function changed(context: Context, body: Body)
	Marks.Level(context, body.Model, "Poison", level(body.Model, "Poison"))
	Marks.Level(context, body.Model, "Scald", level(body.Model, "Scald"))
	local before, after = body.Flags, flagsOf(body.Model)
	if before == after then
		return
	end
	body.Flags = after
	local model = body.Model
	local torso = body.Torso
	if has(after, frozen) ~= has(before, frozen) then
		local on = has(after, frozen)
		Marks.Ice(context, model, on)
		burst(context, body, "IceBurst", if on then 10 else 6)
		burst(context, body, "Glints", 5)
		if torso then
			context.Audio:Play(if on then Cues.Freeze else Cues.Thaw, torso)
		end
	end
	if has(after, zombie) ~= has(before, zombie) then
		Marks.Level(context, model, "Zombie", if has(after, zombie) then 100 else 0)
	end
	if has(after, burning) and not has(before, burning) then
		burst(context, body, "Embers", 8)
		if torso then
			context.Audio:Play(Cues.Ignite, torso)
		end
	end
	if has(after, shocked) and not has(before, shocked) then
		burst(context, body, "ArcSparks", 10)
		if torso then
			context.Audio:Play(Cues.Zap, torso)
		end
	end
	refresh(context, body)
end

local function strip(context: Context, model: Model)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Dissolved") == true then
			Marks.Apply(context, part, Wire.Clean, Vector3.zero)
			Stuck.Unstick(context, part, nil)
		end
	end
end

local function staged(context: Context, body: Body)
	local model = body.Model
	local stage = level(model, "HazardStage")
	local before = body.Stage
	body.Stage = stage
	if stage <= before then
		return
	end
	local hazard = model:GetAttribute("Hazard")
	if hazard == "Acid" then
		strip(context, model)
	end
	local look = if type(hazard) == "string" then stageLooks[hazard] else nil
	local part = body.Head or body.Torso
	if look and part and (part.Position - context.Eye).Magnitude < nearDistance then
		Emitters.Burst(context, look.Recipe, CFrame.new(part.Position) * upward, look.Count)
		context.Audio:Play(look.Cue, part, 0.7)
	end
end

local looks: { [string]: (context: Context, body: Body) -> () } = {
	Char = function(context: Context, body: Body)
		Marks.Level(context, body.Model, "Char", level(body.Model, "Char"))
	end,
	Acid = function(context: Context, body: Body)
		Marks.Level(context, body.Model, "Acid", level(body.Model, "Acid"))
	end,
	Paint = function(context: Context, body: Body)
		local color = body.Model:GetAttribute("Paint")
		if typeof(color) == "Color3" then
			Marks.Base(context, body.Model, color)
		end
	end,
	HazardStage = staged,
	Restored = function(context: Context, body: Body)
		body.Burn, body.Steam, body.Cough = 0, 0, 0
		release(context, body)
		Marks.Restore(context, body.Model)
		Stuck.Restore(context, body.Model)
	end,
}

local function add(context: Context, model: Instance)
	if not model:IsA("Model") or context.Status.Bodies[model] then
		return
	end
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	local head = model:FindFirstChild("Head")
	local shin = model:FindFirstChild("LeftLowerLeg") or model:FindFirstChild("Left Leg")
	local body: Body = {
		Model = model,
		Streams = {},
		Stops = {},
		Near = false,
		Burn = 0,
		Flags = 0,
		Steam = 0,
		Cough = 0,
		Torso = if torso and torso:IsA("BasePart") then torso else nil,
		Head = if head and head:IsA("BasePart") then head else nil,
		Shin = if shin and shin:IsA("BasePart") then shin else nil,
		Stage = level(model, "HazardStage"),
		Connection = model.AttributeChanged:Connect(function(name: string)
			local current = context.Status.Bodies[model]
			if not current then
				return
			elseif watched[name] then
				changed(context, current)
			elseif looks[name] then
				looks[name](context, current)
			end
		end),
	}
	context.Status.Bodies[model] = body
	changed(context, body)
	looks.Char(context, body)
	looks.Acid(context, body)
end

local function remove(context: Context, model: Instance)
	local bodies = context.Status.Bodies
	local body = bodies[model :: Model]
	if body then
		bodies[model :: Model] = nil
		body.Connection:Disconnect()
		release(context, body)
	end
end

function Status.Watch(context: Context, folder: Instance)
	local connections = context.Status.Connections
	table.insert(
		connections,
		folder.ChildAdded:Connect(function(child)
			add(context, child)
		end)
	)
	table.insert(
		connections,
		folder.ChildRemoved:Connect(function(child)
			remove(context, child)
		end)
	)
	for _, child in folder:GetChildren() do
		add(context, child)
	end
end

function Status.Pulse(context: Context, model: Model, kind: "Steam" | "Cough", seconds: number)
	local body = context.Status.Bodies[model]
	if not body then
		return
	end
	local head = body.Head
	if kind == "Cough" and head and (head.Position - context.Eye).Magnitude < nearDistance then
		local mouth = head.CFrame * CFrame.new(0, -0.15, -0.55)
		Emitters.Burst(context, "Pop", mouth, 3, 0.35)
		Emitters.Burst(context, "Droplets", mouth, 2, 0.4)
	end
	local ends = context.Now + seconds
	local fresh = if kind == "Steam" then body.Steam <= context.Now else body.Cough <= context.Now
	if kind == "Steam" then
		body.Steam = ends
	else
		body.Cough = ends
	end
	if fresh then
		refresh(context, body)
	end
end

local function update(context: Context, body: Body)
	local torso = body.Torso
	if not torso then
		return
	end
	local distance = (torso.Position - context.Eye).Magnitude
	local near = if body.Near then distance < farDistance else distance < nearDistance
	local pulsed = (body.Steam > 0 and body.Steam <= context.Now)
		or (body.Cough > 0 and body.Cough <= context.Now)
	if pulsed then
		body.Steam = if body.Steam <= context.Now then 0 else body.Steam
		body.Cough = if body.Cough <= context.Now then 0 else body.Cough
	end
	if near ~= body.Near or pulsed or (near and #body.Streams == 0 and body.Flags ~= 0) then
		body.Near = near
		refresh(context, body)
	end
	if has(body.Flags, burning) and body.Burn < 100 then
		body.Burn = math.min(100, body.Burn + burnRate * tick)
		Marks.Level(context, body.Model, "Burn", body.Burn)
	end
end

function Status.Step(context: Context, dt: number)
	local state = context.Status
	state.Clock += dt
	if state.Clock < tick then
		return
	end
	state.Clock = 0
	for _, body in state.Bodies do
		update(context, body)
	end
end

function Status.Clear(context: Context)
	local state = context.Status
	for model in state.Bodies do
		remove(context, model)
	end
	for _, connection in state.Connections do
		connection:Disconnect()
	end
	table.clear(state.Connections)
	state.Attached = 0
end

return table.freeze(Status)
