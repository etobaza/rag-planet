--!strict

local Anatomy = require("./Anatomy")
local AnatomyRig = require("./AnatomyRig")

export type Slot = {
	Name: string,
	Piece: string,
	Host: string,
	Kind: string,
	Flip: boolean,
	Wear: boolean,
	Tissues: { string },
}

export type Source = {
	Bones: { [string]: number },
	Wounds: { { Part: string, Tissue: string, Closed: boolean } },
	HeartStopped: boolean,
	HeartTorn: boolean,
	Lungs: number,
	SpineUpper: boolean,
	SpineLower: boolean,
	Gut: number,
}

local Innards = {
	Ok = ".",
	Hurt = "h",
	Bad = "b",
	Shattered = "s",
	Shatter = 2.5,
	Sore = 0.5,
}

local slots: { Slot } = {}
local shards: { string } = {}
local names: { string } = {}
for name in AnatomyRig do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	local piece = AnatomyRig[name]
	if piece.Kind == "Shard" then
		table.insert(shards, name)
	elseif piece.Kind == "Variant" then
		continue
	elseif piece.Sided then
		for _, side in { "Left", "Right" } do
			table.insert(slots, {
				Name = side .. name,
				Piece = name,
				Host = side .. piece.Host,
				Kind = piece.Kind,
				Flip = side == "Left",
				Wear = piece.Wear,
				Tissues = piece.Tissues,
			})
		end
	else
		table.insert(slots, {
			Name = name,
			Piece = name,
			Host = piece.Host,
			Kind = piece.Kind,
			Flip = false,
			Wear = piece.Wear,
			Tissues = piece.Tissues,
		})
	end
end

Innards.Slots = table.freeze(slots)
Innards.Shards = table.freeze(shards)

local function worse(a: string, b: string): string
	local order = { ["."] = 0, h = 1, b = 2, s = 3 }
	return if (order[b] or 0) > (order[a] or 0) then b else a
end

local function bone(source: Source, part: string): string
	local segment = Anatomy.Get(part)
	local wear = source.Bones[part] or 0
	if not segment or wear <= 0 then
		return Innards.Ok
	elseif wear >= segment.Bone * Innards.Shatter then
		return Innards.Shattered
	elseif wear >= segment.Bone then
		return Innards.Bad
	elseif wear >= segment.Bone * Innards.Sore then
		return Innards.Hurt
	end
	return Innards.Ok
end

function Innards.Encode(source: Source): string
	local open: { [string]: number } = {}
	for _, wound in source.Wounds do
		if not wound.Closed then
			local key = wound.Part .. "/" .. wound.Tissue
			open[key] = (open[key] or 0) + 1
		end
	end
	local codes = table.create(#slots)
	for index, slot in slots do
		local code = if slot.Wear then bone(source, slot.Host) else Innards.Ok
		for _, tissue in slot.Tissues do
			local count = open[slot.Host .. "/" .. tissue] or 0
			if count >= 2 then
				code = worse(code, Innards.Bad)
			elseif count == 1 then
				code = worse(code, Innards.Hurt)
			end
		end
		local piece = slot.Piece
		local lung = piece == "LeftLung" or piece == "RightLung"
		local failing = (piece == "Heart" and (source.HeartStopped or source.HeartTorn))
			or (piece == "SpineUpper" and source.SpineUpper)
			or (piece == "SpineLower" and source.SpineLower)
			or (lung and source.Lungs >= 2)
		if failing then
			code = worse(code, Innards.Bad)
		elseif piece == "Gut" and source.Gut > 0 then
			code = worse(code, Innards.Hurt)
		end
		codes[index] = code
	end
	return table.concat(codes)
end

function Innards.Mesh(piece: string, code: string): string
	local suffix = if code == Innards.Shattered then "Shatter" elseif code == Innards.Bad then "Broken" else ""
	local name = piece .. suffix
	return if suffix ~= "" and AnatomyRig[name] then name else piece
end

function Innards.Read(text: string?, index: number): string
	if not text or index > #text then
		return Innards.Ok
	end
	return string.sub(text, index, index)
end

return table.freeze(Innards)
