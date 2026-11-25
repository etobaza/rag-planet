--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

export type Props = {
	Name: string,
	Parent: Instance,
	CFrame: CFrame,
	Size: Vector2,
	PixelsPerStud: number,
	Faces: { Enum.NormalId }?,
	LightInfluence: number?,
	MaxDistance: number?,
	Render: () -> { Instance },
}

local function Plaque(props: Props): () -> ()
	local anchor = create("Part")({
		Name = props.Name,
		Size = Vector3.new(props.Size.X, props.Size.Y, 0.05),
		CFrame = props.CFrame,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Transparency = 1,
		Parent = props.Parent,
	})
	local faces: { Enum.NormalId } = props.Faces or { Enum.NormalId.Front }
	local stop = Vide.mount(function()
		local surfaces: { Instance } = {}
		for _, face in faces do
			table.insert(
				surfaces,
				create("SurfaceGui")({
					Name = props.Name,
					Face = face,
					SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
					PixelsPerStud = props.PixelsPerStud,
					LightInfluence = props.LightInfluence or 0,
					MaxDistance = props.MaxDistance or 200,
					AlwaysOnTop = false,
					ClipsDescendants = true,
					ResetOnSpawn = false,
					Active = false,
					[1] = props.Render(),
				})
			)
		end
		return surfaces
	end, anchor)
	return function()
		stop()
		anchor:Destroy()
	end
end

return Plaque
