--!strict

local Geodesy = {}

function Geodesy.Wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function Geodesy.Offset(
	lat: number,
	lon: number,
	east: number,
	north: number,
	radius: number
): (number, number)
	local length = math.sqrt(east * east + north * north)
	if length < 1e-9 then
		return lat, lon
	end
	local arc = length / radius
	local sinLat, cosLat = math.sin(lat), math.cos(lat)
	local sinArc, cosArc = math.sin(arc), math.cos(arc)
	local forward = north / length
	local y = sinLat * cosArc + cosLat * sinArc * forward
	local x = cosLat * cosArc - sinLat * sinArc * forward
	local z = sinArc * east / length
	return math.atan2(y, math.sqrt(x * x + z * z)), Geodesy.Wrap(lon + math.atan2(z, x))
end

function Geodesy.Relative(
	lat: number,
	lon: number,
	targetLat: number,
	targetLon: number,
	radius: number
): (number, number, number)
	local delta = Geodesy.Wrap(targetLon - lon)
	local cosTarget = math.cos(targetLat)
	local east = math.sin(delta) * cosTarget
	local north = math.cos(lat) * math.sin(targetLat) - math.sin(lat) * cosTarget * math.cos(delta)
	local dot = math.sin(lat) * math.sin(targetLat) + math.cos(lat) * cosTarget * math.cos(delta)
	local sine = math.sqrt(east * east + north * north)
	local distance = math.atan2(sine, dot) * radius
	if sine < 1e-14 then
		return 0, if dot < 0 then distance else 0, distance
	end
	return east / sine * distance, north / sine * distance, distance
end

return table.freeze(Geodesy)
