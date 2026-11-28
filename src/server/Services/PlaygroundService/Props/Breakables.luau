--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Types = require(script.Parent.Parent.Types)
local Rubble = require(script.Parent.Parent.Parent.Parent.Utils.Rubble)
local Materials = require(script.Parent.Materials)
local Pieces = require(script.Parent.Pieces)
local PropTypes = require(script.Parent.Types)
local Trees = require(script.Parent.Trees)

type State = PropTypes.State
type Piece = PropTypes.Piece
type Breakable = PropTypes.Breakable

local Breakables = {}

local kinds = Materials.Kinds
local regrowSeconds = 120
local regrowRange = 60
local burnRate = 5
local igniteHeat = 15
local thawSeconds = 10
local charColor = Color3.fromRGB(38, 32, 28)
local frostColor = Color3.fromRGB(176, 220, 244)
local acidColor = Color3.fromRGB(196, 214, 120)
local hardMaterials = { Wood = true, Brick = true, Concrete = true, Stone = true }
local carveKinds = { [kinds.Bullet] = true, [kinds.Sharp] = true }
local leafy = { Leaves = true }

local function playerFrom(value: any): Player?
	return if type(value) == "number" then Players:GetPlayerByUserId(value) else nil
end

local function total(breakable: Breakable): number
	local sum = 0
	for _, piece in breakable.Pieces do
		if not piece.Broken and not piece.Loose then
			sum += piece.Health
		end
	end
	return sum
end

local function sync(breakable: Breakable)
	breakable.Health = math.round(total(breakable))
	if breakable.Model.Parent then
		breakable.Model:SetAttribute("Health", breakable.Health)
	end
end

local function syncPiece(piece: Piece)
	for _, hit in piece.Hits do
		hit:SetAttribute("Breakable", if piece.Broken or piece.Loose then nil else piece.Health)
	end
end

local function regrow(state: State)
	if state.RegrowJob then
		return
	end
	state.RegrowJob = Jobs.Every(state.Context, "Props Regrow", 15, function()
		local now = os.clock()
		local pending = false
		for _, breakable in state.Breakables do
			local brokenAt = breakable.BrokenAt
			if brokenAt then
				pending = true
				if now - brokenAt >= regrowSeconds then
					local at = breakable.Model:GetPivot().Position
					local near = false
					for _, player in Players:GetPlayers() do
						local root = Crowd.Root(player)
						if root and (root.Position - at).Magnitude < regrowRange then
							near = true
							break
						end
					end
					if not near then
						Breakables.Rebuild(state, breakable)
					end
				end
			end
		end
		if not pending then
			state.RegrowJob = nil
		end
		return pending
	end)
end

local function smoke(state: State)
	if state.SmokeJob then
		return
	end
	state.SmokeJob = Jobs.Every(state.Context, "Props Smoke", 2.5, function()
		local any = false
		for _, breakable in state.Breakables do
			if breakable.Smoking or breakable.Wrecked then
				any = true
				local at = breakable.Model:GetPivot().Position + Vector3.new(0, 4, 0)
				Crowd.Fx(state.Context, Wire.Smoke, at, Vector3.yAxis, if breakable.Wrecked then 12 else 5)
				if breakable.Wrecked then
					Crowd.Fx(state.Context, Wire.Fire, at, Vector3.yAxis, 3)
				end
			end
		end
		if not any then
			state.SmokeJob = nil
		end
		return any
	end)
end

local function bury(state: State, piece: Piece, by: Player?)
	local context = state.Context
	local space = piece.Owner.Model:GetPivot()
	local center = space:PointToWorldSpace((piece.Low + piece.High) / 2)
	local size = (piece.High - piece.Low) + Vector3.new(2, 4, 2)
	local frame = space.Rotation + center
	local models, players = Crowd.Query(context, frame, size, true)
	for index, model in models do
		if index > 8 then
			break
		end
		Crowd.Hurt(context, model, nil, kinds.Crush, 32, Vector3.zero, by)
		context.Services.NpcService:Ragdoll(model)
		Crowd.Caption(model, "Buried under the rubble!")
		Crowd.Say(context, model, "Hurt")
	end
	for _, player in players do
		Crowd.Knock(context, player, Vector3.new(0, -14, 0), "Crate")
	end
	Crowd.Shake(context, center, 0.4)
	Crowd.Fx(context, Wire.Dust, center, Vector3.yAxis, 30)
end

local function launch(piece: Piece, velocity: Vector3, spin: Vector3)
	Pieces.Hide(piece.Parts)
	Rubble.Send(piece.Owner.Model, piece.Indices, velocity, spin, 0)
end

local function drop(piece: Piece)
	if piece.Broken or piece.Loose then
		return
	end
	piece.Loose = true
	syncPiece(piece)
	launch(piece, Vector3.new(0, -2, 0), Vector3.zero)
end

local function unsupport(state: State, piece: Piece, by: Player?)
	local height: number? = nil
	local queue = { piece }
	local index = 1
	while index <= #queue do
		local current = queue[index]
		index += 1
		for _, above in current.Above do
			if not above.Broken and not above.Loose and not Pieces.Supported(above) then
				drop(above)
				if (above.High - above.Low).Magnitude > 12 then
					height = math.min(height or math.huge, math.max(above.Low.Y, 0))
				end
				table.insert(queue, above)
			end
		end
	end
	if height then
		local breakable = piece.Owner
		local token = breakable.Token
		task.delay(math.sqrt(2 * height / workspace.Gravity) + 0.1, function()
			if breakable.Token == token then
				bury(state, piece, by)
			end
		end)
	end
end

local function wreck(state: State, breakable: Breakable, center: Vector3, by: Player?)
	if breakable.Wrecked then
		return
	end
	breakable.Wrecked = true
	breakable.Model:SetAttribute("Wrecked", true)
	for _, piece in breakable.Pieces do
		if piece.Core then
			Pieces.Tint(piece.Parts, charColor, 0.75)
		elseif not piece.Broken and not piece.Loose then
			Breakables.Break(state, piece, center, by)
		end
	end
	local context = state.Context
	Crowd.Fx(context, Wire.Blast, center, Vector3.yAxis, 8)
	Crowd.Fx(context, Wire.Fire, center, Vector3.yAxis, 6)
	Crowd.Shake(context, center, 0.3)
	Crowd.Caption(breakable.Model, "Wrecked!")
	Crowd.Seen(context, center, "Blast", 70, nil)
	smoke(state)
end

local function status(state: State)
	if state.StatusJob then
		return
	end
	local beat = 0
	state.StatusJob = Jobs.Every(state.Context, "Props Status", 0.5, function(dt: number)
		local now = os.clock()
		beat += 1
		local list = state.Status
		local index = 1
		while index <= #list do
			local piece = list[index]
			local active = false
			if piece.Broken or piece.Loose then
				piece.Burning = false
			end
			if piece.Burning and leafy[piece.Material] then
				piece.Heat -= 2 * dt
				piece.Burning = piece.Heat > 0
				active = piece.Burning
				if beat % 2 == 0 then
					Crowd.Fx(state.Context, Wire.Fire, piece.Main.Position, Vector3.yAxis, 3)
				end
			elseif piece.Burning then
				active = true
				for _, other in piece.Near do
					if not other.Burning and not other.Broken and Materials.Get(other.Material).Burns then
						other.Heat += burnRate * dt
						if other.Heat >= igniteHeat then
							other.Burning = true
							table.insert(list, other)
						end
					end
				end
				Pieces.Tint(piece.Parts, charColor, math.clamp(1 - piece.Health / piece.Max, 0.25, 0.9))
				if beat % 2 == 0 then
					Crowd.Fx(state.Context, Wire.Fire, piece.Main.Position, Vector3.yAxis, 2)
				end
				Breakables.Damage(state, piece, nil, burnRate * dt, nil, nil)
			end
			if piece.Acid > now and not piece.Broken then
				active = true
				Pieces.Tint(piece.Parts, acidColor, 0.5)
				Breakables.Damage(state, piece, nil, 3 * dt, nil, nil)
			end
			if piece.Frozen > 0 then
				if piece.Frozen > now then
					active = true
				else
					piece.Frozen = 0
					if not piece.Broken and not piece.Loose and not piece.Burning then
						Pieces.Tint(piece.Parts, frostColor, 0)
					end
				end
			end
			if active then
				index += 1
			else
				list[index] = list[#list]
				list[#list] = nil
			end
		end
		if #list == 0 then
			state.StatusJob = nil
			return false
		end
		return true
	end)
end

local function watch(state: State, piece: Piece)
	if not table.find(state.Status, piece) then
		table.insert(state.Status, piece)
	end
	status(state)
end

local function effects(state: State, piece: Piece, kind: number?, amount: number, point: Vector3?)
	local now = os.clock()
	local material = Materials.Get(piece.Material)
	if kind == kinds.Fire and material.Burns then
		piece.Heat += amount
		if piece.Heat >= igniteHeat and not piece.Burning then
			piece.Burning = true
			watch(state, piece)
		end
	elseif kind == kinds.Water or kind == kinds.Drown then
		piece.Burning, piece.Heat = false, 0
	elseif kind == kinds.Cold and amount > 4 then
		piece.Frozen = now + thawSeconds
		Pieces.Tint(piece.Parts, frostColor, 0.55)
		watch(state, piece)
	elseif kind == kinds.Acid then
		piece.Acid = now + 6
		watch(state, piece)
	end
	if
		kind
		and carveKinds[kind]
		and hardMaterials[piece.Material]
		and piece.Carves < 8
		and state.Carves < 30
		and Materials.Take(state.Carve, now, 1) > 0
	then
		piece.Carves += 1
		state.Carves += 1
		local at = point or piece.Main.Position
		Crowd.Fx(state.Context, Wire.Break, at, Vector3.yAxis, Materials.Get(piece.Material).Code)
	end
end

function Breakables.Damage(
	state: State,
	piece: Piece,
	kind: number?,
	amount: number,
	point: Vector3?,
	by: Player?
)
	if piece.Broken or piece.Loose or amount <= 0 or (piece.Core and piece.Name ~= "Body") then
		return
	end
	effects(state, piece, kind, amount, point)
	local brittle = piece.Frozen > os.clock()
	local dealt = Materials.Damage(piece.Material, kind, amount) * (if brittle then 1.8 else 1)
	if dealt <= 0 then
		return
	end
	local breakable = piece.Owner
	if leafy[piece.Material] then
		local now = os.clock()
		if now - piece.Touched > 0.4 then
			piece.Touched = now
			Crowd.Fx(
				state.Context,
				Wire.Break,
				point or piece.Main.Position,
				Vector3.yAxis,
				Materials.Break("Leaves", 2)
			)
		end
		return
	end
	piece.Health -= dealt
	if piece.Core and piece.Name == "Body" and not breakable.Smoking and piece.Health <= piece.Max * 0.4 then
		breakable.Smoking = true
		breakable.Model:SetAttribute("Smoking", true)
		smoke(state)
	end
	if piece.Health <= 0 then
		Breakables.Break(state, piece, point, by)
	else
		syncPiece(piece)
	end
	sync(breakable)
end

function Breakables.Break(state: State, piece: Piece, from: Vector3?, by: Player?)
	if piece.Broken or piece.Loose then
		return
	end
	local breakable = piece.Owner
	local context = state.Context
	local center = piece.Main.Position
	piece.Health = 0
	breakable.BrokenAt = breakable.BrokenAt or os.clock()
	regrow(state)
	if piece.Name == "Trunk" then
		piece.Broken = true
		syncPiece(piece)
		Crowd.Fx(context, Wire.Break, center, Vector3.yAxis, Materials.Break(piece.Material))
		for _, member in Trees.Topple(state, breakable, from, by) do
			syncPiece(member)
		end
		return
	end
	if piece.Core then
		if piece.Name == "Body" then
			piece.Broken = true
			syncPiece(piece)
			wreck(state, breakable, center, by)
		else
			piece.Health = 1
		end
		return
	end
	piece.Broken = true
	syncPiece(piece)
	local material = Materials.Get(piece.Material)
	local direction = center - (from or breakable.Model:GetPivot().Position)
	direction = if direction.Magnitude > 0.1 then direction.Unit else Vector3.yAxis
	local ash = piece.Burning
	if ash then
		piece.Burning = false
		Crowd.Fx(context, Wire.Ash, center, Vector3.yAxis, 6)
	else
		Crowd.Fx(context, Wire.Break, center, direction, Materials.Break(piece.Material))
	end
	if ash then
		Pieces.Hide(piece.Parts)
	elseif material.Brittle or piece.Frozen > os.clock() then
		Pieces.Hide(piece.Parts)
		Rubble.Send(
			breakable.Model,
			{ piece.Indices[1] },
			direction,
			Vector3.zero,
			Rubble.Shards(math.min(5, material.Shards))
		)
	else
		local random = context.Random
		local speed = random:NextNumber(10, 26)
		local spin = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
		launch(piece, direction * speed + Vector3.new(0, speed * 0.42, 0), spin * 11)
	end
	piece.Loose = true
	unsupport(state, piece, by)
end

local function impact(state: State, piece: Piece, other: BasePart)
	if piece.Broken or piece.Loose or other.Anchored then
		return
	end
	local now = os.clock()
	if now - piece.Touched < 0.25 then
		return
	end
	local speed = (other.AssemblyLinearVelocity - piece.Main.AssemblyLinearVelocity).Magnitude
	if speed < 24 then
		return
	end
	piece.Touched = now
	local body = Crowd.Npc(other) ~= nil or Crowd.Victim(other) ~= nil
	local damage = Materials.Impact(speed, if body then 14 else other.AssemblyMass)
	Breakables.Damage(state, piece, kinds.Blunt, damage, other.Position, nil)
end

local function spread(state: State, breakable: Breakable, amount: number, kind: number?, by: Player?)
	local order: { Piece } = {}
	for _, piece in breakable.Pieces do
		if not piece.Broken and not piece.Loose and not leafy[piece.Material] then
			table.insert(order, piece)
		end
	end
	table.sort(order, function(a: Piece, b: Piece)
		if a.Core ~= b.Core then
			return not a.Core
		end
		return a.Low.Y < b.Low.Y
	end)
	local left = amount
	for _, piece in order do
		if left <= 0 then
			break
		end
		local dealt = math.min(left, piece.Health)
		left -= dealt
		Breakables.Damage(state, piece, kind, dealt, nil, by)
	end
end

function Breakables.Build(state: State, zone: Types.Zone, model: Model): Breakable
	local breakable: Breakable = {
		Name = zone.Name,
		Kind = zone.Model or zone.Name,
		Model = model,
		Pieces = {},
		Health = 0,
		BrokenAt = nil,
		Tree = nil,
		Toppled = false,
		Wrecked = false,
		Smoking = false,
		Token = 0,
		Connections = {},
	}
	breakable.Pieces = Pieces.Collect(model, breakable, nil)
	local count = 0
	for _, piece in breakable.Pieces do
		if piece.Name == "Trunk" then
			piece.Max *= 3
		elseif piece.Name == "Body" then
			piece.Max *= 1.5
		end
		piece.Health = piece.Max
		for _, saved in piece.Parts do
			if saved.Transparency < 1 then
				count += 1
				Rubble.Mark(saved.Part, count)
				table.insert(piece.Indices, count)
			end
		end
	end
	breakable.Tree = Trees.Group(breakable.Pieces)
	local connections = breakable.Connections
	for _, piece in breakable.Pieces do
		for _, saved in piece.Parts do
			state.PieceByPart[saved.Part] = piece
			if table.find(piece.Hits, saved.Part) then
				saved.Part.CanTouch = true
				saved.CanTouch = true
			end
		end
		syncPiece(piece)
		for _, hit in piece.Hits do
			table.insert(
				connections,
				hit:GetAttributeChangedSignal("Breakable"):Connect(function()
					local value = hit:GetAttribute("Breakable")
					if type(value) ~= "number" or piece.Broken or piece.Loose then
						return
					end
					local delta = piece.Health - value
					local now = os.clock()
					local echo = now - piece.LastHit < 0.05 and math.abs(delta - piece.LastAmount) < 0.5
					if delta > 0.001 and echo then
						syncPiece(piece)
					elseif delta > 0.001 then
						piece.LastHit, piece.LastAmount = now, delta
						local kind = hit:GetAttribute("HitKind")
						Breakables.Damage(
							state,
							piece,
							if type(kind) == "number" then kind else nil,
							delta,
							nil,
							playerFrom(hit:GetAttribute("HitBy"))
						)
					end
				end)
			)
			table.insert(
				connections,
				hit.Touched:Connect(function(other: BasePart)
					impact(state, piece, other)
				end)
			)
		end
	end
	sync(breakable)
	table.insert(
		connections,
		model:GetAttributeChangedSignal("Health"):Connect(function()
			local value = model:GetAttribute("Health")
			if type(value) ~= "number" then
				return
			end
			local delta = breakable.Health - value
			if delta > 0.5 then
				breakable.Health = value
				local kind = model:GetAttribute("HitKind")
				spread(
					state,
					breakable,
					delta,
					if type(kind) == "number" then kind else nil,
					playerFrom(model:GetAttribute("HitBy"))
				)
			end
			sync(breakable)
		end)
	)
	table.insert(state.Breakables, breakable)
	return breakable
end

function Breakables.Rebuild(state: State, breakable: Breakable)
	breakable.Token += 1
	breakable.Toppled = false
	for _, piece in breakable.Pieces do
		local index = table.find(state.Status, piece)
		if index then
			table.remove(state.Status, index)
		end
		Pieces.Restore(piece.Parts)
		piece.Health = piece.Max
		piece.Broken, piece.Loose, piece.Burning = false, false, false
		piece.Heat, piece.Frozen, piece.Acid = 0, 0, 0
		state.Carves = math.max(0, state.Carves - piece.Carves)
		piece.Carves = 0
		syncPiece(piece)
	end
	breakable.BrokenAt = nil
	breakable.Wrecked, breakable.Smoking = false, false
	breakable.Model:SetAttribute("Wrecked", nil)
	breakable.Model:SetAttribute("Smoking", nil)
	breakable.Model:SetAttribute("Build", breakable.Token)
	sync(breakable)
end

function Breakables.Find(state: State, part: BasePart): Piece?
	return state.PieceByPart[part]
end

function Breakables.Stop(state: State, breakable: Breakable)
	breakable.Token += 1
	for _, piece in breakable.Pieces do
		for _, saved in piece.Parts do
			state.PieceByPart[saved.Part] = nil
		end
	end
	for _, connection in breakable.Connections do
		connection:Disconnect()
	end
	table.clear(breakable.Connections)
end

return Breakables
