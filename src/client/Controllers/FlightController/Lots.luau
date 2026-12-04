--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Ground = require(script.Parent.Kit.Ground)
local Recipes = require(script.Parent.Kit.Recipes)

local Lots = {}

function Lots.Plan(city: number, x: number, z: number): (Recipes.Plan, number, number)
	local seed = Planet.Cities[city].Seed
	local ox, oz, front, blind, shops = Layout.Lot(x, z, seed, Planet.CityRadius, Planet.Cell)
	local district = Layout.District(x, z, seed, Planet.CityRadius)
	return Recipes.Plan(x, z, seed, front, blind, shops, district), x * Planet.Cell + ox, z * Planet.Cell + oz
end

function Lots.Room(city: number, x: number, z: number): { number }
	return Ground.Room(Layout.Describe(x, z, Planet.Cities[city].Seed, Planet.CityRadius, Planet.Cell))
end

return Lots
