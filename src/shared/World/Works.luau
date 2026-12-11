--!strict

local Layout = require("./CityLayout")
local Structure = require("./Structure")

local Works = { Landmark = 1, Bridge = 2, Bed = -49, Brim = 1 }

export type Site = {
	Kind: number,
	Id: number,
	X: number,
	Z: number,
	Boxes: { number },
	Count: number,
	Grid: Structure.Grid,
	Bounds: { number },
	Cells: { number },
	Tops: { number },
}
type Registry = { Sites: { Site }, Anchors: { [number]: Site }, Cells: { [number]: { Site } } }

local shapes: { { { number } } } = {
	{
		{ 144, 76, 160, 88.5, 0, 7.5, 0 },
		{ 158.5, 71.5, 171.5, 87, 0, 17, 1 },
		{ 152, 86, 160, 99, 5, 7.5, 0 },
		{ 144, 83.5, 175.5, 101.5, 0, 17, 3 },
		{ 144, 96.5, 160, 109, 0, 7.5, 0 },
		{ 158.5, 98, 171.5, 113.5, 0, 17, 5 },
		{ 142.5, 103, 159.5, 120.5, 0, 7.5, 0 },
		{ 156.5, 108.5, 171.5, 128, 0, 17, 7 },
		{ 139.5, 111, 157.5, 128, 0, 7.5, 0 },
		{ 152.5, 120, 169, 137, 0, 17, 9 },
		{ 135, 115.5, 153.5, 133, 0, 7.5, 0 },
		{ 146, 127, 164, 143.5, 0, 17, 11 },
		{ 128, 119, 147, 136, 0, 7.5, 0 },
		{ 137, 132, 156, 147.5, 0, 17, 13 },
		{ 117, 121, 138, 138, 0, 7.5, 0 },
		{ 122, 135, 145, 149.5, 0, 17, 15 },
		{ 105.5, 122, 123, 138, 0, 7.5, 0 },
		{ 106.5, 136.5, 127, 149.5, 0, 17, 17 },
		{ 96, 130, 107, 138, 5, 7.5, 0 },
		{ 92.5, 122, 111, 153.5, 0, 17, 19 },
		{ 80, 122, 97.5, 138, 0, 7.5, 0 },
		{ 76, 136.5, 96.5, 149.5, 0, 17, 21 },
		{ 65, 121, 86, 138, 0, 7.5, 0 },
		{ 58, 135, 81, 149.5, 0, 17, 23 },
		{ 56, 119, 75, 136, 0, 7.5, 0 },
		{ 47, 132, 66, 147.5, 0, 17, 25 },
		{ 49.5, 115.5, 68, 133, 0, 7.5, 0 },
		{ 39, 127, 57, 143.5, 0, 17, 27 },
		{ 45.5, 111, 63.5, 128, 0, 7.5, 0 },
		{ 34, 120, 50.5, 137, 0, 17, 29 },
		{ 43.5, 103, 60.5, 120.5, 0, 7.5, 0 },
		{ 31.5, 108.5, 46.5, 128, 0, 17, 31 },
		{ 43, 96.5, 59, 109, 0, 7.5, 0 },
		{ 31.5, 98, 44.5, 113.5, 0, 17, 33 },
		{ 43, 86, 51, 99, 5, 7.5, 0 },
		{ 27.5, 83.5, 59, 102, 0, 17, 35 },
		{ 43, 76, 59, 88.5, 0, 7.5, 0 },
		{ 31.5, 71.5, 44.5, 87, 0, 17, 37 },
		{ 43.5, 64.5, 60.5, 82, 0, 7.5, 0 },
		{ 31.5, 57, 46.5, 76.5, 0, 17, 39 },
		{ 45.5, 57, 63.5, 74, 0, 7.5, 0 },
		{ 34, 48, 50.5, 65, 0, 17, 41 },
		{ 49.5, 52, 68, 69.5, 0, 7.5, 0 },
		{ 39, 41.5, 57, 58, 0, 17, 43 },
		{ 56, 49, 75, 66, 0, 7.5, 0 },
		{ 47, 37.5, 66, 53, 0, 17, 45 },
		{ 65, 47, 86, 64, 0, 7.5, 0 },
		{ 58, 35.5, 81, 50, 0, 17, 47 },
		{ 80, 47, 97.5, 63, 0, 7.5, 0 },
		{ 76, 35.5, 96.5, 48.5, 0, 17, 49 },
		{ 96, 47, 107, 55, 5, 7.5, 0 },
		{ 92, 31.5, 110.5, 63, 0, 17, 51 },
		{ 105.5, 47, 123, 63, 0, 7.5, 0 },
		{ 106.5, 35.5, 127, 48.5, 0, 17, 53 },
		{ 117, 47, 138, 64, 0, 7.5, 0 },
		{ 122, 35.5, 145, 50, 0, 17, 55 },
		{ 128, 49, 147, 66, 0, 7.5, 0 },
		{ 137, 37.5, 156, 53, 0, 17, 57 },
		{ 135, 52, 153.5, 69.5, 0, 7.5, 0 },
		{ 146, 41.5, 164, 58, 0, 17, 59 },
		{ 139.5, 57, 157.5, 74, 0, 7.5, 0 },
		{ 152.5, 48, 169, 65, 0, 17, 61 },
		{ 142.5, 64.5, 159.5, 82, 0, 7.5, 0 },
		{ 156.5, 57, 171.5, 76.5, 0, 17, 63 },
		{ 151, 71, 173.5, 114, 16.5, 23, 2 },
		{ 149.5, 105.5, 173, 129, 16.5, 23, 8 },
		{ 146, 115, 170.5, 138.5, 16.5, 23, 10 },
		{ 140.5, 121, 165.5, 145, 16.5, 23, 12 },
		{ 132, 125, 157.5, 149, 16.5, 23, 14 },
		{ 119.5, 128, 146, 151, 16.5, 23, 16 },
		{ 75.5, 129, 127.5, 151.5, 16.5, 23, 18 },
		{ 57, 128, 83.5, 151, 16.5, 23, 24 },
		{ 45.5, 125, 71, 149, 16.5, 23, 26 },
		{ 37.5, 121, 62.5, 145, 16.5, 23, 28 },
		{ 32.5, 115, 57, 138.5, 16.5, 23, 30 },
		{ 30, 105.5, 53.5, 129, 16.5, 23, 32 },
		{ 29.5, 71, 52, 114, 16.5, 23, 34 },
		{ 30, 56, 53.5, 79.5, 16.5, 23, 40 },
		{ 32.5, 46.5, 57, 70, 16.5, 23, 42 },
		{ 37.5, 40, 62.5, 64, 16.5, 23, 44 },
		{ 45.5, 36, 71, 60, 16.5, 23, 46 },
		{ 57, 34, 83.5, 57, 16.5, 23, 48 },
		{ 75.5, 33.5, 127.5, 56, 16.5, 23, 50 },
		{ 119.5, 34, 146, 57, 16.5, 23, 56 },
		{ 132, 36, 157.5, 60, 16.5, 23, 58 },
		{ 140.5, 40, 165.5, 64, 16.5, 23, 60 },
		{ 146, 46.5, 170.5, 70, 16.5, 23, 62 },
		{ 149.5, 56, 173, 79.5, 16.5, 23, 64 },
		{ 49.5, 84.5, 51.5, 100.5, 14, 22, 77 },
		{ 151.5, 84.5, 153.5, 100.5, 14, 22, 65 },
	},
	{
		{ 46, 0, 79, 288, -49, 0, -1 },
		{ 76.5, 98.5, 79, 101.5, 0, 25, 0 },
		{ 76.5, 186.5, 79, 189.5, 0, 25, 0 },
		{ 50, 45.5, 75.5, 66.5, 0, 38.5, 0 },
		{ 4, 47, 79, 65, 21, 65, 4 },
		{ 50, 133.5, 75.5, 154.5, 0, 38.5, 0 },
		{ 4, 135, 79, 153, 21, 65, 6 },
		{ 50, 221.5, 75.5, 242.5, 0, 38.5, 0 },
		{ 4, 223, 79, 241, 21, 65, 8 },
		{ 13.5, 64, 44.5, 236, -14, -3, -1 },
		{ 14.5, 65.5, 43.5, 100.5, -3, 21, 10 },
		{ 17, 106, 42, 223.5, -3, 7.5, 10 },
		{ 149.5, 132, 164.5, 156, 0, 7.5, 0 },
		{ 149.5, 260.5, 163.5, 271, 0, 12, 0 },
		{ 115, 47, 130, 110, 0, 10.5, 0 },
		{ 115, 110, 130, 173, 0, 10.5, 0 },
		{ 115, 173, 130, 236, 0, 10.5, 0 },
		{ 133, 47, 148, 110, 0, 10.5, 0 },
		{ 133, 110, 148, 173, 0, 10.5, 0 },
		{ 133, 173, 148, 236, 0, 10.5, 0 },
		{ 113, 71, 132, 85.5, 0, 20.5, 0 },
		{ 113, 184.5, 132, 199, 0, 20.5, 0 },
		{ 131, 83.5, 150, 98.5, 0, 20.5, 0 },
		{ 131, 134, 150, 148.5, 0, 20.5, 0 },
		{ 129.5, 58, 133.5, 62, 0, 33.5, 0 },
		{ 129.5, 158, 133.5, 162, 0, 33.5, 0 },
		{ 129.5, 226, 133.5, 230, 0, 33.5, 0 },
		{ 148, 172.5, 149.5, 237, 0, 6.5, 0 },
	},
	{
		{ 50, 412.5, 59, 425.5, 0, 3, 0 },
		{ 21, 699, 59, 861, 0, 15.5, 0 },
		{ 58, 776, 93.5, 784, 6, 10, 2 },
		{ 80, 536, 140, 606, 0, 23.5, 0 },
		{ 80, 605.5, 140, 690, 0, 24, 0 },
		{ 80, 671.5, 140, 738, 0, 22, 0 },
		{ 80, 737.5, 140, 808, 0, 23.5, 0 },
		{ 95, 429, 135, 541, 0, 13, 0 },
		{ 95, 803, 135, 915, 0, 13, 0 },
		{ 134, 452.5, 158, 457.5, 0, 8, 0 },
		{ 159, 440, 191, 470, 0, 11, 0 },
		{ 134, 502.5, 158, 507.5, 0, 8, 0 },
		{ 138, 577.5, 162, 582.5, 0, 8, 0 },
		{ 163, 565, 195, 595, 0, 11, 0 },
		{ 138, 637.5, 162, 642.5, 0, 8, 0 },
		{ 163, 625, 195, 655, 0, 11, 0 },
		{ 138, 697.5, 162, 702.5, 0, 8, 0 },
		{ 163, 685, 195, 715, 0, 11, 0 },
		{ 138, 757.5, 162, 762.5, 0, 8, 0 },
		{ 134, 837.5, 158, 842.5, 0, 8, 0 },
		{ 159, 825, 191, 855, 0, 11, 0 },
		{ 134, 887.5, 158, 892.5, 0, 8, 0 },
		{ 159, 875, 191, 905, 0, 11, 0 },
		{ 159.5, 315.5, 184.5, 344.5, 0, 8, 0 },
		{ 168, 326, 176, 334, 8, 46, 24 },
		{ 164.5, 322.5, 179.5, 337.5, 46, 63, 25 },
		{ 149.5, 369.5, 186.5, 408.5, 0, 16, 0 },
		{ 150, 60, 195.5, 120, 0, 18, 0 },
		{ 150, 140, 195.5, 200, 0, 18, 0 },
		{ 145.5, 959.5, 200.5, 1030.5, 0, 15, 0 },
		{ 163, 1051, 181, 1069, 0, 13.5, 0 },
		{ 163, 1081, 181, 1099, 0, 13.5, 0 },
		{ 163, 1111, 181, 1129, 0, 13.5, 0 },
		{ 35, 1145, 45, 1155, 0, 25.5, 0 },
	},
	{
		{ 23, 27.5, 73, 65, 0, 31, 0 },
		{ 23, 64, 73, 99, 0, 31, 0 },
		{ 25, 97, 71, 131, 0, 41, 0 },
		{ 32.5, 109.5, 41.5, 118.5, 40, 80, 3 },
		{ 33, 110, 41, 118, 80, 124.5, 4 },
		{ 43.5, 109.5, 52.5, 118.5, 40, 80, 3 },
		{ 44, 110, 52, 118, 80, 124.5, 6 },
		{ 54.5, 109.5, 63.5, 118.5, 40, 80, 3 },
		{ 55, 110, 63, 118, 80, 124.5, 8 },
		{ 51.5, 141.5, 73.5, 162.5, 0, 14.5, 0 },
		{ 56.5, 160.5, 65.5, 174, 0, 5.5, 0 },
		{ 24.5, 144.5, 46.5, 145.5, 0, 12, 0 },
		{ 24.5, 156.5, 46.5, 165, 0, 12, 0 },
		{ 74, 40, 78.5, 46, 0, 6, 0 },
		{ 74, 56, 78.5, 62, 0, 6, 0 },
		{ 74, 72, 78.5, 78, 0, 6, 0 },
		{ 72, 101.5, 79, 112.5, 0, 6.5, 0 },
		{ 26.5, 24.5, 33.5, 29, 0, 4, 0 },
	},
	{
		{ 18, 26, 73.5, 70, -49, -6, -1 },
		{ 45, 64, 51, 175, -49, 0, -1 },
		{ 42, 42, 54, 55, -6, 28, 0 },
		{ 42, 42, 54, 54, 28, 38, 3 },
		{ 54.5, 46.5, 63.5, 55.5, -8, -1, 0 },
	},
	{
		{ 0, 36, 8.5, 77, 0, 5, 0 },
		{ 87.5, 36, 96, 77, 0, 5, 0 },
		{ 3, 26, 48.5, 80, 0, 22, 0 },
		{ 47.5, 26, 93, 80, 0, 22, 0 },
		{ 10, 43, 86, 77, 21.5, 25, 3 },
		{ 19.5, 112.5, 32.5, 124.5, -49, 13, 0 },
		{ 21.5, 78, 30.5, 113, 6.5, 11.5, 6 },
		{ 19, 124, 33, 135, -49, 6.5, 6 },
		{ 16.5, 135, 17.5, 186, -49, -7.5, -1 },
		{ 13.5, 187, 17.5, 191, -49, -7, -1 },
		{ 34.5, 135, 35.5, 186, -49, -7.5, -1 },
		{ 34.5, 187, 38.5, 191, -49, -7, -1 },
		{ 63.5, 112.5, 76.5, 124.5, -49, 13, 0 },
		{ 65.5, 78, 74.5, 113, 6.5, 11.5, 13 },
		{ 63, 124, 77, 135, -49, 6.5, 13 },
		{ 60.5, 135, 61.5, 186, -49, -7.5, -1 },
		{ 57.5, 187, 61.5, 191, -49, -7, -1 },
		{ 78.5, 135, 79.5, 186, -49, -7.5, -1 },
		{ 78.5, 187, 82.5, 191, -49, -7, -1 },
	},
	{
		{ 21.5, 19.5, 36.5, 32, 0, 11.5, 0 },
		{ 21.5, 31, 36.5, 45, 0, 10, 0 },
		{ 35.5, 19.5, 50.5, 32, 0, 10, 0 },
		{ 35.5, 31, 50.5, 43.5, 0, 10.5, 0 },
		{ 49.5, 19.5, 64.5, 32, 0, 10, 0 },
		{ 49.5, 31, 64.5, 43.5, 0, 11, 0 },
		{ 36, 19, 50, 21, 9, 12, 3 },
		{ 22, 43, 36.5, 60.5, 0, 7, 2 },
		{ 36, 43, 49.5, 60.5, 0, 7, 4 },
		{ 30, 43, 64, 60.5, 0, 7, 6 },
		{ 79.5, 29.5, 95.5, 36.5, 0, 11, 0 },
		{ 79.5, 35.5, 95.5, 58.5, 0, 10.5, 0 },
		{ 79.5, 57.5, 95.5, 64.5, 0, 11.5, 0 },
		{ 94.5, 29, 110.5, 36.5, 0, 11, 0 },
		{ 95, 35.5, 110.5, 58.5, 0, 10, 0 },
		{ 94.5, 57.5, 110.5, 64.5, 0, 11.5, 0 },
		{ 110, 29, 126, 36.5, 0, 11, 0 },
		{ 110, 35.5, 126, 58.5, 0, 10, 0 },
		{ 110, 57.5, 126, 64.5, 0, 10.5, 0 },
		{ 125.5, 29, 141, 36.5, 0, 11, 0 },
		{ 125.5, 35.5, 141, 58.5, 0, 10, 0 },
		{ 125, 57.5, 141, 64.5, 0, 11.5, 0 },
		{ 140, 29.5, 156.5, 36.5, 0, 11, 0 },
		{ 140.5, 35.5, 156.5, 58.5, 0, 10.5, 0 },
		{ 140, 57.5, 156.5, 64.5, 0, 11.5, 0 },
		{ 64, 29.5, 80, 35, 5.5, 9.5, 11 },
		{ 87.5, 35.5, 96.5, 58.5, 9.5, 18, 12 },
		{ 87.5, 35.5, 96.5, 58.5, 17.5, 26, 27 },
		{ 87.5, 35.5, 96.5, 58.5, 25.5, 39.5, 28 },
		{ 95.5, 35, 111.5, 59, 10, 18, 15 },
		{ 95.5, 35, 111.5, 59, 18, 26, 30 },
		{ 95.5, 35, 111.5, 59, 26, 39.5, 31 },
		{ 111, 35, 127, 58, 10, 18, 18 },
		{ 111, 35, 127, 58, 18, 26, 33 },
		{ 111, 35, 127, 58.5, 26, 39.5, 34 },
		{ 126, 35, 142.5, 59, 10, 18, 21 },
		{ 126, 35, 142.5, 59, 18, 26, 36 },
		{ 126, 35, 142.5, 59, 26, 39.5, 37 },
		{ 141.5, 35.5, 150.5, 58.5, 9.5, 18, 24 },
		{ 141.5, 35.5, 150.5, 58.5, 17.5, 26, 39 },
		{ 141.5, 35, 151, 58.5, 26, 39.5, 40 },
		{ 113, 58, 125, 63, 10, 28, 19 },
		{ 112.5, 57.5, 125.5, 63, 26, 49.5, 42 },
		{ 96.5, 36.5, 110.5, 56, 38, 47.5, 32 },
		{ 112, 36, 126, 39.5, 38, 43, 35 },
		{ 110.5, 35.5, 151, 58.5, 38, 44.5, 38 },
		{ 108, 21.5, 130, 30, 0, 6.5, 17 },
		{ 96.5, 20.5, 104.5, 21.5, 0, 11.5, 0 },
		{ 149.5, 19, 156.5, 21, 0, 7, 0 },
		{ 127, 64, 140.5, 69.5, 1, 5.5, 22 },
		{ 109.5, 68.5, 119.5, 76.5, 0, 6.5, 0 },
		{ 149, 64, 160, 77, 0, 10.5, 0 },
	},
}

local cell, reach = 96, 48
local tall, sag, moor = 58, 9, 1.4
local registries: { [number]: Registry } = {}

local function key(x: number, z: number): number
	return (x + 128) * 256 + z + 128
end

local function hang(u: number, length: number): number
	local first, last = cell * 1.5, length - cell * 1.5
	if u < first then
		return moor + (tall - moor) * (u / first) ^ 1.5
	elseif u > last then
		return moor + (tall - moor) * ((length - u) / first) ^ 1.5
	end
	local middle, half = length / 2, (last - first) / 2
	return sag + (tall - sag) * ((u - middle) / half) ^ 2
end

local function finish(site: Site): Site
	local boxes = site.Boxes
	local bounds = { math.huge, math.huge, -math.huge, -math.huge, math.huge, -math.huge }
	for at = 1, #boxes, 7 do
		bounds[1], bounds[2] = math.min(bounds[1], boxes[at]), math.min(bounds[2], boxes[at + 1])
		bounds[3], bounds[4] = math.max(bounds[3], boxes[at + 2]), math.max(bounds[4], boxes[at + 3])
		bounds[5], bounds[6] = math.min(bounds[5], boxes[at + 4]), math.max(bounds[6], boxes[at + 5])
	end
	site.Count = #boxes // 7
	local tops: { number } = {}
	for piece = 1, site.Count do
		tops[piece] = boxes[piece * 7 - 1]
	end
	for piece = site.Count, 1, -1 do
		local support = boxes[piece * 7]
		if support > 0 then
			tops[support] = math.max(tops[support], tops[piece])
		end
	end
	site.Tops = tops
	site.Grid = Structure.Grid(1, 1, 1, site.Count, 1, 1)
	site.Bounds = bounds
	return site
end

local function landmark(id: number): Site
	local x, z, w, d = Layout.Origin(id)
	local boxes: { number } = {}
	for _, box in shapes[id] do
		table.move(
			{ box[1] - reach, box[2] - reach, box[3] - reach, box[4] - reach, box[5], box[6], box[7] },
			1,
			7,
			#boxes + 1,
			boxes
		)
	end
	local cells: { number } = {}
	for k = 0, d - 1 do
		for i = 0, w - 1 do
			table.move({ x + i, z + k }, 1, 2, #cells + 1, cells)
		end
	end
	return finish({
		Kind = Works.Landmark,
		Id = id,
		X = x,
		Z = z,
		Boxes = boxes,
		Count = 0,
		Grid = Structure.Grid(1, 1, 1, 1, 1, 1),
		Bounds = {},
		Tops = {},
		Cells = cells,
	})
end

local function span(site: Layout.Site, side: number): (number, number)
	local from = site.Half[(side + 3) % 4 + 1] + site.Walk[(side + 3) % 4 + 1] - reach
	local to = reach - site.Half[(side + 1) % 4 + 1] - site.Walk[(side + 1) % 4 + 1]
	return from, to
end

local function bridge(seed: number, radius: number, x: number, line: number): Site
	local boxes: { number } = {}
	local function add(
		side: number,
		a0: number,
		a1: number,
		r0: number,
		r1: number,
		y0: number,
		y1: number,
		rest: number
	)
		if side == 0 then
			table.move({ a0, r0, a1, r1, y0 - 0.1, y1, rest }, 1, 7, #boxes + 1, boxes)
		else
			table.move({ -a1, cell - r1, -a0, cell - r0, y0 - 0.1, y1, rest }, 1, 7, #boxes + 1, boxes)
		end
	end
	local north = Layout.Describe(x, line, seed, radius, cell)
	local south = Layout.Describe(x, line + 1, seed, radius, cell)
	local inners = {
		[0] = reach - north.Half[1] - north.Walk[1],
		[2] = reach - south.Half[3] - south.Walk[3],
	}
	add(0, -reach, reach, inners[0], cell - inners[2], -3.6, Works.Brim, -1)
	for _, side in { 0, 2 } do
		for _, at in { -32, 0, 32 } do
			add(side, at - 1.2, at + 1.2, inners[side] + 4, inners[side] + 8, Works.Bed, -3.6, -1)
		end
	end
	local index, count, style = north.Deck[1], north.Deck[2], north.Deck[5]
	if count >= 4 and style == 2 then
		for _, side in { 0, 2 } do
			local site = if side == 0 then north else south
			local from, to = span(site, side)
			local start = if side == 0 then site.Reach[2] + site.Stride[2] else site.Reach[6] + site.Stride[6]
			local stop = if side == 0 then site.Reach[1] + site.Stride[1] else site.Reach[5] + site.Stride[5]
			from, to = math.max(from, start - reach), math.min(to, reach - stop)
			local axis = inners[side] + 1.6
			local frame = #boxes // 7 + 1
			add(side, from, to, axis - 0.5, axis + 0.5, 0, 16.2, 0)
			add(side, from, to, axis + 0.3, reach, 8.5, 16.2, frame)
		end
	elseif count >= 4 and style == 1 then
		for _, side in { 0, 2 } do
			local site = if side == 0 then north else south
			local from, to = span(site, side)
			local axis = inners[side] + 2
			local high = 0
			for step = 0, 24 do
				local along = from + (to - from) * step / 24
				local across = if side == 0 then along + reach else reach - along
				high = math.max(high, hang((index - 1) * cell + across, count * cell))
			end
			add(side, from, to, axis - 0.4, axis + 0.4, Works.Brim - 0.1, high + 0.1, 0)
		end
		if index == 2 or index == count - 1 then
			for _, side in { 0, 2 } do
				local leg = #boxes // 7 + 1
				add(side, -2.5, 2.5, inners[side] + 0.5, inners[side] + 3.5, Works.Bed, 38, 0)
				add(side, -3.1, 3.1, inners[side], reach, 38, tall + 4.5, leg)
			end
			add(0, -2.5, 2.5, reach - 1.2, reach + 1.2, 0, 38, 0)
		end
	end
	return finish({
		Kind = Works.Bridge,
		Id = 0,
		X = x,
		Z = line,
		Boxes = boxes,
		Count = 0,
		Grid = Structure.Grid(1, 1, 1, 1, 1, 1),
		Bounds = {},
		Tops = {},
		Cells = { x, line, x, line + 1 },
	})
end

function Works.Registry(seed: number, radius: number): Registry
	local known = registries[seed]
	if known then
		return known
	end
	local registry: Registry = { Sites = {}, Anchors = {}, Cells = {} }
	local function enlist(site: Site)
		table.insert(registry.Sites, site)
		registry.Anchors[key(site.X, site.Z)] = site
		for at = 1, #site.Cells, 2 do
			local id = key(site.Cells[at], site.Cells[at + 1])
			local list = registry.Cells[id] or {}
			table.insert(list, site)
			registry.Cells[id] = list
		end
	end
	for id = 1, Layout.Landmarks do
		enlist(landmark(id))
	end
	for line = -radius, radius do
		if line % Layout.Bridges ~= 5 and line ~= Layout.Causeway then
			continue
		end
		for x = -radius, radius do
			if Layout.Deck(x, line, seed, radius) > 0 then
				enlist(bridge(seed, radius, x, line))
			end
		end
	end
	registries[seed] = registry
	return registry
end

function Works.Find(seed: number, radius: number, x: number, z: number): Site?
	return Works.Registry(seed, radius).Anchors[key(x, z)]
end

function Works.Covering(seed: number, radius: number, x: number, z: number): { Site }
	return Works.Registry(seed, radius).Cells[key(x, z)] or {}
end

function Works.Anchor(x: number, z: number, owner: number): (number, number)
	if owner == 1 then
		return x, z
	elseif owner == 2 then
		return x, z - 1
	end
	local id, i, k = Layout.Landmark(x, z)
	return if id > 0 then x - i else x, if id > 0 then z - k else z
end

function Works.Live(site: Site, mask: buffer, piece: number): boolean
	return Structure.Live(site.Grid, mask, piece - 1, 0, 0)
end

local function slab(origin: number, delta: number, low: number, high: number): (number, number)
	if math.abs(delta) < 1e-9 then
		if origin < low or origin > high then
			return 2, -1
		end
		return -math.huge, math.huge
	end
	local a, b = (low - origin) / delta, (high - origin) / delta
	return math.min(a, b), math.max(a, b)
end

local function hit(
	boxes: { number },
	at: number,
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	margin: number
): number?
	local a, b = slab(ox, dx, boxes[at] - margin, boxes[at + 2] + margin)
	local c, d = slab(oy, dy, boxes[at + 4] - margin, boxes[at + 5] + margin)
	local e, f = slab(oz, dz, boxes[at + 1] - margin, boxes[at + 3] + margin)
	local enter = math.max(a, c, e, 0)
	return if enter <= math.min(b, d, f, 1) then enter else nil
end

local function clear(mask: buffer, piece: number, fallen: buffer?)
	local at = (piece - 1) // 8
	local bit = bit32.lshift(1, (piece - 1) % 8)
	buffer.writeu8(mask, at, bit32.band(buffer.readu8(mask, at), 255 - bit))
	if fallen then
		buffer.writeu8(fallen, at, bit32.bor(buffer.readu8(fallen, at), bit))
	end
end

function Works.Carve(
	site: Site,
	mask: buffer,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	radius: number,
	fallen: buffer?
): number
	local boxes = site.Boxes
	local removed = 0
	for piece = 1, site.Count do
		local at = piece * 7 - 6
		if boxes[at + 6] >= 0 and Works.Live(site, mask, piece) then
			if hit(boxes, at, ax, ay, az, bx - ax, by - ay, bz - az, radius) then
				clear(mask, piece, fallen)
				removed += 1
			end
		end
	end
	return removed
end

function Works.Settle(site: Site, mask: buffer, fallen: buffer?): number
	local boxes = site.Boxes
	local removed, changed = 0, true
	while changed do
		changed = false
		for piece = 1, site.Count do
			local rest = boxes[piece * 7]
			if rest > 0 and Works.Live(site, mask, piece) and not Works.Live(site, mask, rest) then
				clear(mask, piece, fallen)
				removed += 1
				changed = true
			end
		end
	end
	return removed
end

function Works.Trace(
	site: Site,
	mask: buffer?,
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number
): number?
	local bounds = site.Bounds
	local quick = hit(bounds, 1, ox, oy, oz, dx, dy, dz, 0.5)
	if not quick then
		return nil
	end
	local boxes, first = site.Boxes, nil :: number?
	for piece = 1, site.Count do
		if mask and not Works.Live(site, mask, piece) then
			continue
		end
		local t = hit(boxes, piece * 7 - 6, ox, oy, oz, dx, dy, dz, 0.3)
		if t and (not first or t < first) then
			first = t
		end
	end
	return first
end

function Works.Touches(site: Site, x: number, y: number, z: number, radius: number): boolean
	local bounds = site.Bounds
	local dx = x - math.clamp(x, bounds[1], bounds[3])
	local dy = y - math.clamp(y, bounds[5], bounds[6])
	local dz = z - math.clamp(z, bounds[2], bounds[4])
	return dx * dx + dy * dy + dz * dz < radius * radius
end

function Works.Heap(site: Site, piece: number): number
	return math.clamp((site.Tops[piece] - site.Boxes[piece * 7 - 2]) * 0.12, 0.6, 5)
end

function Works.Box(site: Site, piece: number): (number, number, number, number, number, number, number)
	local at = piece * 7 - 6
	local boxes = site.Boxes
	return boxes[at], boxes[at + 1], boxes[at + 2], boxes[at + 3], boxes[at + 4], boxes[at + 5], boxes[at + 6]
end

return table.freeze(Works)
