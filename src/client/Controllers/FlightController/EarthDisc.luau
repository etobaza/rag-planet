--!strict

local AssetService = game:GetService("AssetService")
local Trove = require(game:GetService("ReplicatedStorage").Packages.Trove)
local Geography = require(script.Parent.Geography)
local Geometry = require(script.Parent.Geometry)
local SurfaceArt = require(script.Parent.Parent.UIController.Widgets.SurfaceArt)
local EarthDisc = {}
local width, height, side = 768, 384, 384
local margin = 1.018
local tau = math.pi * 2

local function pack(r: number, g: number, b: number, a: number): number
	return math.clamp(math.round(r), 0, 255)
		+ 256 * math.clamp(math.round(g), 0, 255)
		+ 65536 * math.clamp(math.round(b), 0, 255)
		+ 16777216 * a
end

local function atlas(): buffer
	local pixels = buffer.create(width * height * 4)
	local deadline = os.clock() + 0.0008
	for y = 0, height - 1 do
		local lat = 90 - (y + 0.5) / height * 180
		for x = 0, width - 1 do
			local lon = (x + 0.5) / width * 360 - 180
			local color, land, cloud = Geography.Sample(lat, lon)
			local swirls = math.noise(lon * 0.49, lat * 0.73, 18) * 0.18
				+ math.noise(lon * 1.14, lat * 1.32, 12) * 0.09
			local detail = 1 + swirls * (if land then 1.1 else 0.6)
			color = color:Lerp(Color3.fromRGB(244, 231, 211), math.clamp(cloud * 0.7 + swirls * 0.3, 0, 1))
			buffer.writeu32(
				pixels,
				4 * (y * width + x),
				pack(color.R * 255 * detail, color.G * 255 * detail, color.B * 255 * detail, 255)
			)
			if x % 32 == 31 and os.clock() >= deadline then
				task.wait()
				deadline = os.clock() + 0.0008
			end
		end
	end
	return pixels
end

local function raster(map: buffer, lat: number, lon: number, ratio: number): buffer
	local out = buffer.create(side * side * 4)
	local cosLat, sinLat = math.cos(lat), math.sin(lat)
	local distance = math.max(1.01, ratio)
	local tangent = 1 / math.sqrt(distance * distance - 1)
	local deadline = os.clock() + 0.0008
	for y = 0, side - 1 do
		local z = ((y + 0.5) * 2 / side - 1) * margin
		for x = 0, side - 1 do
			local u = ((x + 0.5) * 2 / side - 1) * margin
			local r2 = u * u + z * z
			local p = 4 * (y * side + x)
			if r2 > 1 then
				local glow = math.max(0, 1 - (math.sqrt(r2) - 1) / 0.016) ^ 2
				if glow > 0 then
					buffer.writeu32(out, p, pack(168, 205, 240, math.round(190 * glow)))
				end
				continue
			end
			local path = (distance ^ 2 - 1) / (distance + math.sqrt(1 - r2))
			local east, up, north = u * tangent * path, distance - path, -z * tangent * path
			local ny = up * sinLat + north * cosLat
			local az = math.atan2(east, up * cosLat - north * sinLat) + lon
			local px = math.floor((az / tau + 0.5) * width) % width
			local py = math.clamp(
				math.floor((0.5 - math.asin(math.clamp(ny, -1, 1)) / math.pi) * height),
				0,
				height - 1
			)
			local i = (py * width + px) * 4
			local light = 0.065
				+ 1.15 * math.clamp(east * 0.90 + north * 0.33 + up * 0.20 + 0.12, 0, 1) ^ 0.75
			local rim = r2 ^ 14 * (0.13 + 0.81 * math.clamp(east + 0.40, 0, 1))
			local r = buffer.readu8(map, i) * light * 1.07
			local g = buffer.readu8(map, i + 1) * light
			local b = buffer.readu8(map, i + 2) * light * 0.95
			buffer.writeu32(out, p, pack(r + (234 - r) * rim, g + (224 - g) * rim, b + (211 - b) * rim, 255))
		end
		if os.clock() >= deadline then
			task.wait()
			deadline = os.clock() + 0.0008
		end
	end
	return out
end

function EarthDisc.Create(
	parent: Folder,
	cleanup: typeof(Trove.new())
): (Vector3, number, number, number, number) -> ()
	local plate = Geometry.Part(parent, "EarthLimb", Vector3.one, Color3.new(1, 1, 1), CFrame.identity)
	plate.Transparency = 1
	local draw: ((buffer, number) -> ())? = nil
	local ok = pcall(function()
		local img = AssetService:CreateEditableImage({ Size = Vector2.new(side, side) })
		assert(img, "Earth image unavailable")
		cleanup:Add(function()
			img:Destroy()
		end)
		img:WritePixelsBuffer(Vector2.zero, Vector2.one, buffer.create(4))
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Front
		decal.TextureContent = Content.fromObject(img)
		cleanup:Add(decal)
		draw = function(data: buffer, resolution: number)
			img:WritePixelsBuffer(Vector2.zero, Vector2.new(resolution, resolution), data)
			decal.Parent = plate
		end
	end)
	if not ok then
		draw = nil
	end
	local pixels: buffer? = nil
	local busy = false
	local worker = task.defer(function()
		pixels = atlas()
	end)
	local lat0, lon0, ratio0 = 10, 10, 0
	cleanup:Add(function()
		if coroutine.status(worker) ~= "dead" then
			task.cancel(worker)
		end
	end)
	return function(eye: Vector3, lat: number, lon: number, alt: number, radius: number)
		local ratio = 1 + alt / radius
		local virtual = math.min(880, 4000 / ratio)
		local drop = virtual * (ratio - 1 / ratio)
		local size = 2 * virtual * math.sqrt(1 - 1 / ratio ^ 2) * margin
		plate.Size = Vector3.new(math.max(0.05, size), math.max(0.05, size), 0.05)
		local center = eye - Vector3.yAxis * drop
		plate.CFrame = CFrame.lookAt(center, eye, -Vector3.zAxis)
		local map = pixels
		if busy or not map or size < 0.3 then
			return
		end
		if
			math.abs(lat - lat0) + math.abs(lon - lon0) < 0.018
			and math.abs(ratio - ratio0) / ratio < 0.04
		then
			return
		end
		busy = true
		lat0, lon0, ratio0 = lat, lon, ratio
		worker = task.defer(function()
			local image = raster(map, lat, lon, ratio)
			local display = draw or SurfaceArt.Disc(plate)
			draw = display
			if not pcall(display, image, side) then
				local painted = SurfaceArt.Disc(plate)
				draw = painted
				painted(image, side)
			end
			busy = false
		end)
	end
end

return EarthDisc
