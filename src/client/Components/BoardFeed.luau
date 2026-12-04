--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicaClient = require(ReplicatedStorage.Packages.ReplicaClient)
local Vide = require(ReplicatedStorage.Packages.Vide)

export type Row = { UserId: number, Name: string, Value: number }

local BoardFeed = {}

local data = Vide.source(nil :: { [string]: any }?)
local listening = false

local function listen()
	if listening then
		return
	end
	listening = true
	ReplicaClient.OnNew("Boards", function(replica: any)
		data(table.clone(replica.Data))
		replica:OnChange(function()
			data(table.clone(replica.Data))
		end)
	end)
end

function BoardFeed.Rows(board: string): () -> { Row }?
	listen()
	return Vide.derive(function(): { Row }?
		local current = data()
		local rows = if current then current[board] else nil
		return if type(rows) == "table" then rows else nil
	end)
end

return BoardFeed
