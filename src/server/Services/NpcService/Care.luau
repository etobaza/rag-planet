--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Brain = require(script.Parent.Brain)
local Graves = require(script.Parent.Graves)
local Hazards = require(script.Parent.Hazards)
local Memory = require(script.Parent.Memory)
local Move = require(script.Parent.Move)
local Speech = require(script.Parent.Speech)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type World = Types.World

local Care = {}
local random = Random.new()
local order = { "Adrenaline", "Bandage", "BloodBag", "Antidote", "BurnGel", "Splint", "StitchKit" }
local seekers: { [Npc]: boolean } = {}
local playerHelpers: { [Player]: { Npc } } = {}
local sides = { Vector3.xAxis, Vector3.new(-0.5, 0, 0.866), Vector3.new(-0.5, 0, -0.866) }

local function count(world: World, patient: Npc, task: string): number
	local total = 0
	for _, other in world.Npcs do
		if other.Patient == patient and other.Task == task then
			total += 1
		end
	end
	return total
end

local function needs(body: Body.State, key: string): boolean
	if key == "Adrenaline" then
		return body.Alive and (body.HeartStopped or not body.Conscious)
	elseif key == "Bandage" then
		return Body.Bleeding(body) >= 0.3
	elseif key == "BloodBag" then
		return body.Blood < 70
	elseif key == "Antidote" then
		return body.Poison > 0 or body.Gas > 0
	elseif key == "BurnGel" then
		return body.Burning > 0 or body.Frost >= 20 or body.Scald > 0
	elseif key == "Splint" then
		for _, name in Body.Limbs do
			local limb = body.Limbs[name]
			if limb.Broken and not limb.Splinted and not limb.Severed then
				return true
			end
		end
		return false
	elseif key == "StitchKit" then
		return body.HeartTorn or body.Throat or body.Lungs > 0
	end
	return false
end

local function nextTreatment(body: Body.State): string?
	for _, key in order do
		if needs(body, key) then
			return key
		end
	end
	return nil
end

local function patientDown(patient: Npc): boolean
	return patient.Mode == "Down" or patient.Mode == "Dead" or patient.Mode == "Crawl"
end

function Care.Wants(patient: Npc): string?
	local body = patient.Body
	if patient.Zombie or patient.HeldBy or patient.Holder or not patient.Rig.Model.Parent then
		return nil
	end
	if not body.Alive then
		return if Body.Revivable(body) then "Revive" else "Mourn"
	end
	if body.HeartStopped then
		return "Revive"
	end
	if patientDown(patient) or Body.Trouble(body) >= 1 then
		return "Help"
	end
	return nil
end

local function eligible(helper: Npc, patient: Npc, range: number): boolean
	if helper == patient or helper.Task ~= "" or not Brain.Calm(helper) or helper.Zombie then
		return false
	end
	if
		not helper.Body.Alive
		or not Body.Standing(helper.Body)
		or helper.Body.Burning > 0
		or helper.Fear > 30
	then
		return false
	end
	if helper.Traits.Kindness < 0.2 or Body.Arms(helper.Body) == 0 then
		return false
	end
	local reach = range + (if helper.Traits.Kindness >= 0.68 then NpcConfig.HelpExtraDanger else 0)
	local distance = Move.Distance(helper.Rig.Root.Position, patient.Rig.Root.Position)
	return distance <= reach
end

local function assign(world: World, helper: Npc, patient: Npc, task: string, now: number)
	helper.Task, helper.Patient, helper.CareSlot = task, patient, nil
	helper.Treated, helper.Rounds, helper.Shocks = 0, 0, 0
	Brain.Enter(world, helper, task, "Help", now, nil, nil)
	if task == "Help" or task == "Revive" then
		Speech.Say(world, helper, if helper.Kit then "Medic" else "Rescue", now, true)
	end
end

local function releaseHaul(world: World, helper: Npc)
	local constraint = helper.Constraint
	if constraint then
		constraint:Destroy()
		helper.Constraint = nil
	end
	local carried = helper.Carried
	if carried then
		helper.Carried = nil
		carried.Holder = nil
		if carried.Mode == "Held" and carried.HeldBy == nil then
			carried.Mode = if carried.Body.Alive then "Down" else "Dead"
			world.Set(carried, "Mode", carried.Mode)
			carried.DownSince, carried.Settled = os.clock(), 0
			carried.Body.Down = math.max(carried.Body.Down, NpcConfig.LaidRest)
		end
	end
end

function Care.Release(world: World, helper: Npc)
	if helper.Task ~= "" then
		Move.Stop(helper)
	end
	releaseHaul(world, helper)
	helper.Task, helper.Patient, helper.Hauling, helper.CareSlot = "", nil, false, nil
	Brain.Pose(world, helper, nil)
end

function Care.Assign(world: World, now: number)
	for _, patient in world.Npcs do
		local want = Care.Wants(patient)
		if want == "Help" or want == "Revive" then
			if count(world, patient, want) < NpcConfig.HelpersPerPatient then
				local best, gap = nil, math.huge
				for _, helper in world.Npcs do
					if eligible(helper, patient, NpcConfig.HelpRange) then
						local distance = Move.Distance(helper.Rig.Root.Position, patient.Rig.Root.Position)
						local score = distance - (if helper.Kit then 40 else 0)
						if score < gap then
							best, gap = helper, score
						end
					end
				end
				if best then
					assign(world, best, patient, want, now)
				end
			end
		elseif want == "Mourn" then
			local since = patient.Since
			if
				now - since >= NpcConfig.BuryAfter
				and patient.Grave
				and not patient.CityAway
				and count(world, patient, "Bury") < NpcConfig.BuryHaulers
			then
				for _, helper in world.Npcs do
					if eligible(helper, patient, NpcConfig.BuryRange) then
						assign(world, helper, patient, "Bury", now)
						break
					end
				end
			elseif count(world, patient, "Mourn") < NpcConfig.Mourners then
				for _, helper in world.Npcs do
					if eligible(helper, patient, NpcConfig.MournRange) then
						assign(world, helper, patient, "Mourn", now)
						break
					end
				end
			end
		end
	end
end

local function careSlot(world: World, helper: Npc, target: Npc | Player, center: Vector3): number
	local taken = table.create(#sides, 0)
	for _, other in world.Npcs do
		if
			other.CareSlot
			and (other.Patient == target or (other.Task == "HelpPlayer" and other.Target == target))
		then
			taken[other.CareSlot] += 1
		end
	end
	local best, distance = 1, math.huge
	for index, side in sides do
		local gap = Move.Distance(center + side * 3, helper.Rig.Root.Position)
		if taken[index] < taken[best] or (taken[index] == taken[best] and gap < distance) then
			best, distance = index, gap
		end
	end
	return best
end

local function beside(
	world: World,
	helper: Npc,
	target: Npc | Player,
	center: Vector3,
	scale: number,
	now: number
): boolean
	local slot = helper.CareSlot or careSlot(world, helper, target, center)
	helper.CareSlot = slot
	local at = helper.Rig.Root.Position
	local spacing = 1.45 * (scale + helper.Scale)
	local spot = center + sides[slot] * spacing
	local radius = math.max(1.1, 1.2 * helper.Scale)
	if Move.Distance(at, spot) > radius then
		Move.To(helper, spot, NpcConfig.JogSpeed, now, nil, radius)
		return false
	end
	Move.Stop(helper)
	if math.abs(at.Y - center.Y) > spacing + helper.Rig.Root.Size.Y then
		return false
	end
	Move.Face(helper, center)
	return true
end

local function kneelBy(world: World, helper: Npc, patient: Npc, now: number): boolean
	if not beside(world, helper, patient, Ragdoll.Torso(patient.Rig).Position, patient.Scale, now) then
		return false
	end
	world.Set(helper, "Look", -patient.Id)
	return true
end

local function finish(world: World, helper: Npc, now: number, line: string?)
	local patient = helper.Patient
	Care.Release(world, helper)
	world.Set(helper, "Look", 0)
	if line then
		Speech.Say(world, helper, line, now, true)
	end
	Brain.Enter(world, helper, "Idle", "Idle", now, 2, nil)
	if patient and patient.Body.Alive and patient.Body.Conscious then
		Speech.Say(world, patient, "Thanks", now + 0.5, true)
	end
end

local function cpr(world: World, helper: Npc, patient: Npc, now: number)
	local body = patient.Body
	if body.Alive and not body.HeartStopped then
		body.Pumping = false
		finish(world, helper, now, "Saved")
		return
	end
	if Body.CprBlock(body) then
		body.Pumping = false
		if now - helper.Since > random:NextNumber(NpcConfig.GiveUp[1], NpcConfig.GiveUp[2]) then
			finish(world, helper, now, "GaveUp")
		end
		return
	end
	local loops = NpcConfig.CprCheck + NpcConfig.CprLoop * NpcConfig.CprLoops
	local rounds = if helper.Defib then NpcConfig.CprRoundsDefib else NpcConfig.CprRounds
	if helper.Defib and helper.Shocks < NpcConfig.DefibShocks and helper.Rounds >= 1 then
		Brain.Pose(world, helper, "Defib")
		if now >= helper.StepAt then
			helper.Shocks += 1
			helper.StepAt = now + NpcConfig.DefibCharge + NpcConfig.DefibShock
			Speech.Say(world, helper, "Defib", now, true)
			world.Push(patient, Ragdoll.Torso(patient.Rig), Vector3.new(0, 15, 0))
			if
				random:NextNumber() < NpcConfig.DefibChance
				and world.Treat(patient, "Defibrillator", nil, nil, helper)
			then
				finish(world, helper, now, "Saved")
			end
		end
		return
	end
	Brain.Pose(world, helper, "CPR")
	body.Pumping = true
	if now - helper.StepAt >= loops then
		helper.StepAt = now
		helper.Rounds += 1
		body.Pumping = false
		if Body.CprCheck(body) then
			world.Treat(patient, "Revived", nil, nil, helper)
			finish(world, helper, now, "Saved")
			return
		end
		if helper.Rounds >= rounds then
			finish(world, helper, now, "CprFailed")
			return
		end
		Speech.Say(world, helper, "Cpr", now)
	end
end

local function treat(world: World, helper: Npc, patient: Npc, now: number): boolean
	if not helper.Kit or helper.Treated >= NpcConfig.TreatMax then
		return false
	end
	local key = nextTreatment(patient.Body)
	if not key then
		return false
	end
	Brain.Pose(world, helper, "Treat")
	if helper.Step == 0 then
		helper.Step, helper.StepAt = 1, now + NpcConfig.TreatLands
		Speech.Say(world, helper, "Treat", now)
	elseif now >= helper.StepAt then
		helper.Step, helper.Treated = 0, helper.Treated + 1
		world.Treat(patient, key, nil, nil, helper)
		helper.StepAt = now + NpcConfig.TreatSeconds - NpcConfig.TreatLands
	end
	return true
end

local function startHaul(world: World, helper: Npc, patient: Npc, now: number, carry: boolean): boolean
	if patient.Holder or patient.HeldBy or Move.Held(patient) then
		return false
	end
	if not patient.Rig.Ragdolled then
		world.Ragdoll(patient, now)
	end
	world.Wake(patient)
	local torso = Ragdoll.Torso(patient.Rig)
	if torso.Anchored then
		return false
	end
	patient.Holder, helper.Carried = helper, patient
	if patient.Body.Alive then
		patient.Mode = "Held"
		world.Set(patient, "Mode", "Held")
	end
	local from = Instance.new("Attachment")
	from.Name = "NpcHaulFrom"
	from.Parent = torso
	local to = Instance.new("Attachment")
	to.Name = "NpcHaulTo"
	if carry then
		to.CFrame = CFrame.new(0, 1.1 * helper.Scale, 0.2 * helper.Scale) * CFrame.Angles(math.pi / 2, 0, 0)
		to.Parent = helper.Rig.Parts.UpperTorso or helper.Rig.Root
	else
		to.Parent = helper.Rig.Parts.RightHand or helper.Rig.Root
	end
	local align = Instance.new("AlignPosition")
	align.Name = if carry then "NpcCarry" else "NpcDrag"
	align.Attachment0, align.Attachment1 = from, to
	align.ApplyAtCenterOfMass = true
	align.MaxForce = 3000 * patient.Scale ^ 3
	align.MaxVelocity = 14
	align.Responsiveness = 18
	if carry then
		local turn = Instance.new("AlignOrientation")
		turn.Attachment0, turn.Attachment1 = from, to
		turn.MaxTorque = 1500 * patient.Scale ^ 4
		turn.MaxAngularVelocity = 5
		turn.Responsiveness = 10
		turn.Parent = align
	end
	align.Parent = torso
	align.Destroying:Once(function()
		from:Destroy()
		to:Destroy()
	end)
	helper.Constraint = align
	helper.Home = nil
	helper.Step = if carry then 2 else 3
	helper.StepAt = now + (if carry then NpcConfig.CarrySeconds else NpcConfig.DragSeconds)
	Brain.Pose(world, helper, if carry then "ShoulderCarry" else "Drag")
	Speech.Say(world, helper, "Rescue", now, true)
	return true
end

local function haul(helper: Npc, goal: Vector3, now: number): boolean
	local speed = if helper.Step == 3 then NpcConfig.DragSpeed else NpcConfig.WalkSpeed
	if now >= helper.StepAt or not Move.To(helper, goal, speed, now) or Move.Arrived(helper, 3) then
		Move.Stop(helper)
		return true
	end
	return false
end

local function safety(world: World, helper: Npc, patient: Npc, now: number): Vector3
	local at = patient.Rig.Root.Position
	local fear = Hazards.Inside(patient, now) or Hazards.Inside(helper, now)
	if fear then
		return Move.Away(helper, at, fear.Position, fear.Radius + 8)
	end
	for _, viewer in world.Viewers do
		if viewer.Medic and (viewer.Position - at).Magnitude < 120 then
			return viewer.Position + (at - viewer.Position).Unit * 4
		end
	end
	if helper.CityAway then
		return helper.CityAway(at, nil) or at
	end
	return Move.Near(at, 10)
end

local function help(world: World, helper: Npc, patient: Npc, now: number)
	local body = patient.Body
	if helper.Step == 2 or helper.Step == 3 then
		local goal = helper.Home or safety(world, helper, patient, now)
		helper.Home = goal
		if haul(helper, goal, now) then
			helper.Home = nil
			releaseHaul(world, helper)
			Brain.Pose(world, helper, nil)
			helper.Step = 4
		end
		return
	end
	if not kneelBy(world, helper, patient, now) then
		return
	end
	if body.HeartStopped or not body.Alive then
		helper.Task = "Revive"
		helper.StepAt = now
		return
	end
	if treat(world, helper, patient, now) then
		return
	end
	local inDanger = Hazards.Inside(patient, now) ~= nil or body.Burning > 0
	if helper.Step == 0 and patientDown(patient) and (inDanger or patient.Mode == "Crawl") then
		local carry = patient.Scale <= helper.Scale * NpcConfig.CarryScale and random:NextNumber() < 0.5
		if startHaul(world, helper, patient, now, carry) then
			return
		end
	end
	if patient.Mode == "Down" and body.Alive and body.Conscious and helper.Step ~= 5 then
		if random:NextNumber() < NpcConfig.HandUpChance then
			helper.Step, helper.StepAt = 5, now + NpcConfig.HandUpWait
			Brain.Pose(world, helper, "HandUp")
			Speech.Say(world, helper, "HandUp", now, true)
			body.Down = math.min(body.Down, 0.5)
			return
		end
	end
	if helper.Step == 5 and now < helper.StepAt and patient.Mode == "Down" then
		return
	end
	Speech.Say(world, helper, "Comfort", now)
	finish(world, helper, now, nil)
end

local function mourn(world: World, helper: Npc, patient: Npc, now: number)
	if not kneelBy(world, helper, patient, now) then
		return
	end
	if helper.Step == 0 then
		helper.Step = 1
		helper.StepAt = now + random:NextNumber(NpcConfig.MournSeconds[1], NpcConfig.MournSeconds[2])
		Brain.Pose(world, helper, "Mourn")
		Speech.Say(world, helper, "Mourn", now, true, nil, Lines.Icon.Skull)
	elseif now >= helper.StepAt then
		finish(world, helper, now, nil)
	end
end

local function bury(world: World, helper: Npc, patient: Npc, now: number)
	if helper.Step == 0 then
		if not kneelBy(world, helper, patient, now) then
			return
		end
		for _, other in world.Npcs do
			if other ~= helper and other.Patient == patient and other.Task == "Bury" and other.Hauling then
				helper.Step = 9
				return
			end
		end
		if not startHaul(world, helper, patient, now, false) then
			finish(world, helper, now, nil)
			return
		end
		helper.Hauling = true
		helper.Step, helper.StepAt = 3, now + NpcConfig.BuryDrag
		helper.Home = Graves.Spot(world.Graveyard)
		Speech.Say(world, helper, "Bury", now, true)
		return
	end
	if helper.Step == 9 then
		local leader = nil
		for _, other in world.Npcs do
			if other.Patient == patient and other.Hauling then
				leader = other
			end
		end
		if not leader then
			finish(world, helper, now, nil)
			return
		end
		Move.To(helper, leader.Rig.Root.Position + Vector3.new(3, 0, 0), NpcConfig.WalkSpeed, now)
		return
	end
	if helper.Step == 3 then
		if haul(helper, helper.Home or patient.Rig.Root.Position, now) then
			releaseHaul(world, helper)
			helper.Step, helper.StepAt = 6, now + NpcConfig.BuryDig
			Brain.Pose(world, helper, "Dig")
		end
		return
	end
	if helper.Step == 6 and now >= helper.StepAt then
		local folder = workspace:FindFirstChild("Sandbox")
		local graves = folder and folder:FindFirstChild("Graves")
		if graves then
			Graves.Make(graves, world.Graveyard, patient.Name, patient.Body.Limbs.Head.Severed)
		end
		world.Remove(patient)
		helper.Hauling = false
		helper.Step, helper.StepAt =
			7, now + random:NextNumber(NpcConfig.MournSeconds[1], NpcConfig.MournSeconds[2])
		Brain.Pose(world, helper, "Mourn")
		Speech.Say(world, helper, "Mourn", now, true, nil, Lines.Icon.Skull)
	elseif helper.Step == 7 and now >= helper.StepAt then
		finish(world, helper, now, nil)
	end
end

function Care.Step(world: World, helper: Npc, now: number): boolean
	local patient = helper.Patient
	if helper.Task == "" then
		return false
	end
	if helper.Task == "Bury" and patient and not patient.Rig.Model.Parent and helper.Step == 7 then
		bury(world, helper, patient, now)
		return true
	end
	if
		not patient
		or not patient.Rig.Model.Parent
		or patient.HeldBy
		or patient.Zombie
		or (patient.Holder and patient.Holder ~= helper and helper.Task ~= "Bury")
		or helper.Fear > 40
	then
		Care.Release(world, helper)
		return false
	end
	if now - helper.Since > 90 then
		finish(world, helper, now, nil)
		return true
	end
	local task = helper.Task
	if task == "Revive" then
		if not kneelBy(world, helper, patient, now) then
			return true
		end
		cpr(world, helper, patient, now)
	elseif task == "Help" then
		help(world, helper, patient, now)
	elseif task == "Mourn" then
		mourn(world, helper, patient, now)
	elseif task == "Bury" then
		bury(world, helper, patient, now)
	end
	return true
end

function Care.SelfCare(world: World, npc: Npc, now: number): boolean
	local body = npc.Body
	if npc.State == "SelfCare" then
		if now >= npc.Until then
			if npc.Step == 1 then
				local _, failed = Body.PullOut(body, nil)
				Speech.Say(world, npc, if failed then "Agony" else "Relief", now, true)
			else
				Body.Treat(body, "Bandage", nil, now)
				Speech.Say(world, npc, "Bandaged", now)
			end
			Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
		end
		return true
	end
	if Body.Arms(body) == 0 or npc.Mode == "Chase" then
		return false
	end
	if Body.Lodged(body, nil) then
		Move.Stop(npc)
		Brain.Enter(world, npc, "SelfCare", "Hurt", now, 8, "PullOut")
		npc.Step = 1
		Speech.Say(world, npc, "PullOut", now, true)
		return true
	end
	local bleed = Body.Bleeding(body)
	if bleed > 0.2 and bleed < 1.5 and random:NextNumber() < 0.25 then
		Move.Stop(npc)
		npc.Step = 0
		Brain.Enter(world, npc, "SelfCare", "Hurt", now, NpcConfig.SelfBandage, "Bandage")
		return true
	end
	return false
end

function Care.Seek(world: World, npc: Npc, now: number): boolean
	if npc.State == "SeekMedic" then
		local viewer = npc.Target and npc.Target.Character and npc.Target.Character.PrimaryPart
		if not viewer or now >= npc.Until or Body.Trouble(npc.Body) == 0 then
			seekers[npc] = nil
			npc.Target = nil
			npc.SeekAt = now + NpcConfig.SeekRest
			if Body.Trouble(npc.Body) == 0 then
				Speech.Say(world, npc, "Thanks", now, true)
			end
			Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
			return true
		end
		local goal = viewer.Position + (npc.Rig.Root.Position - viewer.Position).Unit * NpcConfig.SeekStand
		if Move.Distance(npc.Rig.Root.Position, viewer.Position) > NpcConfig.SeekStand + 1 then
			Move.To(npc, goal, NpcConfig.WalkSpeed, now)
		else
			Move.Stop(npc)
			Move.Face(npc, viewer.Position)
		end
		return true
	end
	if now < npc.SeekAt or Body.Trouble(npc.Body) == 0 and npc.Body.Pain < 30 then
		return false
	end
	local busy = 0
	for other in seekers do
		if other.Rig.Model.Parent then
			busy += 1
		else
			seekers[other] = nil
		end
	end
	if busy >= NpcConfig.SeekMax then
		return false
	end
	for _, viewer in world.Viewers do
		if viewer.Medic and (viewer.Position - npc.Rig.Root.Position).Magnitude < NpcConfig.SeekRange then
			if not Memory.Wary(npc, viewer.Player) then
				seekers[npc] = true
				npc.Target = viewer.Player
				Brain.Enter(world, npc, "SeekMedic", "Hurt", now, NpcConfig.SeekWait + 8, nil)
				world.Set(npc, "Look", viewer.Player.UserId)
				Speech.Say(world, npc, "SeekMedic", now, true)
				return true
			end
		end
	end
	return false
end

function Care.HelpPlayer(world: World, now: number)
	for player, list in playerHelpers do
		for index = #list, 1, -1 do
			if list[index].Task ~= "HelpPlayer" or list[index].Target ~= player then
				table.remove(list, index)
			end
		end
		if #list == 0 or not player.Parent then
			playerHelpers[player] = nil
		end
	end
	for _, viewer in world.Viewers do
		local player = viewer.Player
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			humanoid
			and humanoid.Health > 0
			and (viewer.Down or humanoid.Health < humanoid.MaxHealth)
			and player:GetAttribute("Walking") == true
			and (player:GetAttribute("Stars") or 0) == 0
			and viewer.Helpers
			and not viewer.Armed
		then
			local list = playerHelpers[viewer.Player] or {}
			playerHelpers[viewer.Player] = list
			for _, npc in world.Npcs do
				if #list >= NpcConfig.HelpersPerPatient then
					break
				end
				local range = if npc.Kit then NpcConfig.HelpPlayerMedicRange else NpcConfig.HelpPlayerRange
				local entry = npc.Memory[viewer.Player.UserId]
				local grudge = entry and now - entry.HitAt < NpcConfig.HelpPlayerGrudge
				local ok = npc.Task == ""
					and Brain.Calm(npc)
					and not npc.Zombie
					and Body.Standing(npc.Body)
					and Body.Arms(npc.Body) > 0
					and not grudge
					and not Memory.Wary(npc, viewer.Player)
				if
					ok
					and npc.Body.Burning <= 0
					and (npc.Rig.Root.Position - viewer.Position).Magnitude < range
				then
					npc.Task, npc.Target, npc.Step, npc.CareSlot = "HelpPlayer", viewer.Player, 0, nil
					Brain.Enter(world, npc, "HelpPlayer", "Help", now, 30, nil)
					Speech.Say(world, npc, "HelpPlayer", now, true)
					table.insert(list, npc)
				end
			end
		end
	end
end

local function finishPlayer(world: World, npc: Npc, now: number)
	Move.Stop(npc)
	npc.Task, npc.Target, npc.CareSlot = "", nil, nil
	world.Set(npc, "Look", 0)
	Brain.Enter(world, npc, "Idle", "Idle", now, 2, nil)
end

local function attending(player: Player, npc: Npc): boolean
	local list = playerHelpers[player]
	if list then
		for _, other in list do
			if other ~= npc and other.Task == "HelpPlayer" and other.Target == player and other.Step > 0 then
				return true
			end
		end
	end
	return false
end

function Care.StepPlayer(world: World, npc: Npc, now: number): boolean
	if npc.Task ~= "HelpPlayer" then
		return false
	end
	if npc.State ~= "HelpPlayer" then
		npc.Task, npc.Target, npc.CareSlot = "", nil, nil
		return false
	end
	local player = npc.Target
	local character = player and player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character.PrimaryPart
	local down = character and character:GetAttribute("Ragdoll") == true
	if
		not player
		or not character
		or not root
		or not humanoid
		or humanoid.Health <= 0
		or now >= npc.Until
		or player:GetAttribute("Walking") ~= true
		or (not down and humanoid.Health >= humanoid.MaxHealth)
		or npc.Body.Burning > 0
		or Memory.Wary(npc, player)
	then
		finishPlayer(world, npc, now)
		return true
	end
	if not beside(world, npc, player, root.Position, character:GetScale(), now) then
		npc.Step = 0
		Brain.Pose(world, npc, nil)
		return true
	end
	world.Set(npc, "Look", player.UserId)
	if npc.Step == 0 then
		if attending(player, npc) then
			Brain.Pose(world, npc, "Kneel")
			return true
		end
		npc.Step, npc.StepAt = 1, now + 0.8
		Brain.Pose(world, npc, "ClaspHands")
	elseif now >= npc.StepAt then
		if npc.Step == 1 and humanoid.Health < humanoid.MaxHealth then
			npc.Step, npc.StepAt = 2, now + NpcConfig.HelpPlayerTreat
			Brain.Pose(world, npc, "Treat")
			return true
		end
		if npc.Step == 2 then
			humanoid.Health = humanoid.MaxHealth
		end
		if down then
			if npc.Step ~= 3 then
				npc.Step, npc.StepAt = 3, now + 0.8
				Brain.Pose(world, npc, "HandUp")
				Speech.Say(world, npc, "HandUp", now, true)
				return true
			end
			world.Services.CombatService:Topple(player, 0)
		end
		Memory.Helped(world, npc, player, now)
		finishPlayer(world, npc, now)
	end
	return true
end

return Care
