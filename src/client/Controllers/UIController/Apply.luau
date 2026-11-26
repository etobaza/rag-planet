--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Requests = require(script.Parent.Requests)

local Apply = {}

local function color(packed: any): Color3?
	if type(packed) ~= "number" then
		return nil
	end
	return Color3.fromRGB(packed // 65536 % 256, packed // 256 % 256, packed % 256)
end

function Apply.Settings(controllers: { [string]: any }, saved: () -> any)
	local fx = controllers.FxController
	local audio = controllers.AudioController
	local function value(name: string): number | boolean
		return Requests.SettingValue(saved(), name)
	end
	Vide.effect(function()
		fx:SetLow(value("LowMode") == true)
	end)
	Vide.effect(function()
		fx:SetGore(value("Goo") ~= false)
	end)
	Vide.effect(function()
		local chosen = color(value("GooColor"))
		if chosen then
			fx:SetColor(chosen)
		end
	end)
	local npcs = controllers.NpcController
	Vide.effect(function()
		npcs:SetXray(value("XrayBones") ~= false, value("LowMode") == true)
	end)
	local buses: { [string]: string } = { Music = "Music", Sfx = "Sfx", Ambience = "Ambient" }
	for bus, name in buses do
		Vide.effect(function()
			local volume = value(name)
			audio:SetVolume(bus, if type(volume) == "number" then volume / 100 else 1)
		end)
	end
	Vide.effect(function()
		audio:SetVolume("Voice", if value("Speech") == false then 0 else 1)
	end)
end

return Apply
