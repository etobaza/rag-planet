--!strict

local Multiplayer = require("../Config/Multiplayer")
local Code = require("./Code")

export type Record = {
	Id: string,
	Server: string,
	Code: string,
	Host: number,
	HostName: string,
	Region: string,
	Flags: number,
	Count: number,
	Started: number,
}

export type Row = {
	Code: string,
	HostName: string,
	Region: string,
	Count: number,
	Flags: number,
	Age: number,
}

type Order = (first: Row, second: Row, place: string) -> boolean?

local Directory = {}

local codeLength = Multiplayer.CodeLength
local maxPlayers = Multiplayer.MaxPlayers
local largestId = 2 ^ 53
local idLength = 64
local rowBytes = codeLength + 9

local function clip(name: string): string
	local characters = utf8.len(name)
	if not characters then
		return ""
	elseif characters <= Multiplayer.NameLength then
		return name
	end
	return string.sub(name, 1, (utf8.offset(name, Multiplayer.NameLength + 1) :: number) - 1)
end

local function whole(value: any, low: number, high: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

local function id(value: any): boolean
	return type(value) == "string" and #value <= idLength
end

local function region(value: any): boolean
	return value == "" or (type(value) == "string" and string.match(value, "^%u%u$") ~= nil)
end

local function named(value: any): boolean
	local code = value.Code
	return id(value.Id)
		and id(value.Server)
		and type(value.HostName) == "string"
		and region(value.Region)
		and type(code) == "string"
		and Code.Normalize(code) == code
end

local function counted(value: any): boolean
	return whole(value.Host, 0, largestId)
		and whole(value.Flags, 0, Multiplayer.Mask)
		and whole(value.Count, 0, 255)
		and whole(value.Started, 0, largestId)
end

function Directory.Has(flags: number, name: string): boolean
	return bit32.btest(flags, Multiplayer.Bits[name])
end

function Directory.Record(value: any): Record?
	if type(value) ~= "table" or not named(value) or not counted(value) then
		return nil
	end
	return {
		Id = value.Id,
		Server = value.Server,
		Code = value.Code,
		Host = value.Host,
		HostName = clip(value.HostName),
		Region = value.Region,
		Flags = value.Flags,
		Count = value.Count,
		Started = value.Started,
	}
end

function Directory.Open(count: number): boolean
	return count < maxPlayers
end

function Directory.Listed(flags: number, count: number): boolean
	return count > 0 and not Directory.Has(flags, "FriendsOnly")
end

function Directory.SortKey(record: Record): number
	return if Directory.Listed(record.Flags, record.Count) and Directory.Open(record.Count)
		then record.Count
		else 0
end

function Directory.Pick(records: { Record }, except: string?, place: string?): Record?
	local best: Record? = nil
	local bestScore = 0
	for _, record in records do
		if
			record.Code ~= except
			and Directory.Listed(record.Flags, record.Count)
			and Directory.Open(record.Count)
		then
			local near = place ~= nil and place ~= "" and record.Region == place
			local score = record.Count + (if near then maxPlayers else 0)
			if score > bestScore then
				best, bestScore = record, score
			end
		end
	end
	return best
end

function Directory.Row(record: Record, now: number): Row
	return {
		Code = record.Code,
		HostName = record.HostName,
		Region = record.Region,
		Count = record.Count,
		Flags = record.Flags,
		Age = math.clamp(now - record.Started, 0, 0xFFFFFFFF),
	}
end

function Directory.Encode(status: number, rows: { Row }): buffer
	local count = math.min(#rows, 255)
	local size = 2
	local names = table.create(count)
	for index = 1, count do
		names[index] = clip(rows[index].HostName)
		size += rowBytes + #names[index]
	end
	local data = buffer.create(size)
	buffer.writeu8(data, 0, status)
	buffer.writeu8(data, 1, count)
	local at = 2
	for index = 1, count do
		local row, name = rows[index], names[index]
		buffer.writestring(data, at, row.Code, codeLength)
		buffer.writeu8(data, at + codeLength, row.Count)
		buffer.writeu8(data, at + codeLength + 1, row.Flags)
		buffer.writeu32(data, at + codeLength + 2, row.Age)
		if #row.Region == 2 then
			buffer.writestring(data, at + codeLength + 6, row.Region, 2)
		end
		buffer.writeu8(data, at + codeLength + 8, #name)
		buffer.writestring(data, at + rowBytes, name)
		at += rowBytes + #name
	end
	return data
end

function Directory.Decode(data: buffer): (number, { Row })
	local size = buffer.len(data)
	if size < 2 then
		return Multiplayer.Results.Failed, {}
	end
	local rows: { Row } = {}
	local at = 2
	for _ = 1, buffer.readu8(data, 1) do
		if at + rowBytes > size then
			break
		end
		local nameLength = buffer.readu8(data, at + codeLength + 8)
		if at + rowBytes + nameLength > size then
			break
		end
		local place = buffer.readstring(data, at + codeLength + 6, 2)
		table.insert(rows, {
			Code = buffer.readstring(data, at, codeLength),
			Count = buffer.readu8(data, at + codeLength),
			Flags = buffer.readu8(data, at + codeLength + 1),
			Age = buffer.readu32(data, at + codeLength + 2),
			Region = if region(place) then place else "",
			HostName = buffer.readstring(data, at + rowBytes, nameLength),
		})
		at += rowBytes + nameLength
	end
	return buffer.readu8(data, 0), rows
end

function Directory.EncodeCodes(codes: { string }): buffer
	local count = math.min(#codes, Multiplayer.FriendCap)
	local data = buffer.create(count * codeLength)
	for index = 1, count do
		buffer.writestring(data, (index - 1) * codeLength, codes[index], codeLength)
	end
	return data
end

function Directory.DecodeCodes(data: buffer): { string }
	local codes: { string } = {}
	local seen: { [string]: boolean } = {}
	for index = 0, math.min(buffer.len(data) // codeLength, Multiplayer.FriendCap) - 1 do
		local code = Code.Normalize(buffer.readstring(data, index * codeLength, codeLength))
		if code and not seen[code] then
			seen[code] = true
			table.insert(codes, code)
		end
	end
	return codes
end

function Directory.Search(rows: { Row }, query: string): { Row }
	local text = string.lower((string.gsub(query, "^%s*(.-)%s*$", "%1")))
	if text == "" then
		return rows
	end
	local code = string.upper((string.gsub(text, "[%s%-]", "")))
	local found: { Row } = {}
	for _, row in rows do
		local matched = string.find(string.lower(row.HostName), text, 1, true) ~= nil
		if matched or (code ~= "" and string.sub(row.Code, 1, #code) == code) then
			table.insert(found, row)
		end
	end
	return found
end

local function fullest(first: Row, second: Row): boolean?
	local firstOpen, secondOpen = Directory.Open(first.Count), Directory.Open(second.Count)
	if firstOpen ~= secondOpen then
		return firstOpen
	elseif first.Count ~= second.Count then
		return first.Count > second.Count
	end
	return nil
end

local orders: { [string]: Order } = {
	Nearest = function(first: Row, second: Row, place: string): boolean?
		local firstNear = place ~= "" and first.Region == place
		local secondNear = place ~= "" and second.Region == place
		if firstNear ~= secondNear then
			return firstNear
		end
		return fullest(first, second)
	end,
	Fullest = function(first: Row, second: Row): boolean?
		return fullest(first, second)
	end,
	Newest = function(first: Row, second: Row): boolean?
		return if first.Age ~= second.Age then first.Age < second.Age else nil
	end,
	Oldest = function(first: Row, second: Row): boolean?
		return if first.Age ~= second.Age then first.Age > second.Age else nil
	end,
}

function Directory.Sort(rows: { Row }, mode: string, place: string?): { Row }
	local order = orders[mode]
	if not order then
		error(`[Directory] Unknown sort {mode}`, 2)
	end
	local near = place or ""
	local sorted = table.clone(rows)
	table.sort(sorted, function(first: Row, second: Row): boolean
		local before = order(first, second, near)
		if before ~= nil then
			return before
		end
		return first.Code < second.Code
	end)
	return sorted
end

function Directory.AgeText(seconds: number): string
	if seconds < 60 then
		return "new"
	elseif seconds < 3600 then
		return `{seconds // 60} min`
	elseif seconds < 86400 then
		return `{seconds // 3600} h`
	end
	return `{seconds // 86400} d`
end

function Directory.Summary(row: Row): string
	local parts = { `{row.Count}/{maxPlayers}`, Directory.AgeText(row.Age) }
	if row.Region ~= "" then
		table.insert(parts, 1, row.Region)
	end
	if Directory.Has(row.Flags, "Room") then
		table.insert(parts, "Room")
	end
	return table.concat(parts, " · ")
end

return table.freeze(Directory)
