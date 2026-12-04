--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Directory = require(ReplicatedStorage.Multiplayer.Directory)

export type Trip = {
	Options: TeleportOptions,
	Tries: number,
	Until: number,
}

export type Travel = {
	Trips: { [Player]: Trip },
	Notify: (player: Player, result: number) -> (),
}

export type Cache = {
	Records: { Directory.Record }?,
	At: number,
	Waiting: { thread }?,
}

export type Server = {
	Map: MemoryStoreSortedMap,
	Id: string,
	Reserved: string,
	Code: string?,
	Flags: number,
	Started: number,
	Region: string,
	Listed: boolean,
	Cache: Cache,
}

export type Published = "Listed" | "Taken" | "Failed"

return nil
