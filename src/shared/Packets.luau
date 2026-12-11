--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packet = require(ReplicatedStorage.Packages.Packet)

local Packets = {
	Ping = Packet("Ping"):Response(Packet.NumberF64),
	FlightInput = Packet("FlightInput", Packet.Vector3F32, Packet.Boolean8, Packet.Boolean8, Packet.NumberU8),
	FlightAction = Packet("FlightAction", Packet.NumberU8),
	DistrictSync = Packet("DistrictSync", Packet.NumberU8),
	ShockFront = Packet("ShockFront", Packet.NumberU8, Packet.Vector3F32, Packet.NumberF32),
	NearbyPilot = Packet(
		"NearbyPilot",
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.Vector3F32,
		Packet.NumberF32
	),
	FlightState = Packet(
		"FlightState",
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.Vector3F32,
		Packet.NumberF32,
		Packet.NumberU8,
		Packet.NumberF64,
		Packet.NumberF32
	),
	CityImpacts = Packet(
		"CityImpacts",
		Packet.NumberU8,
		Packet.NumberF64,
		Packet.BufferLong,
		Packet.Boolean8
	),
	ToolEquip = Packet("ToolEquip", Packet.NumberU8),
	ToolLoadout = Packet("ToolLoadout", Packet.NumberU8, Packet.NumberU8),
	ToolFire = Packet("ToolFire", Packet.NumberU8, Packet.Vector3F32, Packet.Vector3F32, Packet.NumberF32),
	ToolHit = Packet("ToolHit", Packet.NumberU8, Packet.Instance, Packet.Vector3F32, Packet.Vector3F32),
	GrabStart = Packet("GrabStart", Packet.Instance, Packet.Vector3F32):Response(Packet.Boolean8),
	GrabEnd = Packet("GrabEnd", Packet.Vector3F32),
	SandboxAction = Packet("SandboxAction", Packet.NumberU8, Packet.Vector3F32),
	SandboxFx = Packet("SandboxFx", Packet.BufferLong),
	SandboxStandins = Packet("SandboxStandins", Packet.BufferLong),
	SandboxMark = Packet("SandboxMark", Packet.Instance, Packet.NumberU8, Packet.Vector3F32),
	SandboxRubble = Packet("SandboxRubble", Packet.Instance, Packet.BufferLong),
	SandboxTopple = Packet(
		"SandboxTopple",
		Packet.Instance,
		Packet.BufferLong,
		Packet.Vector3F32,
		Packet.Vector3F32,
		Packet.NumberF32
	),
	SandboxShot = Packet(
		"SandboxShot",
		Packet.NumberU8,
		Packet.Instance,
		Packet.Vector3F32,
		Packet.Vector3F32,
		Packet.NumberF64
	),
	SandboxPush = Packet("SandboxPush", Packet.Instance, Packet.Vector3F32),
	SandboxKnock = Packet(
		"SandboxKnock",
		Packet.Vector3F32,
		Packet.NumberF32,
		Packet.NumberF32,
		Packet.NumberF32,
		Packet.NumberF32
	),
	SandboxNotice = Packet("SandboxNotice", Packet.NumberU8, Packet.NumberU16),
	HandTear = Packet("HandTear", Packet.Instance),
	GadgetUse = Packet(
		"GadgetUse",
		Packet.NumberU8,
		Packet.NumberU8,
		Packet.Instance,
		Packet.Vector3F32,
		Packet.Vector3F32
	),
	GadgetFx = Packet("GadgetFx", Packet.NumberU8, Packet.Instance, Packet.Vector3F32, Packet.Vector3F32),
	LabClick = Packet("LabClick", Packet.NumberU8, Packet.Instance, Packet.Vector3F32),
	EventStart = Packet(
		"EventStart",
		Packet.NumberU8,
		Packet.NumberU32,
		Packet.NumberF64,
		Packet.Vector3F32,
		Packet.NumberF32
	),
	EventRequest = Packet("EventRequest", Packet.NumberU8):Response(Packet.NumberU8),
	EventSync = Packet("EventSync"),
	EventTally = Packet("EventTally", Packet.NumberU8, Packet.NumberU16, Packet.Boolean8),
	Headline = Packet("Headline", Packet.String),
	ProgressAction = Packet("ProgressAction", Packet.NumberU8, Packet.NumberF64):Response(Packet.NumberU8),
	ProgressSetting = Packet("ProgressSetting", Packet.NumberU8, Packet.NumberF64),
	StuntScored = Packet("StuntScored", Packet.NumberU8, Packet.NumberF32, Packet.NumberU8),
	NpcScan = Packet("NpcScan", Packet.Instance),
	AvatarAim = Packet("AvatarAim", Packet.NumberS8, Packet.NumberS8),
	GiftNotice = Packet("GiftNotice", Packet.NumberF64, Packet.String),
	SetPvp = Packet("SetPvp", Packet.Boolean8),
	MultiplayerAction = Packet("MultiplayerAction", Packet.NumberU8, Packet.NumberU8, Packet.String):Response(
		Packet.NumberU8
	),
	MultiplayerList = Packet("MultiplayerList"):Response(Packet.BufferLong),
	MultiplayerFriends = Packet("MultiplayerFriends", Packet.BufferLong):Response(Packet.BufferLong),
	MultiplayerNotice = Packet("MultiplayerNotice", Packet.NumberU8),
	VehicleAct = Packet("VehicleAct", Packet.NumberU8, Packet.NumberF32, Packet.NumberF32),
	VehiclePush = Packet("VehiclePush", Packet.Instance, Packet.Vector3F32, Packet.Vector3F32),
	VehicleCue = Packet("VehicleCue", Packet.NumberU8, Packet.Instance, Packet.Vector3F32, Packet.Vector3F32),
	NpcTalk = Packet("NpcTalk", Packet.Instance, Packet.NumberU8, Packet.NumberU16, Packet.NumberU8),
	AnimalCommand = Packet("AnimalCommand", Packet.Instance, Packet.NumberU8, Packet.Instance),
	StreetProps = Packet("StreetProps", Packet.NumberU8, Packet.BufferLong),
	StreetPropSync = Packet("StreetPropSync"):Response(Packet.BufferLong),
	StreetPropHit = Packet("StreetPropHit", Packet.NumberU32, Packet.Vector3F32),
	FolkPromote = Packet("FolkPromote", Packet.Vector3F32, Packet.NumberF32, Packet.NumberF32):Response(
		Packet.NumberU32
	),
	FolkStrike = Packet(
		"FolkStrike",
		Packet.Vector3F32,
		Packet.NumberF32,
		Packet.NumberF32,
		Packet.NumberU8,
		Packet.NumberU8,
		Packet.NumberU8,
		Packet.Vector3F32,
		Packet.Vector3F32
	):Response(Packet.NumberU32),
	TrafficTake = Packet("TrafficTake", Packet.NumberU16, Packet.Vector3F32, Packet.NumberF32):Response(
		Packet.Boolean8
	),
	TrafficCrash = Packet(
		"TrafficCrash",
		Packet.NumberU16,
		Packet.Vector3F32,
		Packet.NumberF32,
		Packet.Vector3F32,
		Packet.NumberU16,
		Packet.NumberU8
	),
	TrafficBlast = Packet("TrafficBlast", Packet.Vector3F32, Packet.NumberF32, Packet.Boolean8),
	TrafficShell = Packet("TrafficShell", Packet.Vector3F32),
	TrafficHit = Packet("TrafficHit", Packet.NumberU16, Packet.Instance, Packet.NumberF32),
	TrafficPark = Packet("TrafficPark", Packet.NumberS8, Packet.NumberS8, Packet.NumberU16):Response(
		Packet.Boolean8
	),
	FlightFeat = Packet("FlightFeat", Packet.NumberU8, Packet.NumberU16, Packet.NumberU8),
	LawNotice = Packet("LawNotice", Packet.NumberU8, Packet.NumberU8, Packet.NumberU8),
	LawRocket = Packet("LawRocket", Packet.Vector3F32, Packet.Vector3F32, Packet.NumberF32),
	LawCover = Packet("LawCover", Packet.Instance, Packet.Vector3F32),
	BoatTake = Packet("BoatTake", Packet.NumberS8, Packet.NumberS8, Packet.NumberU8):Response(
		Packet.Boolean8
	),
}

return Packets
