--!strict

local fs = require("@lune/fs")
local IconLayout = require("../src/client/Controllers/UIController/IconLayout")

local names: { [string]: boolean } = {}
for atlas, list in IconLayout.Atlases do
	assert(#list <= 64, `{atlas} holds more icons than a 1024 px atlas of 128 px cells`)
	for _, name in list do
		assert(not names[name], `Icon {name} is in two atlases`)
		names[name] = true
	end
end

local source = fs.readFile("src/shared/Sandbox/Tools.luau")
local count = 0
for key in source:gmatch('\n%s*{%s*"([%w]+)",%s*"') do
	count += 1
	local name = IconLayout.Aliases[key] or key
	assert(names[name], `Tool {key} has no icon in IconLayout`)
end
assert(count > 0, "No tools found in Tools.luau")

for _, name in
	{ "Tools", "Lab", "Dummies", "Travel", "Multiplayer", "Shop", "Progress", "Events", "Settings" }
do
	assert(names[name], `Menu icon {name} is missing`)
end

print(`{count} tool icons and every menu icon resolve`)
