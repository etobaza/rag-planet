--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Rigs = require(script.Parent.Rigs)
local Types = require(script.Parent.Types)

type View = Types.View

local Views = {}

local function extras(view: View, library: Rigs.Library)
	local model = view.Rig.Model
	local scale = view.Rig.Scale
	local kind = view.Rig.Kind
	local list: { BasePart } = {}
	if kind == "Spider" then
		for index = 1, 8 do
			for _, name in { "Femur", "Tibia" } do
				local piece = (Rigs.Pieces :: any)[name]
				local part = Rigs.Piece(library, piece.Mesh, piece.Size * scale, piece.Color, nil, nil)
				part.Name = `{name}{index}`
				part.CastShadow = false
				part.Parent = model
				table.insert(list, part)
			end
		end
	elseif kind == "Snake" then
		local piece = Rigs.Pieces.Segment
		for index = 1, 40 do
			local part =
				Rigs.Piece(library, piece.Mesh, piece.Size * scale, piece.Color, nil, Enum.PartType.Ball)
			part.Name = `Segment{index}`
			part.CastShadow = index % 3 == 0
			part.Parent = model
			table.insert(list, part)
		end
	elseif kind == "Bee" then
		local first = view.Rig.Parts[1]
		table.insert(list, first)
		for index = 2, view.Spec.Numbers.Bees or 14 do
			local part = first:Clone()
			part.Name = `Bee{index}`
			part.Parent = model
			table.insert(list, part)
		end
	end
	view.Extra.Parts = list
	view.Extra.Sizes = {}
end

function Views.Build(view: View, library: Rigs.Library, parent: Instance?)
	local spec = view.Spec
	local old = view.Rig and view.Rig.Model
	view.Rig = Rigs.Build(
		library,
		view.Kind,
		spec.Rig,
		spec.Scale,
		if spec.Tint == Color3.new(1, 1, 1) then nil else spec.Tint
	)
	table.clear(view.Locals)
	table.clear(view.Model)
	for index = 1, #view.Rig.Parts do
		view.Locals[index] = CFrame.identity
		view.Model[index] = CFrame.identity
	end
	extras(view, library)
	local size = spec.Collider
	if size then
		local collider = Instance.new("Part")
		collider.Name = "Collider"
		collider.Size = size * spec.Scale
		collider.Anchored = true
		collider.CanCollide = true
		collider.CanQuery = false
		collider.CanTouch = false
		collider.CastShadow = false
		collider.Transparency = 1
		collider.CollisionGroup = "Animals"
		collider.Parent = view.Rig.Model
		view.Extra.Collider = collider
	end
	view.Extra.Legs = nil
	view.Extra.Trail = nil
	view.Rig.Model.Parent = if view.Shown then parent else nil
	if old then
		old:Destroy()
	end
end

function Views.New(kind: string, anchor: BasePart?, puppet: boolean): View?
	local spec = Animals.Kinds[kind]
	if not spec then
		return nil
	end
	local root = if anchor then anchor.CFrame * CFrame.new(-spec.ColliderAt * spec.Scale) else CFrame.identity
	local view: View = {
		Kind = kind,
		Spec = spec,
		Rig = nil :: any,
		Anchor = anchor,
		Root = root,
		Goal = root,
		GoalAt = os.clock(),
		Velocity = Vector3.zero,
		Speed = 0,
		Climb = 0,
		Phase = math.random(),
		State = "",
		Act = "",
		At = 0,
		Victim = nil,
		Look = nil,
		Params = {},
		Locals = {},
		Model = {},
		Body = CFrame.identity,
		Lift = 0,
		Fade = 0,
		Leaving = false,
		Shown = false,
		Tier = 1,
		Frame = math.random(0, 7),
		Extra = {},
		Puppet = puppet,
		Elapsed = 0,
		Connections = {},
	}
	return view
end

function Views.Fade(view: View, alpha: number)
	local transparency = 1 - math.clamp(alpha, 0, 1)
	for _, part in view.Rig.Parts do
		part.Transparency = transparency
	end
	local list: { BasePart }? = view.Extra.Parts
	if list then
		for _, part in list do
			part.Transparency = transparency
		end
	end
end

function Views.Free(view: View)
	for _, connection in view.Connections do
		connection:Disconnect()
	end
	table.clear(view.Connections)
	local cleanup: (() -> ())? = view.Extra.Cleanup
	if cleanup then
		cleanup()
	end
	if view.Rig then
		view.Rig.Model:Destroy()
	end
end

return Views
