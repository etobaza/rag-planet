--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Flight = require(ReplicatedStorage.World.Flight)
local Universe = require(ReplicatedStorage.World.Universe)
local Geometry = require(script.Parent.Geometry)
type View = { Model: Model, Scale: number }
type Sky = { Views: { [number]: View }, Wanted: { [number]: boolean } }
local Celestials = {}

local function ring(model: Model, hue: Color3, budget: () -> ())
	local tilt = CFrame.Angles(0, 0, 0.36)
	for i = 1, 44 do
		budget()
		local angle = i * math.pi * 2 / 44
		local frame = tilt * CFrame.Angles(0, angle, 0)
		for j = 1, 2 do
			local r = 15.6 + j * 2.1
			Geometry.Part(
				model,
				"IceRing",
				Vector3.new(r * 0.146, 0.16, if j == 1 then 3 else 0.7),
				hue:Lerp(Color3.new(1, 1, 1), 0.38 + j * 0.15),
				frame * CFrame.new(0, 0, r)
			)
		end
	end
end

local function spiral(model: Model, core: Part, random: Random, hue: Color3, budget: () -> ())
	core.Size = Vector3.new(3.4, 1.5, 3.4)
	core.Material = Enum.Material.Neon
	for i = 1, 120 do
		budget()
		local r = math.sqrt(random:NextNumber()) * 10
		local a = r * 0.49 + i % 3 * math.pi * 2 / 3 + random:NextNumber(-0.29, 0.29)
		local point = Vector3.new(r * math.cos(a), random:NextNumber(-0.28, 0.28), r * math.sin(a))
		local size = random:NextNumber(0.13, 0.7)
		Geometry.Sphere(
			model,
			"StarCluster",
			Vector3.new(size * 1.5, size * 0.55, size),
			hue:Lerp(Color3.fromRGB(255, 215, 171), 1 - r / 12),
			CFrame.new(point),
			Enum.Material.Neon
		)
	end
end

local function make(body: Universe.Body, cleanup: any, budget: () -> ()): View
	local model = Instance.new("Model")
	cleanup:Add(model)
	model.Name = body.Name
	local hue = Color3.fromHSV(body.Hue, if body.Kind == "Moon" then 0.10 else 0.47, 0.83)
	local core = Geometry.Sphere(model, "Surface", Vector3.one * 20, hue, CFrame.identity)
	local random = Random.new(body.Seed)
	model.PrimaryPart = core
	if body.Kind == "Galaxy" then
		spiral(model, core, random, hue, budget)
	else
		for i = 1, 30 do
			budget()
			local up = random:NextUnitVector()
			local wide = random:NextNumber(1.2, 3.6)
			local frame = CFrame.lookAt(up * 9.85, up * 11)
			Geometry.Sphere(
				model,
				"SurfaceMark",
				Vector3.new(wide, wide * 0.72, 0.54),
				hue:Lerp(if i % 3 == 0 then Color3.new(1, 0.91, 0.74) else Color3.new(0.12, 0.13, 0.16), 0.25),
				frame
			)
		end
		if body.Kind == "Rings" then
			ring(model, hue, budget)
		end
	end
	return { Model = model, Scale = 1 }
end

function Celestials.Create(cleanup: any): (Sky, () -> ())
	local sky: Sky = { Views = {}, Wanted = {} }
	local deadline = 0
	local function budget()
		if os.clock() >= deadline then
			coroutine.yield()
		end
	end
	local job: thread? = nil
	return sky,
		function()
			if not job then
				local id = next(sky.Wanted)
				if not id then
					return
				end
				sky.Wanted[id] = nil
				job = coroutine.create(function()
					sky.Views[id] = make(Flight.Bodies[id], cleanup, budget)
					sky.Wanted[id] = nil
				end)
			end
			local worker = job :: thread
			deadline = os.clock() + 0.00065
			local ok, err = coroutine.resume(worker)
			assert(ok, tostring(err))
			if coroutine.status(worker) == "dead" then
				job = nil
			end
		end
end

function Celestials.Stars(parent: Folder): ((Vector3) -> (), () -> ())
	local model = Instance.new("Model")
	model.Name = "Firmament"
	local center = Geometry.Part(model, "Center", Vector3.one, Color3.new(), CFrame.identity)
	center.Transparency = 1
	model.PrimaryPart = center
	local dark = Color3.fromRGB(2, 3, 7)
	for _, dir in
		{ Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }
	do
		local axis = if math.abs(dir.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
		local wall = Geometry.Part(
			model,
			"DeepSpace",
			Vector3.one,
			dark,
			CFrame.lookAt(dir * 6200, Vector3.zero, axis)
		)
		local mesh = Instance.new("BlockMesh")
		mesh.Scale = Vector3.new(12500, 12500, 4)
		mesh.Parent = wall
	end
	local random = Random.new(6911)
	local built = 0
	local function prepare()
		for i = built + 1, math.min(470, built + 6) do
			local ray = random:NextUnitVector()
			if i % 3 == 0 then
				ray = Vector3.new(ray.X, ray.X * 0.27 + ray.Y * 0.12, ray.Z).Unit
			end
			local size = 1.9 + random:NextNumber() ^ 3 * 8.3
			Geometry.Part(
				model,
				"Star",
				Vector3.one * size,
				Color3.fromRGB(159, 184, 217):Lerp(Color3.fromRGB(255, 225, 184), random:NextNumber()),
				CFrame.new(model:GetPivot().Position + ray * 4800),
				Enum.Material.Neon
			)
			built = i
		end
	end
	model.Parent = parent
	return function(eye: Vector3)
		if (model:GetPivot().Position - eye).Magnitude > 25 then
			model:PivotTo(CFrame.new(eye))
		end
	end,
		prepare
end
function Celestials.Update(sky: Sky, parent: Folder, state: Flight.State, eye: Vector3)
	for i, body in Flight.Bodies do
		local relative = Flight.Relative(state, body)
		local distance = math.max(body.Radius * 0.8, relative.Magnitude)
		local size = math.min(700, 2100 * body.Radius / distance)
		local view = sky.Views[i]
		if not view then
			if size > 0.65 then
				sky.Wanted[i] = true
			end
			continue
		end
		if state.Altitude <= 75000 or size <= 0.65 then
			view.Model.Parent = nil
			continue
		end
		local scale = size / 10
		if math.abs(scale / view.Scale - 1) > 0.012 then
			view.Model:ScaleTo(scale)
			view.Scale = scale
		end
		local direction = if relative.Magnitude > 0 then relative.Unit else Vector3.yAxis
		view.Model:PivotTo(CFrame.new(eye + direction * 2100) * CFrame.Angles(0.4, body.Hue * 4, 0.27))
		view.Model.Parent = parent
	end
end

return Celestials
