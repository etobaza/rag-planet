--!strict

local Mesh = require("./Mesh")

local Catalog: { Mesh.Module } = {
	require("./Modules/SashBay"),
	require("./Modules/PierBay"),
	require("./Modules/WideBay"),
	require("./Modules/BalconyBay"),
	require("./Modules/BlankBay"),
	require("./Modules/CorniceBay"),
	require("./Modules/Storefront"),
	require("./Modules/Entrance"),
	require("./Modules/ServiceBay"),
	require("./Modules/Quoin"),
	require("./Modules/QuoinCap"),
	require("./Modules/Wound"),
	require("./Modules/WoundOffice"),
	require("./Modules/WoundFlat"),
	require("./Modules/WoundCore"),
	require("./Modules/Floor"),
	require("./Modules/Rubble"),
	require("./Modules/Scree"),
	require("./Modules/WaterTank"),
	require("./Modules/RoofUnit"),
	require("./Modules/Bulkhead"),
	require("./Modules/FireEscape"),
}

return Catalog
