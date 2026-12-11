--!strict

export type Mark = { X: number, Y: number, Angle: number, Edge: boolean }

local Bearing = {}

function Bearing.Project(
	view: CFrame,
	fov: number,
	viewport: Vector2,
	inset: Vector2,
	point: Vector3,
	margin: number
): Mark
	local relative = view:PointToObjectSpace(point)
	local width, height = math.max(1, viewport.X - inset.X), math.max(1, viewport.Y - inset.Y)
	local centre = Vector2.new(viewport.X * 0.5 - inset.X, viewport.Y * 0.5 - inset.Y)
	local halfX, halfY = math.max(1, width * 0.5 - margin), math.max(1, height * 0.5 - margin)
	local offset: Vector2
	if relative.Z < -0.01 then
		local focal = viewport.Y / (2 * math.tan(math.rad(fov) / 2))
		offset = Vector2.new(relative.X, -relative.Y) * (focal / -relative.Z)
		if math.abs(offset.X) <= halfX and math.abs(offset.Y) <= halfY then
			local spot = centre + offset
			return { X = spot.X / width, Y = spot.Y / height, Angle = 0, Edge = false }
		end
	else
		local side = if relative.X < 0 then -1 else 1
		offset = Vector2.new(side * math.max(math.abs(relative.X), relative.Z, 0.01), -relative.Y * 0.5)
	end
	local scale = math.max(math.abs(offset.X) / halfX, math.abs(offset.Y) / halfY)
	local spot = centre + offset / scale
	return {
		X = spot.X / width,
		Y = spot.Y / height,
		Angle = math.deg(math.atan2(offset.X, -offset.Y)),
		Edge = true,
	}
end

return table.freeze(Bearing)
