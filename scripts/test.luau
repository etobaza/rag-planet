--!strict

local fs = require("@lune/fs")
local process = require("@lune/process")

local testsDirectory = "tests"

local tests = {}
for _, name in fs.readDir(testsDirectory) do
	if name:match("%.luau$") then
		table.insert(tests, name)
	end
end
table.sort(tests)
assert(#tests > 0, "No tests found in " .. testsDirectory)

local failures = {}
for _, name in tests do
	local result = process.exec("lune", { "run", `{testsDirectory}/{name}` })
	print(`{if result.ok then "PASS" else "FAIL"} {name}`)
	if not result.ok then
		table.insert(failures, name)
		print(result.stdout .. result.stderr)
	end
end

if #failures > 0 then
	print(`Failed tests: {table.concat(failures, ", ")}`)
	process.exit(1)
end
print(`All {#tests} tests passed`)
