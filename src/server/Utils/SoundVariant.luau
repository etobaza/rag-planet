--!strict

local SoundVariant = {}

local random = Random.new()

function SoundVariant.Pick(source: Sound): Sound
	local variants: { Sound } = {}
	for _, child in source:GetChildren() do
		if child:IsA("Sound") then
			table.insert(variants, child)
		end
	end
	return if #variants > 0 then variants[random:NextInteger(1, #variants)] else source
end

function SoundVariant.Clone(source: Sound): Sound
	local pick = SoundVariant.Pick(source)
	local copy = source:Clone()
	for _, child in copy:GetChildren() do
		if child:IsA("Sound") then
			child:Destroy()
		end
	end
	copy.SoundId, copy.Volume = pick.SoundId, pick.Volume
	return copy
end

return SoundVariant
