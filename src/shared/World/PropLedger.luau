--!strict

export type Ledger = {
	Expires: { [number]: number },
	Silent: { [number]: boolean },
	Queue: { number },
	Head: number,
	Count: number,
}
export type Record = { Id: number, Silent: boolean, X: number, Y: number, Z: number }

local PropLedger = { Down = 1, Up = 2, Sync = 3, Indices = 512 }
local span, offset = 128, 64
local silentBit = 0x80000000
local idMask = 0x7fffffff
local speedStep = 2

function PropLedger.Id(x: number, z: number, index: number): number
	return ((x + offset) * span + z + offset) * PropLedger.Indices + index
end

function PropLedger.Split(id: number): (number, number, number)
	local index = id % PropLedger.Indices
	local cell = id // PropLedger.Indices
	return cell // span - offset, cell % span - offset, index
end

function PropLedger.Valid(x: number, z: number, index: number): boolean
	return x % 1 == 0
		and z % 1 == 0
		and index % 1 == 0
		and math.abs(x) < offset
		and math.abs(z) < offset
		and index >= 1
		and index < PropLedger.Indices
end

function PropLedger.new(): Ledger
	return { Expires = {}, Silent = {}, Queue = {}, Head = 0, Count = 0 }
end

function PropLedger.Has(ledger: Ledger, id: number): boolean
	return ledger.Expires[id] ~= nil
end

function PropLedger.Set(ledger: Ledger, id: number, expires: number, silent: boolean): boolean
	local fresh = ledger.Expires[id] == nil
	ledger.Expires[id] = expires
	if silent then
		ledger.Silent[id] = true
	else
		ledger.Silent[id] = nil
	end
	if fresh then
		ledger.Count += 1
		table.insert(ledger.Queue, id)
	end
	return fresh
end

function PropLedger.Clear(ledger: Ledger, id: number): boolean
	if ledger.Expires[id] == nil then
		return false
	end
	ledger.Expires[id], ledger.Silent[id] = nil, nil
	ledger.Count -= 1
	return true
end

function PropLedger.Oldest(ledger: Ledger): number?
	local queue = ledger.Queue
	while ledger.Head < #queue do
		local id = queue[ledger.Head + 1]
		if ledger.Expires[id] ~= nil then
			return id
		end
		ledger.Head += 1
	end
	table.clear(queue)
	ledger.Head = 0
	for id in ledger.Expires do
		table.insert(queue, id)
	end
	return queue[1]
end

function PropLedger.Due(ledger: Ledger, now: number, into: { number }): { number }
	for id, expires in ledger.Expires do
		if expires <= now then
			table.insert(into, id)
		end
	end
	return into
end

function PropLedger.Reset(ledger: Ledger)
	table.clear(ledger.Expires)
	table.clear(ledger.Silent)
	table.clear(ledger.Queue)
	ledger.Head, ledger.Count = 0, 0
end

local function pack(id: number, silent: boolean): number
	return if silent then id + silentBit else id
end

local function axis(value: number): number
	return math.clamp(math.round(value / speedStep), -127, 127)
end

function PropLedger.WriteDown(records: { Record }): buffer
	local bytes = buffer.create(#records * 7)
	for index, record in records do
		local at = (index - 1) * 7
		buffer.writeu32(bytes, at, pack(record.Id, record.Silent))
		buffer.writei8(bytes, at + 4, axis(record.X))
		buffer.writei8(bytes, at + 5, axis(record.Y))
		buffer.writei8(bytes, at + 6, axis(record.Z))
	end
	return bytes
end

function PropLedger.ReadDown(
	bytes: buffer,
	visit: (id: number, silent: boolean, x: number, y: number, z: number) -> ()
)
	for at = 0, buffer.len(bytes) - 7, 7 do
		local word = buffer.readu32(bytes, at)
		visit(
			bit32.band(word, idMask),
			word >= silentBit,
			buffer.readi8(bytes, at + 4) * speedStep,
			buffer.readi8(bytes, at + 5) * speedStep,
			buffer.readi8(bytes, at + 6) * speedStep
		)
	end
end

function PropLedger.WriteIds(ids: { number }, ledger: Ledger?): buffer
	local bytes = buffer.create(#ids * 4)
	for index, id in ids do
		buffer.writeu32(bytes, (index - 1) * 4, pack(id, ledger ~= nil and ledger.Silent[id] == true))
	end
	return bytes
end

function PropLedger.ReadIds(bytes: buffer, visit: (id: number, silent: boolean) -> ())
	for at = 0, buffer.len(bytes) - 4, 4 do
		local word = buffer.readu32(bytes, at)
		visit(bit32.band(word, idMask), word >= silentBit)
	end
end

return table.freeze(PropLedger)
