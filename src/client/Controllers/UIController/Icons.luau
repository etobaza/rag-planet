--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local IconLayout = require(script.Parent.IconLayout)

export type Icon = { Image: string, Offset: Vector2 }

local images: { [string]: string } = {
	Interface = Images.Icons.Interface,
	Tools = Images.Icons.Tools,
	Extra = Images.Icons.Extra,
	Rows = Images.Icons.Rows,
	Labels = Images.Icons.Labels,
}

local atlases: { [string]: { string } } = IconLayout.Atlases :: any
local index: { [string]: Icon } = {}
for atlas, names in atlases do
	for position, name in names do
		local slot = position - 1
		index[name] = table.freeze({
			Image = images[atlas],
			Offset = Vector2.new(
				slot % IconLayout.Columns * IconLayout.Cell,
				slot // IconLayout.Columns * IconLayout.Cell
			),
		})
	end
end

local sheets: { string } = {}
for _, image in images do
	table.insert(sheets, image)
end

local Icons = {
	Size = Vector2.new(IconLayout.Cell, IconLayout.Cell),
	Sheets = table.freeze(sheets),
}

local function resolve(name: string): Icon?
	return index[IconLayout.Aliases[name] or name]
end

function Icons.Get(name: string): Icon
	local icon = resolve(name)
	if not icon then
		error(`[Icons] No icon named {name}`, 2)
	end
	return icon
end

function Icons.Has(name: string): boolean
	return resolve(name) ~= nil
end

return table.freeze(Icons)
