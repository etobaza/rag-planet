--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Flash = { Highlight: Highlight, Start: number, Npc: Npc, Mint: boolean }

local Status = {}
local lightPool: { PointLight } = {}
local highlightPool: { Highlight } = {}
local flashes: { Flash } = {}
local made = { Light = 0, Highlight = 0 }
local caps = {
	Light = NpcLook.FireLights,
	Highlight = NpcLook.ShockLimit + NpcLook.BoneFlashLimit + 6,
}
local mintSeconds = { 0.3, 0.9 }
local boneParts: { [string]: string } = {
	LeftArm = "LeftLowerArm",
	RightArm = "RightLowerArm",
	LeftLeg = "LeftLowerLeg",
	RightLeg = "RightLowerLeg",
	Head = "Head",
	Torso = "UpperTorso",
}

local function newLight(): PointLight
	local light = Instance.new("PointLight")
	light.Color = NpcLook.FlameColor
	light.Brightness = 2
	light.Range = 12
	light.Shadows = false
	return light
end

local function newHighlight(): Highlight
	local highlight = Instance.new("Highlight")
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	return highlight
end

local function takeLight(): PointLight?
	local light = table.remove(lightPool)
	if light or made.Light >= caps.Light then
		return light
	end
	made.Light += 1
	return newLight()
end

local function takeHighlight(): Highlight?
	local highlight = table.remove(highlightPool)
	if highlight or made.Highlight >= caps.Highlight then
		return highlight
	end
	made.Highlight += 1
	return newHighlight()
end

local function giveHighlight(highlight: Highlight)
	highlight.Enabled = false
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = nil
	highlight.Parent = nil
	table.insert(highlightPool, highlight)
end

local function show(
	highlight: Highlight,
	adornee: Instance,
	color: Color3,
	outline: Color3,
	fill: number,
	edge: number
)
	highlight.FillColor = color
	highlight.OutlineColor = outline
	highlight.FillTransparency = fill
	highlight.OutlineTransparency = edge
	highlight.Adornee = adornee
	highlight.Parent = adornee
	highlight.Enabled = true
end

function Status.Blank(): Types.Status
	return {
		Burning = false,
		Frozen = false,
		Shocked = false,
		Zombie = false,
		Poison = 0,
		Scald = 0,
		Burnt = 0,
		Char = 0,
		MendUntil = 0,
		ThawUntil = 0,
		Light = nil,
		Flash = nil,
		FlashAt = 0,
	}
end

function Status.Set(npc: Npc, name: string, value: any, now: number)
	local status = npc.Status
	if name == "Burning" then
		status.Burning = value == true
	elseif name == "Frozen" then
		local frozen = value == true
		if status.Frozen and not frozen then
			status.ThawUntil = now + NpcLook.ThawShiver
		end
		status.Frozen = frozen
	elseif name == "Shocked" then
		status.Shocked = value == true
	elseif name == "Zombie" then
		status.Zombie = value == true
	elseif name == "Poison" then
		status.Poison = if type(value) == "number" then value elseif value == true then 50 else 0
	elseif name == "Scald" then
		status.Scald = if type(value) == "number" then value elseif value == true then 50 else 0
	end
end

function Status.Mend(npc: Npc, now: number)
	local status = npc.Status
	status.MendUntil = now + mintSeconds[1] + mintSeconds[2]
	status.Burnt, status.Char = 0, 0
	if npc.Tier < 1 then
		return
	end
	local highlight = takeHighlight()
	if highlight then
		show(highlight, npc.Model, NpcLook.MintColor, NpcLook.MintColor, 0.55, 0.3)
		table.insert(flashes, { Highlight = highlight, Start = now, Npc = npc, Mint = true })
	end
end

function Status.Active(npc: Npc, now: number): boolean
	local status = npc.Status
	return status.Burning
		or status.Shocked
		or now < status.MendUntil
		or status.Light ~= nil
		or status.Flash ~= nil
end

local function updateChar(npc: Npc, dt: number)
	local status = npc.Status
	if not status.Burning then
		return
	end
	status.Burnt += dt
	local level = 0
	for index, seconds in NpcLook.CharSeconds do
		if status.Burnt >= seconds then
			level = index
		end
	end
	status.Char = level
end

local function attachLight(npc: Npc, on: boolean)
	local status = npc.Status
	local light = status.Light
	if not on and light then
		light.Parent = nil
		table.insert(lightPool, light)
		status.Light = nil
	elseif on and not light then
		local taken = takeLight()
		if taken then
			taken.Parent = npc.Torso
			status.Light = taken
		end
	end
end

local function attachFlash(npc: Npc, on: boolean, now: number)
	local status = npc.Status
	local flash = status.Flash
	if not on and flash then
		giveHighlight(flash)
		status.Flash = nil
	elseif on and not flash then
		local taken = takeHighlight()
		if taken then
			show(taken, npc.Model, Color3.fromRGB(225, 240, 255), NpcLook.ArcColor, 0.35, 0.15)
			status.Flash = taken
			status.FlashAt = now
		end
	elseif on and flash and now >= status.FlashAt then
		status.FlashAt = now + NpcLook.ArcInterval
		flash.FillTransparency = if flash.FillTransparency < 0.7 then 0.95 else 0.35
	end
end

function Status.Step(npc: Npc, now: number, dt: number, lit: boolean)
	local status = npc.Status
	local visible = npc.Tier >= 1 and npc.Fade.Value < 1
	updateChar(npc, dt)
	attachLight(npc, status.Burning and visible and lit)
	attachFlash(npc, status.Shocked and visible, now)
end

function Status.BoneFlash(npc: Npc, limb: string, now: number)
	local part = npc.Parts[boneParts[limb] or ""]
	local highlight = part and takeHighlight()
	if not part or not highlight then
		return
	end
	show(highlight, part, NpcLook.BoneColor, NpcLook.BoneColor, 0.5, 0.15)
	table.insert(flashes, { Highlight = highlight, Start = now, Npc = npc, Mint = false })
end

local function fadeOut(highlight: Highlight, fill: number, edge: number, alpha: number): boolean
	if alpha >= 1 then
		return false
	end
	highlight.FillTransparency = fill + alpha * (1 - fill)
	highlight.OutlineTransparency = edge + alpha * (1 - edge)
	return true
end

local function stepFlash(flash: Flash, now: number): boolean
	local elapsed = now - flash.Start
	local highlight = flash.Highlight
	if flash.Mint then
		local fading = elapsed - mintSeconds[1]
		return fading < 0 or fadeOut(highlight, 0.55, 0.3, fading / mintSeconds[2])
	end
	local timing = NpcLook.BoneFlash
	if elapsed < timing[1] then
		highlight.Enabled = elapsed < timing[1] / 3 or elapsed > timing[1] * 2 / 3
		return true
	end
	highlight.Enabled = true
	local fading = elapsed - timing[1] - timing[2]
	return fading < 0 or fadeOut(highlight, 0.5, 0.15, fading / timing[3])
end

function Status.StepFlashes(now: number)
	for index = #flashes, 1, -1 do
		local flash = flashes[index]
		if not stepFlash(flash, now) then
			giveHighlight(flash.Highlight)
			flashes[index] = flashes[#flashes]
			flashes[#flashes] = nil
		end
	end
end

function Status.Xray(npc: Npc): { Highlight }
	local list = {}
	local main = takeHighlight()
	if main then
		main.DepthMode = Enum.HighlightDepthMode.Occluded
		show(main, npc.Model, NpcLook.XrayColor, NpcLook.XrayColor, 0.82, 0.15)
		table.insert(list, main)
	end
	for index, limb in { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
		local part = npc.Parts[boneParts[limb]]
		local glow = if string.sub(npc.Limbs, index, index) == "b" and part then takeHighlight() else nil
		if glow and part then
			glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			show(glow, part, NpcLook.BoneColor, NpcLook.BoneColor, 0.5, 0.15)
			table.insert(list, glow)
		end
	end
	return list
end

function Status.Glow(adornee: Instance, color: Color3, fill: number, edge: number, top: boolean): Highlight?
	local highlight = takeHighlight()
	if highlight then
		highlight.DepthMode = if top
			then Enum.HighlightDepthMode.AlwaysOnTop
			else Enum.HighlightDepthMode.Occluded
		show(highlight, adornee, color, color, fill, edge)
	end
	return highlight
end

function Status.Dim(highlight: Highlight)
	giveHighlight(highlight)
end

function Status.Return(list: { Highlight })
	for _, highlight in list do
		giveHighlight(highlight)
	end
	table.clear(list)
end

function Status.Clear(npc: Npc)
	attachLight(npc, false)
	attachFlash(npc, false, 0)
	for index = #flashes, 1, -1 do
		local flash = flashes[index]
		if flash.Npc == npc then
			giveHighlight(flash.Highlight)
			flashes[index] = flashes[#flashes]
			flashes[#flashes] = nil
		end
	end
end

function Status.Destroy()
	for _, light in lightPool do
		light:Destroy()
	end
	for _, highlight in highlightPool do
		highlight:Destroy()
	end
	table.clear(lightPool)
	table.clear(highlightPool)
	table.clear(flashes)
	made.Light, made.Highlight = 0, 0
end

return Status
