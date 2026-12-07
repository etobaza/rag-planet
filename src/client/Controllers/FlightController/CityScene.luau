--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Geometry = require(script.Parent.Geometry)
local Skyline = require(script.Parent.Skyline)
local Streets = require(script.Parent.Streets)
local Wrecks = require(script.Parent.Wrecks)
local Atlas = require(script.Parent.Atlas)
local Pace = require(script.Parent.Pace)

type Scene = {
	Root: Folder,
	People: Folder,
	Actors: Streets.Traffic,
	City: number,
	X: number,
	Z: number,
	Sky: Skyline.District?,
	Panorama: Folder,
	FarIndex: number,
	Garbage: { Instance },
	Wrecks: Wrecks.Registry,
	Ground: Part,
	Atlas: Atlas.Atlas,
	Revision: number,
	FocusTime: number,
}
local CityScene = {}
local s = Planet.SurfaceScale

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
		Color3.fromRGB(36, 91, 119),
		CFrame.new(0, Planet.RenderHeight + Planet.SeaLevel * s - 5, 0)
	)
	local mesh = Instance.new("BlockMesh")
	mesh.Scale = Vector3.new(190000, 4, 190000)
	mesh.Parent = ground
	people.Parent = nil
	return {
		Root = root,
		People = people,
		Actors = Streets.Create(people, folder(root, "StreetCast")),
		City = 0,
		X = math.huge,
		Z = math.huge,
		Sky = nil,
		Panorama = folder(root, "Horizon"),
		FarIndex = 0,
		Garbage = {},
		Wrecks = {},
		Ground = ground,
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
	scene.FarIndex, scene.City = 0, city
end

function CityScene.Damage(scene: Scene, city: number, x: number, z: number)
	scene.Revision += 1
	local sky = scene.Sky
	if scene.City ~= city or not sky then
		return
	end
	local site = Wrecks.Site(city, x, z)
	if site then
		Skyline.Works(sky, site)
	else
		Skyline.Damage(sky, `{x}/{z}`, Wrecks.Standing(scene.Wrecks, city, x, z))
	end
end

function CityScene.Wreckage(
	scene: Scene,
	city: number,
	x: number,
	z: number,
	fallen: buffer,
	parent: Instance,
	done: (part: MeshPart?) -> ()
)
	local sky = scene.Sky
	local site = Wrecks.Site(city, x, z)
	if not sky or not site or scene.City ~= city then
		done(nil)
		return
	end
	Skyline.Wreckage(sky, site, fallen, parent, done)
end

function CityScene.Mended(scene: Scene, city: number, x: number, z: number): boolean
	local sky = scene.Sky
	local site = Wrecks.Site(city, x, z)
	return not sky or not site or scene.City ~= city or Skyline.Mended(sky, site)
end

function CityScene.Blast(scene: Scene, x: number, z: number, radius: number)
	if scene.Sky then
		Skyline.Blast(scene.Sky, x, z, radius)
	end
end

function CityScene.Settled(scene: Scene, x: number, z: number): boolean
	return not scene.Sky or Skyline.Settled(scene.Sky, x, z)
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
	scene.X, scene.Z = math.round(east / Planet.Cell), math.round(south / Planet.Cell)
	local detail = scene.City == city and distance < (Planet.CityRadius + 7) * Planet.Cell and alt < 9500
	local deadline = os.clock() + Planet.StreamBudget
	while #scene.Garbage > 0 and os.clock() < deadline do
		local model = table.remove(scene.Garbage)
		if model then
			model:Destroy()
		end
	end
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
		if not parent then
			Streets.Rest(scene.Actors)
		end
	end
	if parent then
		Streets.Update(scene.Actors, east, south, workspace:GetServerTimeNow(), panic, dt, velocity)
	end
end

function CityScene.Folk(scene: Scene): Streets.Traffic?
	return if scene.People.Parent then scene.Actors else nil
end

function CityScene.Appear(scene: Scene, at: Vector3)
	if scene.People.Parent then
		Streets.Appear(scene.Actors, at)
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
