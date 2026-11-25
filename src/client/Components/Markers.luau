--!strict

local Markers = {}

function Markers.At(model: Model, name: string): CFrame
	local root = model.PrimaryPart
	local marker = root and root:FindFirstChild(name)
	return if marker and marker:IsA("Attachment") then marker.WorldCFrame else model:GetPivot()
end

function Markers.Part(model: Model, name: string): BasePart?
	local part = model:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

function Markers.Face(part: BasePart?, fallback: Vector2, margin: number): Vector2
	if not part then
		return fallback
	end
	return Vector2.new(math.max(part.Size.X - margin, 0.5), math.max(part.Size.Y - margin, 0.5))
end

return Markers
