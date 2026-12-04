--!strict

local Multiplayer = require("../Config/Multiplayer")

local Code = {}

local alphabet = Multiplayer.CodeAlphabet
local length = Multiplayer.CodeLength
local base = #alphabet
local hexDigits = 12

local function hex(id: string): string
	return (string.upper((string.gsub(id, "%X", ""))))
end

function Code.Normalize(text: string): string?
	local code = string.upper((string.gsub(text, "[%s%-]", "")))
	if #code ~= length then
		return nil
	end
	for index = 1, length do
		if not string.find(alphabet, string.sub(code, index, index), 1, true) then
			return nil
		end
	end
	return code
end

function Code.FromId(id: string): string?
	local digits = hex(id)
	if #digits < hexDigits then
		return nil
	end
	local value = tonumber(string.sub(digits, 1, hexDigits), 16)
	if not value then
		return nil
	end
	local symbols = table.create(length)
	for index = length, 1, -1 do
		local digit = value % base
		symbols[index] = string.sub(alphabet, digit + 1, digit + 1)
		value = (value - digit) / base
	end
	return table.concat(symbols)
end

function Code.SameId(first: string, second: string): boolean
	local digits = hex(first)
	return digits ~= "" and digits == hex(second)
end

function Code.Spaced(code: string): string
	local half = length // 2
	return string.sub(code, 1, half) .. " " .. string.sub(code, half + 1)
end

return table.freeze(Code)
