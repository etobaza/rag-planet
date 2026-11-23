--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local CityBlocks = require(script.Parent.CityBlocks)
local Geometry = require(script.Parent.Geometry)
local Skyline = require(script.Parent.Skyline)
local Streets = require(script.Parent.Streets)
local Wrecks = require(script.Parent.Wrecks)
local Atlas = require(script.Parent.Atlas)
local Pace = require(script.Parent.Pace)

type Tile = { Model: Model, Key: string, City: number, X: number, Z: number, Detail: boolean, Alive: number }
type Scene = {
	Root: Folder,
	Blocks: Folder,
	People: Folder,
	Actors: ReturnType,
	City: number,
	X: number,
	Z: number,
	Queue: number,
	Visible: { [string]: Tile },
	Sky: Skyline.District?,
	LeadX: number,
	LeadZ: number,
	Panorama: Folder,
	FarIndex: number,
	StreetTime: number,
	Garbage: { Instance },
	Tiles: { Tile },
	Cursor: number,
	Wrecks: Wrecks.Registry,
	Dirty: { [string]: Tile },
	Ground: Part,
	Land: boolean?,
	Atlas: Atlas.Atlas,
	Revision: number,
	FocusTime: number,
}
type ReturnType = typeof(Streets.Create(Instance.new("Folder")))
local CityScene = {}
local s = Planet.SurfaceScale
local offsets: { Vector2 } = {}
for z = -Planet.StreamRadius, Planet.StreamRadius do
	for x = -Planet.StreamRadius, Planet.StreamRadius do
		if x * x + z * z <= Planet.StreamRadius ^ 2 then
			table.insert(offsets, Vector2.new(x, z))
		end
	end
end
table.sort(offsets, function(a, b)
	return a.Magnitude < b.Magnitude
end)

local function folder(parent: Instance, name: string): Folder
	local value = Instance.new("Folder")
	value.Name = name
	value.Parent = parent
	return value
end

function CityScene.Create(parent: Instance, atlas: Atlas.Atlas): Scene
	local root = folder(parent, "Surface")
	local people = folder(root, "StreetLife")
	local ground = Geometry.Part(
		root,
		"Landscape",
		Vector3.one,
		Color3.fromRGB(73, 103, 91),
		CFrame.new(0, Planet.RenderHeight - 4, 0)
	)
	local mesh = Instance.new("BlockMesh")
	mesh.Scale = Vector3.new(190000, 4, 190000)
	mesh.Parent = ground
	people.Parent = nil
	return {
		Root = root,
		Blocks = folder(root, "Districts"),
		People = people,
		Actors = Streets.Create(people),
		City = 0,
		X = math.huge,
		Z = math.huge,
		Queue = 1,
		Visible = {},
		Sky = nil,
		LeadX = 0,
		LeadZ = 0,
		Panorama = folder(root, "Horizon"),
		FarIndex = 0,
		StreetTime = 0,
		Garbage = {},
		Tiles = {},
		Cursor = 1,
		Wrecks = {},
		Dirty = {},
		Ground = ground,
		Land = nil,
		Atlas = atlas,
		Revision = 0,
		FocusTime = 1,
	}
end

local function reset(scene: Scene, city: number, east: number, south: number)
	for _, part in scene.Panorama:GetChildren() do
		table.insert(scene.Garbage, part)
	end
	if scene.Sky then
		Skyline.Destroy(scene.Sky)
	end
	scene.Sky = Skyline.Create(scene.Panorama, city, east, south, scene.Wrecks, scene.Atlas)
	scene.FocusTime = 1
	table.clear(scene.Visible)
	table.clear(scene.Dirty)
	scene.FarIndex, scene.City, scene.X, scene.Z = 0, city, math.huge, math.huge
end

local function retire(scene: Scene, detail: boolean, deadline: number)
	local tiles = scene.Tiles
	for _ = 1, math.min(32, #tiles) do
		if #tiles == 0 or os.clock() >= deadline then
			break
		end
		local i = math.min(scene.Cursor, #tiles)
		local tile = tiles[i]
		if
			detail
			and tile.City == scene.City
			and (
				(tile.X - scene.X) ^ 2 + (tile.Z - scene.Z) ^ 2 <= (Planet.StreamRadius + 2) ^ 2
				or (tile.X - scene.X - scene.LeadX) ^ 2 + (tile.Z - scene.Z - scene.LeadZ) ^ 2 <= (Planet.StreamRadius + 1) ^ 2
			)
		then
			scene.Cursor = i % #tiles + 1
			continue
		end
		if scene.Visible[tile.Key] == tile then
			scene.Visible[tile.Key] = nil
			scene.Dirty[tile.Key] = nil
		end
		tile.Model:Destroy()
		tiles[i] = tiles[#tiles]
		table.remove(tiles)
		scene.Cursor = if i <= #tiles then i else 1
	end
end

local function fill(scene: Scene, offset: Vector2)
	local x, z = scene.X + offset.X, scene.Z + offset.Y
	local key = `{x}/{z}`
	local old = scene.Visible[key]
	local detailed = offset.Magnitude <= Planet.DetailRadius + (if old and old.Detail then 1 else 0)
	local wreck = Wrecks.Standing(scene.Wrecks, scene.City, x, z)
	local alive = if wreck then math.min(wreck.Alive, 1) else -1
	if old and old.Alive == alive then
		if old.Detail ~= detailed then
			CityBlocks.SetDetail(old.Model, x, z, detailed)
			old.Detail = detailed
		end
		return
	end
	local model = CityBlocks.Build(scene.City, x, z, detailed, alive)
	model.Parent = scene.Blocks
	if old then
		old.Model:Destroy()
		old.Model, old.Detail, old.Alive = model, detailed, alive
	else
		local tile =
			{ Model = model, Key = key, City = scene.City, X = x, Z = z, Detail = detailed, Alive = alive }
		scene.Visible[key] = tile
		table.insert(scene.Tiles, tile)
	end
end

local function strip(parent: Instance, name: string, position: Vector3, size: Vector3, color: Color3)
	local base = Geometry.Part(parent, name, Vector3.one, color, CFrame.new(position))
	local mesh = Instance.new("BlockMesh")
	mesh.Scale = size
	mesh.Parent = base
end

local function avenue(scene: Scene, index: number)
	local coordinate = (index - Planet.CityRadius + 0.5) * Planet.Cell * s
	local length = Planet.Cell * Planet.CityRadius * 2 * s
	local level = Planet.RenderHeight - 1.28
	local color = Color3.fromRGB(44, 49, 57)
	strip(
		scene.Panorama,
		"Avenue",
		Vector3.new(coordinate, level, 0),
		Vector3.new(17 * s, 0.3, length),
		color
	)
	strip(
		scene.Panorama,
		"Avenue",
		Vector3.new(0, level, coordinate),
		Vector3.new(length, 0.3, 17 * s),
		color
	)
end

local function backdrop(scene: Scene)
	local index = scene.FarIndex
	scene.FarIndex += 1
	local seed = Planet.Cities[scene.City].Seed
	local z = (index - 12) * 4
	if index == 0 then
		local full = Planet.Cell * Planet.CityRadius * 2 * s
		strip(
			scene.Panorama,
			"UrbanGround",
			Vector3.new(0, Planet.RenderHeight - 1.65, 0),
			Vector3.new(full, 0.4, full),
			Color3.fromRGB(94, 98, 95)
		)
	end
	avenue(scene, index)
	if index < 25 then
		local river = (16.5 + 3 * math.sin(z * 0.092 + seed) + z * 0.14) * Planet.Cell
		Geometry.Part(
			scene.Panorama,
			"Estuary",
			Vector3.new(5 * Planet.Cell * s, 0.5, 4 * Planet.Cell * s),
			Color3.fromRGB(43, 106, 123),
			CFrame.new(river * s, Planet.RenderHeight - 0.7, z * Planet.Cell * s)
		)
		local ridge = Layout.Hash(index, 20, seed)
		Geometry.Sphere(
			scene.Panorama,
			"Headland",
			Vector3.new(1550, 350 + ridge * 1100, 1950),
			Color3.fromRGB(75, 104, 111),
			CFrame.new((-4300 - ridge * 900) * s, Planet.RenderHeight - 220, z * Planet.Cell * s)
		)
	end
end

function CityScene.Damage(scene: Scene, city: number, x: number, z: number)
	scene.Revision += 1
	if scene.City ~= city then
		return
	end
	local key = `{x}/{z}`
	local wreck = Wrecks.Standing(scene.Wrecks, city, x, z)
	local tile = scene.Visible[key]
	if tile and tile.Alive ~= (if wreck then math.min(wreck.Alive, 1) else -1) then
		scene.Dirty[key] = tile
	end
	if scene.Sky then
		Skyline.Damage(scene.Sky, key, wreck)
	end
end

function CityScene.Fresh(scene: Scene, city: number, x: number, z: number): boolean
	local sky = scene.Sky
	return not sky or scene.City ~= city or Skyline.Fresh(sky, `{x}/{z}`)
end

function CityScene.Section(
	scene: Scene,
	city: number,
	x: number,
	z: number,
	fallen: buffer?,
	parent: Instance,
	done: (part: MeshPart?) -> ()
)
	local sky = scene.Sky
	if not sky or scene.City ~= city then
		done(nil)
		return
	end
	Skyline.Section(sky, `{x}/{z}`, fallen, parent, done)
end

function CityScene.Forget(scene: Scene, city: number)
	for id, wreck in scene.Wrecks do
		if wreck.City == city then
			scene.Wrecks[id] = nil
			CityScene.Damage(scene, city, wreck.X, wreck.Z)
		end
	end
	scene.Queue = 1
end

function CityScene.Expire(scene: Scene, now: number)
	for id, wreck in scene.Wrecks do
		if wreck.Expires <= now then
			scene.Wrecks[id] = nil
			CityScene.Damage(scene, wreck.City, wreck.X, wreck.Z)
		end
	end
end

function CityScene.Update(
	scene: Scene,
	city: number,
	east: number,
	south: number,
	distance: number,
	alt: number,
	dt: number,
	panic: boolean,
	velocity: Vector3
)
	if scene.City ~= city and distance < Planet.ApproachDistance then
		reset(scene, city, east, south)
	end
	local x, z = math.round(east / Planet.Cell), math.round(south / Planet.Cell)
	local detail = scene.City == city and distance < (Planet.CityRadius + 7) * Planet.Cell and alt < 9500
	local horizon = Vector2.new(velocity.X, velocity.Z) * (Planet.StreamLookahead / Planet.Cell)
	local lead = horizon / math.max(1, horizon.Magnitude / Planet.StreamLead)
	local leadX, leadZ = math.round(lead.X), math.round(lead.Y)
	if scene.X ~= x or scene.Z ~= z or scene.LeadX ~= leadX or scene.LeadZ ~= leadZ then
		scene.X, scene.Z, scene.Queue = x, z, 1
		scene.LeadX, scene.LeadZ = leadX, leadZ
	end
	local deadline = os.clock() + Planet.StreamBudget
	for key, tile in scene.Dirty do
		scene.Dirty[key] = nil
		fill(scene, Vector2.new(tile.X - scene.X, tile.Z - scene.Z))
		if os.clock() >= deadline then
			break
		end
	end
	local retireDeadline = deadline - Planet.StreamBudget * 0.7
	while #scene.Garbage > 0 and os.clock() < retireDeadline do
		local model = table.remove(scene.Garbage)
		if model then
			model:Destroy()
		end
	end
	retire(scene, detail, retireDeadline)
	local horizonDeadline = deadline - Planet.StreamBudget * 0.65
	while
		scene.City == city
		and distance < Planet.ApproachDistance
		and scene.FarIndex < Planet.CityRadius * 2
		and os.clock() < horizonDeadline
	do
		backdrop(scene)
	end
	if detail then
		local hasLead = scene.LeadX ~= 0 or scene.LeadZ ~= 0
		local lanes = if hasLead then 2 else 1
		while scene.Queue <= #offsets * lanes and os.clock() < deadline do
			local offset = offsets[math.ceil(scene.Queue / lanes)]
			if hasLead and scene.Queue % 2 == 0 then
				offset += Vector2.new(scene.LeadX, scene.LeadZ)
			end
			fill(scene, offset)
			scene.Queue += 1
		end
	end
	scene.StreetTime += dt
	scene.FocusTime += dt
	local sky = scene.Sky
	if sky and scene.FocusTime >= 0.25 then
		scene.FocusTime = 0
		local reach = if detail and alt < Planet.NearCeiling then Planet.NearReach[Pace.Tier()] else 0
		Skyline.Focus(sky, east, south, reach, velocity.X * Planet.NearDwell, velocity.Z * Planet.NearDwell)
	end
	local parent = if detail and alt < 420 then scene.Root else nil
	if scene.People.Parent ~= parent then
		scene.People.Parent = parent
	end
	if parent then
		if scene.StreetTime >= 1 / 24 then
			scene.StreetTime = 0
			Streets.Update(scene.Actors, east, south, city, workspace:GetServerTimeNow(), panic)
		end
	end
end

function CityScene.Destroy(scene: Scene)
	if scene.Sky then
		Skyline.Destroy(scene.Sky)
	end
	scene.People:Destroy()
	for _, model in scene.Garbage do
		model:Destroy()
	end
	scene.Root:Destroy()
end

return CityScene
