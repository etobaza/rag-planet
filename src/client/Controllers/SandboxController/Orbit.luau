--!strict

local Orbit = {}

function Orbit.Wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function Orbit.Angles(direction: Vector3): (number, number)
	return math.atan2(-direction.X, -direction.Z), math.asin(math.clamp(direction.Y, -1, 1))
end

function Orbit.Turn(camera: Camera, base: CFrame, yaw: number, pitch: number)
	local focus = camera.Focus.Position
	local around = CFrame.Angles(0, yaw, 0)
	local right = around:VectorToWorldSpace(base.RightVector)
	camera.CFrame = CFrame.new(focus)
		* CFrame.fromAxisAngle(right, pitch)
		* around
		* CFrame.new(-focus)
		* base
end

return Orbit
