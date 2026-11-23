--!strict

local wire = require("../src/shared/World/ImpactWire")

local mask = buffer.fromstring("\255\127\0\3")
local shape = {}
for index, value in { -30.25, 412.5, 7.75, 96, 0.25, -128.5 } do
	shape[index] = wire.Quantize(value)
end
shape[7] = 912
local sent: { wire.Change } = {
	{ Kind = wire.Clear, X = -48, Z = 48 },
	{ Kind = wire.Fresh, X = 3, Z = -7, Shape = shape },
	{ Kind = wire.Snapshot, X = 12, Z = 0, Remaining = 41.5, Mask = mask },
	{ Kind = wire.Snapshot, X = -1, Z = 1, Remaining = 3 },
	{ Kind = wire.Hit, X = 0, Z = 0, Shape = shape },
}
local received: { wire.Change } = {}
wire.Decode(wire.Encode(sent, 1, #sent), function(change)
	table.insert(received, change)
end)
assert(#received == #sent, "Every change must survive the wire")
for index, change in received do
	assert(
		change.Kind == sent[index].Kind and change.X == sent[index].X and change.Z == sent[index].Z,
		"Header"
	)
end
local hit = assert(received[2].Shape, "A hit must carry its shape")
assert(hit[1] == -30.25 and hit[2] == 412.5 and hit[6] == -128.5 and hit[7] == 228, "Shape must round trip")
assert(received[3].Remaining == 41.5, "Snapshot lifetime must round trip")
local cells = assert(received[3].Mask, "A standing tower travels with its cells")
assert(buffer.tostring(cells) == buffer.tostring(mask), "Snapshot cells must round trip")
assert(received[4].Mask == nil, "A levelled tower travels without cells")
assert(
	wire.Quantize(1e9) == 32767 and wire.Quantize(-1e9) == -32767,
	"Shapes must stay inside the wire range"
)
local partial: { wire.Change } = {}
wire.Decode(wire.Encode(sent, 2, 3), function(change)
	table.insert(partial, change)
end)
assert(#partial == 2 and partial[1].Kind == wire.Fresh, "A slice must encode only its own changes")
