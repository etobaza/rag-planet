--!strict

local Lighting = game:GetService("Lighting")

export type Look = {
	Tint: Color3,
	Brightness: number,
	Contrast: number,
	Saturation: number,
	Density: number,
	Haze: number,
	Air: Color3?,
}

local Grade = {}

local white = Color3.new(1, 1, 1)
local neutral: Look = table.freeze({
	Tint = white,
	Brightness = 0,
	Contrast = 0,
	Saturation = 0,
	Density = 0,
	Haze = 0,
})

local function look(
	tint: Color3,
	brightness: number,
	contrast: number,
	saturation: number,
	density: number,
	haze: number,
	air: Color3?
): Look
	return table.freeze({
		Tint = tint,
		Brightness = brightness,
		Contrast = contrast,
		Saturation = saturation,
		Density = density,
		Haze = haze,
		Air = air,
	})
end

Grade.Moods = table.freeze({
	Smoke = look(Color3.fromRGB(214, 200, 186), -0.06, 0.12, -0.18, 0.06, 0.5, Color3.fromRGB(120, 110, 104)),
	Void = look(Color3.fromRGB(196, 184, 230), -0.14, 0.28, -0.45, 0.1, 0.6, Color3.fromRGB(40, 30, 60)),
	Disco = look(Color3.fromRGB(255, 220, 255), -0.08, 0.18, 0.45, 0, 0),
	Overcast = look(Color3.fromRGB(206, 208, 216), -0.08, 0.04, -0.14, 0.12, 0.8),
	Ember = look(Color3.fromRGB(255, 196, 150), 0, 0.1, 0.1, 0.07, 0.6, Color3.fromRGB(230, 120, 60)),
	Frost = look(Color3.fromRGB(205, 228, 255), 0.05, 0.08, -0.38, 0.14, 1, Color3.fromRGB(200, 225, 245)),
	Nuke = look(Color3.fromRGB(255, 206, 160), -0.04, 0.2, -0.22, 0.08, 0.7, Color3.fromRGB(220, 150, 100)),
	Storm = look(Color3.fromRGB(176, 186, 204), -0.12, 0.06, -0.14, 0.08, 0.5, Color3.fromRGB(110, 120, 140)),
	Space = look(Color3.fromRGB(214, 218, 255), -0.04, 0.12, -0.2, -0.05, 0),
	Toxic = look(Color3.fromRGB(196, 232, 172), -0.1, 0.08, -0.28, 0.08, 0.5, Color3.fromRGB(120, 150, 90)),
	Party = look(Color3.fromRGB(186, 194, 255), -0.24, 0.16, 0.12, 0, 0),
	Quake = look(Color3.fromRGB(232, 214, 186), -0.03, 0.1, -0.12, 0.07, 0.6, Color3.fromRGB(176, 150, 120)),
	Wave = look(Color3.fromRGB(196, 222, 236), -0.04, 0.06, -0.08, 0.15, 1, Color3.fromRGB(140, 180, 200)),
	Siren = look(Color3.fromRGB(255, 214, 206), -0.02, 0.1, -0.05, 0, 0),
	Dusk = look(Color3.fromRGB(255, 212, 190), -0.04, 0.08, 0.02, 0.06, 0.7, Color3.fromRGB(236, 176, 152)),
	Day = look(Color3.fromRGB(250, 252, 255), 0.08, 0.04, 0.08, -0.06, -0.5),
	Night = look(Color3.fromRGB(150, 170, 230), -0.32, 0.12, -0.3, 0.05, 0.5, Color3.fromRGB(30, 40, 70)),
	Rain = look(Color3.fromRGB(200, 210, 224), -0.08, 0.02, -0.12, 0.22, 1.4, Color3.fromRGB(150, 160, 175)),
	Fog = look(Color3.fromRGB(220, 222, 226), 0, -0.04, -0.16, 0.1, 0.6, Color3.fromRGB(200, 200, 205)),
	Wind = look(Color3.fromRGB(240, 232, 220), 0, 0.04, -0.04, 0.06, 0.6),
	Snow = look(Color3.fromRGB(226, 236, 255), 0.06, 0.02, -0.22, 0.08, 0.6, Color3.fromRGB(225, 232, 245)),
} :: { [string]: Look })

type Layer = { Look: Look, Weight: number, Order: number }

local layers: { [string]: Layer } = {}
local flashColor = white
local flash = 0
local flashDecay = 1
local effect: ColorCorrectionEffect? = nil
local air: Atmosphere? = nil
local written: { Density: number, Haze: number, Color: Color3 }? = nil
local base: { Density: number, Haze: number, Color: Color3 }? = nil
local lastKey = ""
local dirty = false
local lastReach = -1
local nudgeAt = 0

function Grade.Set(name: string, mood: Look?, weight: number, order: number)
	local layer = layers[name]
	if not mood or weight <= 0.001 then
		if layer then
			layers[name] = nil
			dirty = true
		end
		return
	end
	if layer then
		if layer.Look ~= mood or math.abs(layer.Weight - weight) > 1e-3 or layer.Order ~= order then
			layer.Look, layer.Weight, layer.Order = mood, weight, order
			dirty = true
		end
	else
		layers[name] = { Look = mood, Weight = weight, Order = order }
		dirty = true
	end
end

function Grade.Flash(color: Color3, strength: number, decay: number)
	if strength >= flash then
		flashColor, flash, flashDecay = color, strength, decay
		dirty = true
	end
end

function Grade.Active(): boolean
	return next(layers) ~= nil or flash > 0 or written ~= nil
end

local function mix(total: Look, item: Look, weight: number): Look
	return {
		Tint = total.Tint:Lerp(item.Tint, weight),
		Brightness = total.Brightness + item.Brightness * weight,
		Contrast = total.Contrast + item.Contrast * weight,
		Saturation = total.Saturation + item.Saturation * weight,
		Density = total.Density + item.Density * weight,
		Haze = total.Haze + item.Haze * weight,
		Air = if item.Air then (total.Air or item.Air):Lerp(item.Air, weight) else total.Air,
	}
end

local function compose(): (Look, number)
	local ordered: { Layer } = {}
	for _, layer in layers do
		table.insert(ordered, layer)
	end
	table.sort(ordered, function(a, b)
		return a.Order < b.Order
	end)
	local total: Look = neutral
	local airWeight = 0
	for _, layer in ordered do
		local weight = math.min(layer.Weight, 1)
		total = mix(total, layer.Look, weight)
		if layer.Look.Air then
			airWeight = math.max(airWeight, weight)
		end
	end
	return total, airWeight
end

local function correction(): ColorCorrectionEffect
	local current = effect
	if current and current.Parent then
		return current
	end
	local made = Instance.new("ColorCorrectionEffect")
	made.Name = "EventGrade"
	made.Parent = Lighting
	effect = made
	return made
end

local function nudge(total: Look, airWeight: number)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere ~= air then
		air, written, base = atmosphere, nil, nil
	end
	if not atmosphere then
		return
	end
	local current = { Density = atmosphere.Density, Haze = atmosphere.Haze, Color = atmosphere.Color }
	local mine = written
	if
		not mine
		or math.abs(mine.Density - current.Density) > 1e-4
		or math.abs(mine.Haze - current.Haze) > 1e-4
		or mine.Color ~= current.Color
	then
		base = current
	end
	local origin = base :: { Density: number, Haze: number, Color: Color3 }
	local idle = math.abs(total.Density) < 1e-3 and math.abs(total.Haze) < 1e-3 and airWeight <= 0
	if idle then
		if mine then
			atmosphere.Density, atmosphere.Haze, atmosphere.Color = origin.Density, origin.Haze, origin.Color
			written = nil
		end
		return
	end
	local density = math.clamp(origin.Density + total.Density, 0, 1)
	local haze = math.clamp(origin.Haze + total.Haze, 0, 10)
	local color = if total.Air then origin.Color:Lerp(total.Air, airWeight * 0.85) else origin.Color
	atmosphere.Density, atmosphere.Haze, atmosphere.Color = density, haze, color
	written = { Density = atmosphere.Density, Haze = atmosphere.Haze, Color = atmosphere.Color }
end

function Grade.Step(dt: number, reach: number)
	local now = os.clock()
	local mine, atmosphere = written, air
	local rewritten = mine ~= nil
		and atmosphere ~= nil
		and (atmosphere.Density ~= mine.Density or atmosphere.Haze ~= mine.Haze)
	if flash > 0 or rewritten or math.abs(reach - lastReach) > 1e-3 then
		dirty = true
	end
	if not dirty and now < nudgeAt then
		return
	end
	dirty, lastReach, nudgeAt = false, reach, now + 0.25
	debug.profilebegin("Sandbox Events Grade")
	flash = math.max(0, flash - dt * flashDecay)
	local total, airWeight = compose()
	local scaled = mix(neutral, total, reach)
	scaled.Air = total.Air
	if flash > 0 then
		scaled.Tint = scaled.Tint:Lerp(flashColor, math.min(1, flash))
		scaled.Brightness += flash * 0.9
		scaled.Contrast -= flash * 0.2
	end
	local key = string.format(
		"%s|%.3f|%.3f|%.3f",
		scaled.Tint:ToHex(),
		scaled.Brightness,
		scaled.Contrast,
		scaled.Saturation
	)
	if key ~= lastKey then
		lastKey = key
		local grade = correction()
		grade.TintColor = scaled.Tint
		grade.Brightness = scaled.Brightness
		grade.Contrast = scaled.Contrast
		grade.Saturation = scaled.Saturation
		grade.Enabled = key ~= "ffffff|0.000|0.000|0.000"
	end
	nudge(scaled, airWeight * reach)
	debug.profileend()
end

function Grade.Clear()
	table.clear(layers)
	flash = 0
	local atmosphere = air
	if atmosphere and written and base then
		atmosphere.Density, atmosphere.Haze, atmosphere.Color = base.Density, base.Haze, base.Color
	end
	written, base, air = nil, nil, nil
	dirty, lastReach, nudgeAt = false, -1, 0
	if effect then
		effect:Destroy()
		effect = nil
	end
	lastKey = ""
end

return Grade
