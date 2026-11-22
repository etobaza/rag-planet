--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local create = Vide.create
local SurfaceArt = {}
local groups: { [number]: string } = {}
local facades: { [string]: SurfaceGui } = {}

local function windows(n: number, cols: number, rows: number): string
	local palette = { "#DEB785", "#6C717A", "#995F43", "#414C5A", "#556575", "#9DA1A1" }
	local key = math.floor(n * 6) * 1000 + rows * 10 + cols
	if groups[key] then
		return groups[key]
	end
	local random = Random.new(math.floor(n * 65535))
	local lines: { string } = {}
	for y = 1, rows do
		local line: { string } = {}
		for _ = 1, cols do
			local value = random:NextNumber()
			if value < 0.45 then
				table.insert(line, " ")
			else
				local color = palette[if value > 0.87 then 1 else random:NextInteger(2, #palette)]
				table.insert(line, `<font color="{color}">▪</font>`)
			end
		end
		lines[y] = table.concat(line)
	end
	local grid = table.concat(lines, "\n")
	groups[key] = grid
	return grid
end

function SurfaceArt.Windows(part: Part, n: number)
	local cols = 8
	local rows = math.clamp(math.round(part.Size.Y / 120) * 8, 8, 48)
	local grid = windows(n, cols, rows)
	local template = facades[grid]
	if not template then
		template = create("SurfaceGui")({
			Name = "OfficeWindows",
			LightInfluence = 0.25,
			Brightness = 1.25,
			MaxDistance = 3400,
			Active = false,
			CanvasSize = Vector2.new(cols * 10, rows * 19),
			SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
			[1] = {
				create("TextLabel")({
					Name = "Windows",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.Code,
					TextSize = 16,
					LineHeight = 1,
					Text = grid,
					RichText = true,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
				}),
			},
		})
		facades[grid] = template
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local surface = template:Clone()
		surface.Face = face
		surface.Parent = part
	end
end

export type Strip = { Frame: Frame, Gradient: UIGradient }
function SurfaceArt.Disc(plate: Part): (buffer, number) -> ()
	local rows, divisions, samples = 106, 5, 15
	local strips: { Strip } = {}
	local deadline = os.clock() + 0.0008
	local layer = create("SurfaceGui")({
		Name = "EarthAlbedo",
		Adornee = plate,
		Face = Enum.NormalId.Front,
		Active = false,
		LightInfluence = 0,
		Brightness = 1.15,
		CanvasSize = Vector2.new(1024, 1024),
		Parent = plate,
	})
	for y = 0, rows - 1 do
		for x = 0, divisions - 1 do
			local gradient = create("UIGradient")({})
			local frame = create("Frame")({
				Name = "LatitudeStrip",
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				Position = UDim2.fromScale(x / divisions, y / rows),
				Size = UDim2.new(1 / divisions, 1, 1 / rows, 1),
				Parent = layer,
				[1] = { gradient },
			})
			table.insert(strips, { Frame = frame, Gradient = gradient })
		end
		if os.clock() >= deadline then
			task.wait()
			deadline = os.clock() + 0.0008
		end
	end
	return function(pixels: buffer, side: number)
		local slice = os.clock() + 0.0008
		for index, strip in strips do
			local row = math.floor((index - 1) / divisions)
			local col = (index - 1) % divisions
			local y = math.min(side - 1, math.floor((row + 0.5) / rows * side))
			local colors: { ColorSequenceKeypoint } = {}
			local alphas: { NumberSequenceKeypoint } = {}
			local visible = false
			for i = 0, samples do
				local t = i / samples
				local x = math.min(side - 1, math.floor((col + t) / divisions * side))
				local at = 4 * (y * side + x)
				local a = buffer.readu8(pixels, at + 3)
				if a > 0 then
					visible = true
				end
				table.insert(
					colors,
					ColorSequenceKeypoint.new(
						t,
						Color3.fromRGB(
							buffer.readu8(pixels, at),
							buffer.readu8(pixels, at + 1),
							buffer.readu8(pixels, at + 2)
						)
					)
				)
				table.insert(alphas, NumberSequenceKeypoint.new(t, 1 - a / 255))
			end
			strip.Frame.Visible = visible
			if visible then
				strip.Gradient.Color = ColorSequence.new(colors)
				strip.Gradient.Transparency = NumberSequence.new(alphas)
			end
			if os.clock() >= slice then
				task.wait()
				slice = os.clock() + 0.0008
			end
		end
	end
end

return SurfaceArt
