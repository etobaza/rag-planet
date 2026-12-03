--!strict

local Players = game:GetService("Players")
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

export type Victim = {
	Model: Model,
	Torso: BasePart,
	Since: number,
	Stage: number,
	Value: number,
	Timer: number,
	Deep: boolean,
	Data: { [string]: any },
	Prompt: ProximityPrompt?,
	Holds: { Instance },
	Anchored: { BasePart },
}

export type Config = {
	Name: string,
	Box: CFrame,
	Size: Vector3,
	Sensor: BasePart,
	Sound: BasePart,
	Loop: { string }?,
	People: boolean,
	Slow: number?,
	Sink: number?,
	Hurt: number?,
	Keep: boolean?,
	WaterSurface: number?,
	PlayerInside: ((BasePart) -> boolean)?,
	VictimInside: ((BasePart) -> boolean)?,
	Enter: (bed: Bed, victim: Victim, now: number) -> (),
	Step: (bed: Bed, victim: Victim, dt: number, now: number) -> (),
	Leave: ((bed: Bed, victim: Victim) -> ())?,
	Exit: (bed: Bed, victim: Victim) -> Vector3,
}

export type Bed = {
	Context: Types.Context,
	Config: Config,
	Victims: { [Model]: Victim },
	Count: number,
	People: { [Player]: boolean },
	Cool: { [Model]: number },
	Seen: { [Instance]: boolean },
	Job: Types.Job?,
	Empty: number,
	Touch: RBXScriptConnection?,
}

local Bed = {}
local cap = 8
local tick = 0.2
local quiet = 2

local function clearPlayer(bed: Bed, player: Player)
	bed.People[player] = nil
	local character = player.Character
	if character and character:GetAttribute("Hazard") == bed.Config.Name then
		character:SetAttribute("Hazard", nil)
		character:SetAttribute("HazardSlow", nil)
		character:SetAttribute("HazardSink", nil)
		if bed.Config.WaterSurface then
			character:SetAttribute("PlaygroundWaterSurface", nil)
		end
	end
end

local function markPlayer(bed: Bed, player: Player, dt: number)
	local config = bed.Config
	local character = player.Character
	if not character then
		return
	end
	if not bed.People[player] then
		bed.People[player] = true
		character:SetAttribute("Hazard", config.Name)
		character:SetAttribute("HazardSlow", config.Slow or 1)
		character:SetAttribute("HazardSink", config.Sink or 0)
		if config.WaterSurface then
			character:SetAttribute("PlaygroundWaterSurface", config.WaterSurface)
		end
	end
	local hurt = config.Hurt
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if hurt and humanoid and humanoid.Health > 0 then
		humanoid:TakeDamage(hurt * dt)
	end
end

local function grabber(context: Types.Context, model: Model): Player?
	local combat = context.Services.CombatService
	for _, player in Players:GetPlayers() do
		local fighter = combat:Fighter(player)
		if fighter and fighter.Grabbed == model then
			return player
		end
	end
	return nil
end

local function release(bed: Bed, victim: Victim)
	if #victim.Anchored == 0 then
		return
	end
	local owner = grabber(bed.Context, victim.Model)
	for _, part in victim.Anchored do
		if part.Parent then
			part.Anchored = false
			if owner then
				pcall(part.SetNetworkOwner, part, owner)
			end
		end
	end
	table.clear(victim.Anchored)
end

function Bed.Stage(bed: Bed, victim: Victim, stage: number, caption: string?, mood: string?)
	if victim.Stage == stage then
		return
	end
	victim.Stage = stage
	local model = victim.Model
	model:SetAttribute("HazardStage", stage)
	if caption then
		Crowd.Caption(model, caption)
	end
	if mood then
		Crowd.Say(bed.Context, model, mood)
	end
end

function Bed.Free(bed: Bed, victim: Victim, pull: boolean, by: Player?)
	local model = victim.Model
	if bed.Victims[model] ~= victim then
		return
	end
	bed.Victims[model] = nil
	bed.Count -= 1
	bed.Cool[model] = os.clock() + (if pull then 4 else 3)
	if victim.Prompt then
		victim.Prompt:Destroy()
		victim.Prompt = nil
	end
	for _, hold in victim.Holds do
		hold:Destroy()
	end
	table.clear(victim.Holds)
	local leave = bed.Config.Leave
	if leave then
		leave(bed, victim)
	end
	local context = bed.Context
	if pull and model.Parent then
		local exit = bed.Config.Exit(bed, victim)
		local torso = victim.Torso
		local lift = exit + Vector3.new(0, 2.5, 0) - torso.Position
		model:PivotTo(model:GetPivot() + lift)
	end
	release(bed, victim)
	if context.Busy[model] == "Hazard" then
		if model.Parent and model:GetAttribute("Busy") == "Hazard" then
			Crowd.Free(context, model)
		else
			context.Busy[model] = nil
		end
	end
	if model.Parent then
		model:SetAttribute("Hazard", nil)
		model:SetAttribute("HazardStage", nil)
		model:SetAttribute("Thrash", nil)
		if pull then
			Crowd.Caption(model, "Rescued!")
			Crowd.Say(context, model, "Thanks")
			if by then
				context.Stunt(by, "Rescue" .. bed.Config.Name)
			end
		end
	end
end

function Bed.Rescue(bed: Bed, victim: Victim)
	if victim.Prompt then
		return
	end
	victim.Prompt = Shape.Prompt(victim.Torso, "Pull out", "Dummy", 0.4, 16, function(player: Player)
		Bed.Free(bed, victim, true, player)
	end)
end

local function catch(bed: Bed, model: Model, now: number)
	local torso = Crowd.Torso(model)
	local inside = bed.Config.VictimInside
	if not torso or (inside and not inside(torso)) then
		return
	end
	local victim: Victim = {
		Model = model,
		Torso = torso,
		Since = now,
		Stage = 0,
		Value = 0,
		Timer = 0,
		Deep = false,
		Data = {},
		Prompt = nil,
		Holds = {},
		Anchored = {},
	}
	bed.Victims[model] = victim
	bed.Count += 1
	Crowd.Hold(bed.Context, model, "Hazard")
	model:SetAttribute("Hazard", bed.Config.Name)
	model:SetAttribute("HazardStage", 0)
	local npcs = bed.Context.Services.NpcService
	if
		npcs.Stray
		and bed.Config.Name ~= "Water"
		and bed.Config.Name ~= "Ice"
		and model:GetAttribute("Alive") == true
	then
		npcs:Stray(model, 30)
	end
	bed.Config.Enter(bed, victim, now)
end

local function step(bed: Bed, dt: number): boolean
	local context, config = bed.Context, bed.Config
	local now = os.clock()
	local models, people = Crowd.Query(context, config.Box, config.Size, config.People)
	local seen = bed.Seen
	table.clear(seen)
	for _, model in models do
		seen[model] = true
		if not bed.Victims[model] and bed.Count < cap and (bed.Cool[model] or 0) <= now then
			local busy = context.Busy[model]
			if model:GetAttribute("Mode") ~= "Held" and (busy == nil or busy == "Errand") then
				catch(bed, model, now)
			end
		end
	end
	for model, victim in bed.Victims do
		local gone = not model.Parent
			or model:GetAttribute("Mode") == "Held"
			or model:GetAttribute("Busy") == "Strapped"
		if gone or (not seen[model] and not config.Keep) then
			Bed.Free(bed, victim, false)
		else
			if context.Busy[model] == nil then
				Crowd.Hold(context, model, "Hazard")
			end
			config.Step(bed, victim, dt, now)
		end
	end
	if config.People then
		for _, player in people do
			local root = Crowd.Root(player)
			local surface = config.WaterSurface
			local inside = config.PlayerInside
			local onSurface = not surface or (root and root.Position.Y <= surface + 0.5)
			if onSurface and (not inside or (root and inside(root))) then
				seen[player] = true
				markPlayer(bed, player, dt)
			end
		end
		for player in bed.People do
			if not seen[player] then
				clearPlayer(bed, player)
			end
		end
	end
	if bed.Count == 0 and next(bed.People) == nil and next(seen) == nil then
		bed.Empty += dt
		if bed.Empty >= quiet then
			bed.Job = nil
			local loop = config.Loop
			if loop then
				Sfx.Loop(context, config.Sound, loop[1], loop[2], false)
			end
			return false
		end
	else
		bed.Empty = 0
	end
	return true
end

function Bed.Wake(bed: Bed)
	if bed.Job then
		return
	end
	bed.Empty = 0
	local loop = bed.Config.Loop
	if loop then
		Sfx.Loop(bed.Context, bed.Config.Sound, loop[1], loop[2], true)
	end
	bed.Job = Jobs.Every(bed.Context, "Hazard " .. bed.Config.Name, tick, function(dt: number)
		return step(bed, dt)
	end)
end

function Bed.New(context: Types.Context, config: Config): Bed
	local bed: Bed = {
		Context = context,
		Config = config,
		Victims = {},
		Count = 0,
		People = {},
		Cool = setmetatable({}, { __mode = "k" }) :: any,
		Seen = {},
		Job = nil,
		Empty = 0,
		Touch = nil,
	}
	bed.Touch = config.Sensor.Touched:Connect(function(part: BasePart)
		if bed.Job then
			return
		end
		if Crowd.Npc(part) or (config.People and Crowd.Victim(part)) then
			Bed.Wake(bed)
		end
	end)
	return bed
end

function Bed.Reset(bed: Bed)
	for _, victim in bed.Victims do
		Bed.Free(bed, victim, victim.Deep)
	end
	for player in bed.People do
		clearPlayer(bed, player)
	end
	table.clear(bed.Cool)
	Jobs.Stop(bed.Job)
	bed.Job = nil
	local loop = bed.Config.Loop
	if loop then
		Sfx.Loop(bed.Context, bed.Config.Sound, loop[1], loop[2], false)
	end
end

function Bed.Stop(bed: Bed)
	Bed.Reset(bed)
	if bed.Touch then
		bed.Touch:Disconnect()
		bed.Touch = nil
	end
end

function Bed.Body(bed: Bed, victim: Victim): any
	return bed.Context.Services.NpcService:Body(victim.Model)
end

function Bed.Edge(box: CFrame, size: Vector3, from: Vector3, out: number): Vector3
	local offset = box:PointToObjectSpace(from)
	local half = size / 2
	local x, z = offset.X, offset.Z
	if half.X - math.abs(x) < half.Z - math.abs(z) then
		x = (half.X + out) * (if x < 0 then -1 else 1)
	else
		z = (half.Z + out) * (if z < 0 then -1 else 1)
	end
	local point = box:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(point.X, box.Position.Y - half.Y, point.Z)
end

function Bed.Nearest(points: { Vector3 }, from: Vector3): Vector3
	local best, gap = points[1] or from, math.huge
	for _, point in points do
		local distance = (point - from).Magnitude
		if distance < gap then
			best, gap = point, distance
		end
	end
	return best
end

function Bed.Lip(model: Model, outer: Vector2, inner: Vector2, color: Color3)
	if outer.X <= inner.X and outer.Y <= inner.Y then
		return
	end
	local bandX, bandZ = (outer.X - inner.X) / 2, (outer.Y - inner.Y) / 2
	local depth = 3
	local material = Enum.Material.Concrete
	for _, sign in { -1, 1 } do
		if bandZ > 0 then
			Shape.Part(
				model,
				"Lip",
				Vector3.new(outer.X, depth, bandZ),
				CFrame.new(0, -depth / 2, sign * (outer.Y - bandZ) / 2),
				color,
				material
			)
		end
		if bandX > 0 then
			Shape.Part(
				model,
				"Lip",
				Vector3.new(bandX, depth, inner.Y),
				CFrame.new(sign * (outer.X - bandX) / 2, -depth / 2, 0),
				color,
				material
			)
		end
	end
end

function Bed.Frame(
	model: Model,
	name: string,
	w: number,
	d: number,
	height: number,
	thick: number,
	color: Color3,
	material: Enum.Material,
	gap: number?
)
	local function wall(size: Vector3, x: number, z: number)
		Shape.Part(model, name, size, CFrame.new(x, height / 2, z), color, material)
	end
	local inner = w - thick * 2
	wall(Vector3.new(thick, height, d), -(w - thick) / 2, 0)
	wall(Vector3.new(thick, height, d), (w - thick) / 2, 0)
	wall(Vector3.new(inner, height, thick), 0, (d - thick) / 2)
	local open = gap or 0
	if open <= 0 then
		wall(Vector3.new(inner, height, thick), 0, -(d - thick) / 2)
		return
	end
	local piece = (inner - open) / 2
	wall(Vector3.new(piece, height, thick), -(open + piece) / 2, -(d - thick) / 2)
	wall(Vector3.new(piece, height, thick), (open + piece) / 2, -(d - thick) / 2)
end

function Bed.Over(model: Model, w: number, d: number, from: number, to: number): (CFrame, Vector3)
	return Shape.Root(model).CFrame * CFrame.new(0, (from + to) / 2, 0), Vector3.new(w, to - from, d)
end

function Bed.Truss(model: Model, offset: CFrame, height: number)
	local truss = Instance.new("TrussPart")
	truss.Name = "Climb"
	truss.Size = Vector3.new(2, height, 2)
	truss.CFrame = Shape.Root(model).CFrame * offset
	truss.Anchored = true
	truss.Transparency = 1
	truss.CanTouch = false
	truss.CastShadow = false
	truss.Parent = model
end

return Bed
