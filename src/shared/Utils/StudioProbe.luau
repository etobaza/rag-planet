--!strict

local RunService = game:GetService("RunService")

local StudioProbe = {}

function StudioProbe.Open(parent: Instance, systems: { any })
	if not RunService:IsStudio() then
		return
	end
	local byName: { [string]: any } = {}
	for _, system in systems do
		byName[system.Name] = system
	end
	local probe = Instance.new("BindableFunction")
	probe.Name = "StudioProbe"
	probe.OnInvoke = function(name: string, method: string, ...: any): ...any
		local system = byName[name]
		local call = system and system[method]
		if type(call) ~= "function" then
			return nil
		end
		return call(system, ...)
	end
	probe.Parent = parent
end

return StudioProbe
