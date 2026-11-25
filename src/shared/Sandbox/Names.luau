--!strict

local male = table.freeze({
	"Barry",
	"Doug",
	"Gus",
	"Herb",
	"Lenny",
	"Milo",
	"Nigel",
	"Otis",
	"Percy",
	"Rex",
	"Stan",
	"Ted",
	"Vince",
	"Wally",
	"Bruno",
	"Clive",
	"Dexter",
	"Ernie",
	"Floyd",
	"Gordy",
	"Hank",
	"Irving",
	"Jasper",
	"Kurt",
	"Lloyd",
	"Marty",
	"Norm",
	"Oswald",
	"Rudy",
	"Sid",
	"Tobias",
	"Wendell",
})

local female = table.freeze({
	"Agnes",
	"Bev",
	"Carol",
	"Dot",
	"Edna",
	"Fern",
	"Gail",
	"Hazel",
	"Ida",
	"June",
	"Kit",
	"Lou",
	"Mabel",
	"Nell",
	"Opal",
	"Peg",
	"Rita",
	"Sue",
	"Trudy",
	"Viv",
	"Wanda",
	"Bonnie",
	"Cleo",
	"Daisy",
	"Elsie",
	"Flo",
	"Greta",
	"Hattie",
	"Ivy",
	"Mavis",
	"Polly",
	"Rosa",
})

local stride = 37

local Names = {
	Male = male,
	Female = female,
}

function Names.Count(): number
	return #male + #female
end

function Names.Get(id: number): (string, boolean)
	local index = (math.floor(id) * stride) % (#male + #female) + 1
	if index <= #male then
		return male[index], false
	end
	return female[index - #male], true
end

return table.freeze(Names)
