--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Site = require(ReplicatedStorage.Sandbox.Site)
local Types = require(script.Parent.Types)

type Pen = Types.Pen

local Pens = {}

export type Plan = { Kind: string, Count: number, Alt: string?, Phobia: string?, Land: boolean }

local plans: { [string]: Plan } = {
	Shark = { Kind = "Shark", Count = 1, Land = false },
	Croc = { Kind = "Croc", Count = 3, Land = false },
	Spider = { Kind = "Spider", Count = 1, Alt = "Bear", Phobia = "SpiderFree", Land = false },
	Snake = { Kind = "Snake", Count = 1, Alt = "Hound", Phobia = "SnakeFree", Land = false },
	Rex = { Kind = "Rex", Count = 1, Land = true },
	Pen = { Kind = "Gorilla", Count = 1, Land = true },
	Gorilla = { Kind = "Gorilla", Count = 1, Land = true },
	Bear = { Kind = "Bear", Count = 1, Land = true },
	Bull = { Kind = "Bull", Count = 1, Land = true },
	Dog = { Kind = "Dog", Count = 1, Land = true },
}

function Pens.Plan(name: string): Plan?
	return plans[name]
end

local function blank(name: string, kind: string): Pen
	return {
		Name = name,
		Base = kind,
		Kind = kind,
		Alt = nil,
		Phobia = nil,
		CFrame = CFrame.identity,
		Size = Vector3.one,
		Floor = 0,
		Top = 0,
		Center = Vector3.zero,
		Home = Vector3.zero,
		KennelDoor = nil,
		KennelGate = nil,
		Web = nil,
		Radius = nil,
		Open = false,
		Awake = false,
		Inside = setmetatable({}, { __mode = "k" }) :: any,
		Animals = {},
		Expires = nil,
		Swapping = false,
	}
end

function Pens.Box(
	name: string,
	plan: Plan,
	cframe: CFrame,
	size: Vector3,
	spots: { [string]: { CFrame } }
): Pen
	local pen = blank(name, plan.Kind)
	pen.Alt, pen.Phobia = plan.Alt, plan.Phobia
	pen.CFrame, pen.Size = cframe, size
	if plan.Land then
		pen.Floor = Site.Floor
		pen.Top = Site.Floor + 20
	else
		pen.Floor = cframe.Y - size.Y / 2
		pen.Top = cframe.Y + size.Y / 2
	end
	pen.Center = Vector3.new(cframe.X, pen.Floor, cframe.Z)
	pen.Home = pen.Center
	local function nearest(kind: string): CFrame?
		local best: CFrame? = nil
		local gap = math.max(size.X, size.Z) + 20
		local list: { CFrame } = spots[kind] or {}
		for _, spot in list do
			local distance = (spot.Position - pen.Center).Magnitude
			if distance < gap then
				best, gap = spot, distance
			end
		end
		return best
	end
	if name == "Spider" then
		local web = nearest("Web")
		pen.Web = if web then web.Position else nil
	elseif name == "Snake" then
		local den = nearest("Den")
		if den then
			pen.Home = Vector3.new(den.X, pen.Floor, den.Z)
		end
	elseif name == "Dog" then
		local door = nearest("Kennel")
		local nap = nearest("KennelNap")
		pen.KennelDoor = door
		pen.KennelGate = nearest("KennelGate")
		if nap then
			pen.Home = nap.Position
		elseif door then
			pen.Home = Vector3.new(door.X, pen.Floor, door.Z)
		end
	end
	return pen
end

function Pens.Circle(name: string, kind: string, center: Vector3, radius: number): Pen
	local pen = blank(name, kind)
	pen.CFrame = CFrame.new(center)
	pen.Size = Vector3.new(radius * 2, 20, radius * 2)
	pen.Floor = center.Y
	pen.Top = center.Y + 20
	pen.Center = center
	pen.Home = center
	pen.Radius = radius
	return pen
end

function Pens.Spare(taken: { Pen }, spots: { CFrame }, keep: number): Vector3?
	local spawn = Site.Spawn().Position
	local best: Vector3? = nil
	local score = -math.huge
	for _, spot in spots do
		local position = Vector3.new(spot.Position.X, Site.Floor, spot.Position.Z)
		if not Site.Inside(position, -keep) then
			continue
		end
		local clear = (position - spawn).Magnitude
		for _, pen in taken do
			local reach = (if pen.Radius then pen.Radius else math.max(pen.Size.X, pen.Size.Z) / 2) + keep
			clear = math.min(clear, ((position - pen.Center) * Vector3.new(1, 0, 1)).Magnitude - reach)
		end
		if clear > score then
			best, score = position, clear
		end
	end
	return best
end

return Pens
