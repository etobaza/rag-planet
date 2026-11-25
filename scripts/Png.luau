--!strict

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Png = {}

local crcTable = table.create(256, 0)
for index = 0, 255 do
	local value = index
	for _ = 1, 8 do
		value = if bit32.band(value, 1) == 1
			then bit32.bxor(0xEDB88320, bit32.rshift(value, 1))
			else bit32.rshift(value, 1)
	end
	crcTable[index + 1] = value
end

local function chunk(kind: string, data: string): string
	local body = kind .. data
	local crc = 0xFFFFFFFF
	for at = 1, #body do
		crc = bit32.bxor(
			crcTable[bit32.band(bit32.bxor(crc, string.byte(body, at)), 255) + 1],
			bit32.rshift(crc, 8)
		)
	end
	return string.pack(">I4", #data) .. body .. string.pack(">I4", bit32.bxor(crc, 0xFFFFFFFF))
end

function Png.Save(width: number, height: number, pixels: buffer, path: string)
	local stride = width * 3 + 1
	local raw = buffer.create(stride * height)
	for row = 0, height - 1 do
		buffer.copy(raw, row * stride + 1, pixels, row * width * 3, width * 3)
	end
	local header = string.pack(">I4I4BBBBB", width, height, 8, 2, 0, 0, 0)
	local packed = serde.compress("zlib", buffer.tostring(raw))
	if not fs.isDir(".cache") then
		fs.writeDir(".cache")
	end
	fs.writeFile(path, "\137PNG\r\n\26\n" .. chunk("IHDR", header) .. chunk("IDAT", packed) .. chunk("IEND", ""))
end

return Png
