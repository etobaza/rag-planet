--!strict

local Cue = {}
local player: ((name: string) -> ())? = nil

function Cue.Bind(play: ((name: string) -> ())?)
	player = play
end

function Cue.Play(name: string)
	local play = player
	if play then
		play(name)
	end
end

return Cue
