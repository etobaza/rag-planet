--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InnardParts = require(ReplicatedStorage.Sandbox.InnardParts)
local Innards = require(ReplicatedStorage.Sandbox.Innards)
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Status = require(script.Parent.Status)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Item = { Part: BasePart, Slot: number, Mesh: string, Level: number, Hot: boolean, Glow: Highlight? }
type Entry = {
	Host: string,
	Limb: BasePart,
	Items: { Item },
	Flashing: boolean,
	Start: number,
	Outline: Highlight?,
}
type View = {
	Npc: Npc,
	Scan: boolean,
	Entries: { [string]: Entry },
	Quiet: number,
	Ended: { [string]: number },
}

local Internals = {}
local tune = NpcLook.Xray
local views: { [Npc]: View } = {}
local codes: { [Npc]: string } = setmetatable({}, { __mode = "k" }) :: any
local flashing: { { View: View, Entry: Entry } } = {}
local holder: Folder? = nil
local enabled = true
local low = false
local white = Color3.new(1, 1, 1)
local levels: { [string]: number } = { ["."] = 0, h = 0, b = 1, s = 2 }
local bones: { [string]: { number } } = {}
for index, slot in Innards.Slots do
	if slot.Kind == "Bone" then
		local list = bones[slot.Host] or {}
		bones[slot.Host] = list
		table.insert(list, index)
	end
end

local function folder(): Folder
	local existing = holder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = "SandboxInternals"
	made.Parent = workspace
	holder = made
	return made
end

local function codeOf(npc: Npc): string
	local text = npc.Model:GetAttribute("Anatomy")
	return if type(text) == "string" then text else ""
end

local function tint(slot: Innards.Slot, code: string): Color3
	local level = levels[code] or 0
	if level == 0 or Innards.Mesh(slot.Piece, code) ~= slot.Piece then
		return white
	end
	return if level >= 2 then NpcLook.XrayShattered else NpcLook.XrayBroken
end

local function seat(npc: Npc, limb: BasePart, index: number, code: string): Item
	local slot = Innards.Slots[index]
	local part, offset, mesh = InnardParts.Make(slot, npc.Scale, code)
	part.Color = tint(slot, code)
	part.CFrame = limb.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part
	weld.Part1 = limb
	weld.Parent = part
	part.Parent = folder()
	return { Part = part, Slot = index, Mesh = mesh, Level = levels[code] or 0, Hot = false, Glow = nil }
end

local function dim(item: Item)
	if item.Glow then
		Status.Dim(item.Glow)
		item.Glow = nil
	end
end

local function fill(view: View, entry: Entry, code: string)
	local list = bones[entry.Host]
	if not list then
		return
	end
	for position, index in list do
		local state = Innards.Read(code, index)
		local slot = Innards.Slots[index]
		local item = entry.Items[position]
		if not item or item.Mesh ~= Innards.Mesh(slot.Piece, state) then
			if item then
				dim(item)
				item.Part:Destroy()
			end
			entry.Items[position] = seat(view.Npc, entry.Limb, index, state)
		elseif item.Level ~= (levels[state] or 0) then
			item.Level = levels[state] or 0
			item.Part.Color = tint(slot, state)
		end
	end
end

local function rest(view: View, entry: Entry): number
	local fade = view.Npc.Fade
	local base = fade.Value
	if fade.Xray then
		base = math.max(base, if entry.Host == "Head" then tune.HeadGlass else tune.Glass)
	end
	return base
end

local function close(view: View, host: string)
	local entry = view.Entries[host]
	if not entry then
		return
	end
	view.Entries[host] = nil
	for _, item in entry.Items do
		dim(item)
		item.Part:Destroy()
	end
	if entry.Outline then
		Status.Dim(entry.Outline)
		entry.Outline = nil
	end
	if entry.Limb.Parent then
		entry.Limb.LocalTransparencyModifier = rest(view, entry)
	end
	if next(view.Entries) == nil and not view.Scan then
		views[view.Npc] = nil
	end
end

local function viewOf(npc: Npc): View
	local view = views[npc]
	if not view then
		local made: View = { Npc = npc, Scan = false, Entries = {}, Quiet = 0, Ended = {} }
		views[npc] = made
		return made
	end
	return view
end

local function entryOf(view: View, host: string): Entry?
	local entry = view.Entries[host]
	if entry then
		return entry
	end
	local limb = view.Npc.Parts[host]
	if not limb or limb.Parent ~= view.Npc.Model or not bones[host] then
		return nil
	end
	local made: Entry = { Host = host, Limb = limb, Items = {}, Flashing = false, Start = 0, Outline = nil }
	view.Entries[host] = made
	return made
end

local function busy(view: View): boolean
	for _, entry in view.Entries do
		if entry.Flashing then
			return true
		end
	end
	return false
end

local function bodies(): number
	local seen: { [View]: boolean } = {}
	local count = 0
	for _, flash in flashing do
		if not seen[flash.View] then
			seen[flash.View] = true
			count += 1
		end
	end
	return count
end

local function glow(entry: Entry)
	for _, item in entry.Items do
		if item.Level > 0 then
			item.Part.Material = Enum.Material.Neon
			item.Hot = true
			local lit = item.Glow
			if lit then
				lit.FillTransparency, lit.OutlineTransparency = 0.5, 0.2
			else
				item.Glow = Status.Glow(item.Part, NpcLook.BoneColor, 0.5, 0.2, true)
			end
		end
	end
end

local function flash(view: View, host: string, code: string, now: number)
	local npc = view.Npc
	if npc.Tier < 1 or npc.Fade.Value >= 0.99 then
		return
	end
	if busy(view) then
		local ended = view.Ended[host]
		if ended and now - ended < tune.Quiet then
			return
		end
	elseif bodies() >= tune.Bodies or now < view.Quiet then
		return
	end
	local entry = entryOf(view, host)
	if not entry then
		return
	end
	fill(view, entry, code)
	entry.Start = now
	glow(entry)
	if not entry.Flashing then
		entry.Flashing = true
		table.insert(flashing, { View = view, Entry = entry })
		if not view.Scan and not low and not entry.Outline then
			entry.Outline = Status.Glow(entry.Limb, NpcLook.XrayColor, 0.82, 0.15, false)
		end
	end
end

local function ease(t: number): number
	local clamped = math.clamp(t, 0, 1)
	return 1 - (1 - clamped) * (1 - clamped)
end

function Internals.Step(now: number)
	for index = #flashing, 1, -1 do
		local view, entry = flashing[index].View, flashing[index].Entry
		local age = now - entry.Start
		local fading = ease((age - tune.Blink - tune.Hold) / tune.Fade)
		local gone = age >= tune.Blink + tune.Hold + tune.Fade or not entry.Limb.Parent
		for _, item in entry.Items do
			if item.Hot and age >= tune.Hot then
				item.Hot = false
				item.Part.Material = Enum.Material.SmoothPlastic
			end
			local lit = item.Glow
			if lit and fading > 0 and not view.Scan then
				lit.FillTransparency = 0.5 + 0.5 * fading
				lit.OutlineTransparency = 0.2 + 0.8 * fading
			end
		end
		if not view.Scan and entry.Limb.Parent then
			local glass = tune.Peak + (tune.Glass - tune.Peak) * ease(age / tune.Blink)
			if entry.Host == "Head" then
				glass = tune.HeadGlass
			else
				glass *= 1 - fading
			end
			entry.Limb.LocalTransparencyModifier = math.max(glass, rest(view, entry))
			local outline = entry.Outline
			if outline then
				outline.FillTransparency = 0.82 + 0.18 * fading
				outline.OutlineTransparency = 0.15 + 0.85 * fading
			end
		end
		if gone then
			table.remove(flashing, index)
			entry.Flashing = false
			view.Ended[entry.Host] = now
			for _, item in entry.Items do
				dim(item)
			end
			if view.Scan and entry.Limb.Parent then
				entry.Limb.LocalTransparencyModifier = rest(view, entry)
			else
				close(view, entry.Host)
			end
			if not busy(view) then
				view.Quiet = now + tune.Quiet
			end
		end
	end
end

function Internals.Xray(npc: Npc, on: boolean)
	if on and enabled then
		local view = viewOf(npc)
		view.Scan = true
		local code = codeOf(npc)
		for host in bones do
			local entry = entryOf(view, host)
			if entry then
				fill(view, entry, code)
			end
		end
		return
	end
	local view = views[npc]
	if not view then
		return
	end
	view.Scan = false
	for host, entry in table.clone(view.Entries) do
		if not entry.Flashing then
			close(view, host)
		end
	end
	if next(view.Entries) == nil then
		views[npc] = nil
	end
end

function Internals.Note(npc: Npc)
	codes[npc] = codeOf(npc)
end

function Internals.Refresh(npc: Npc, now: number)
	local code = codeOf(npc)
	local before = codes[npc] or code
	codes[npc] = code
	if not enabled or code == before then
		return
	end
	local view = views[npc]
	if view then
		for _, entry in view.Entries do
			fill(view, entry, code)
		end
	end
	local broke: { [string]: boolean } = {}
	for host, list in bones do
		for _, index in list do
			local level = levels[Innards.Read(code, index)] or 0
			if level > (levels[Innards.Read(before, index)] or 0) then
				broke[host] = true
			end
		end
	end
	for host in broke do
		flash(viewOf(npc), host, code, now)
	end
	local opened = views[npc]
	if opened and next(opened.Entries) == nil and not opened.Scan then
		views[npc] = nil
	end
end

function Internals.Forget(npc: Npc)
	local view = views[npc]
	if not view then
		return
	end
	view.Scan = false
	for index = #flashing, 1, -1 do
		if flashing[index].View == view then
			flashing[index].Entry.Flashing = false
			table.remove(flashing, index)
		end
	end
	for host in table.clone(view.Entries) do
		close(view, host)
	end
	views[npc] = nil
end

function Internals.Clear()
	local list: { Npc } = {}
	for npc in views do
		table.insert(list, npc)
	end
	for _, npc in list do
		Internals.Forget(npc)
	end
	local existing = holder
	if existing then
		existing:Destroy()
		holder = nil
	end
end

function Internals.Enable(on: boolean, lowMode: boolean)
	enabled, low = on, lowMode
	if not on then
		Internals.Clear()
	end
end

function Internals.Enabled(): boolean
	return enabled
end

return Internals
