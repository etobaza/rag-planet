--!strict

local Types = require(script.Parent.Types)

local Jobs = {}

function Jobs.Every(
	context: Types.Context,
	name: string,
	interval: number,
	step: (dt: number) -> boolean?
): Types.Job
	local now = os.clock()
	local job: Types.Job = {
		Name = "Sandbox Playground " .. name,
		Interval = interval,
		Next = now + interval,
		Last = now,
		Step = step,
		Dead = false,
	}
	table.insert(context.Jobs, job)
	return job
end

function Jobs.Stop(job: Types.Job?)
	if job then
		job.Dead = true
	end
end

function Jobs.Run(context: Types.Context)
	local list = context.Jobs
	if #list == 0 then
		return
	end
	local now = os.clock()
	local index = 1
	while index <= #list do
		local job = list[index]
		if not job.Dead and now >= job.Next then
			local dt = math.min(now - job.Last, 0.5)
			job.Last, job.Next = now, now + job.Interval
			debug.profilebegin(job.Name)
			local keep = job.Step(dt)
			debug.profileend()
			if keep == false then
				job.Dead = true
			end
		end
		if job.Dead then
			list[index] = list[#list]
			list[#list] = nil
		else
			index += 1
		end
	end
end

return Jobs
