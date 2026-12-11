--!strict

local Expression = require(script.Parent.Parent.Expression)
local Gait = require(script.Parent.Parent.Gait)
local Types = require(script.Parent.Parent.Types)

type View = Types.View
type Targets = {
	Sit: number,
	Lie: number,
	Rear: number,
	Low: number,
	Jaw: number,
	Nod: number,
	Turn: number,
	Wag: number,
	Roll: number,
	Hop: number,
	Lean: number,
	Curl: number,
}

local Quad = {}
local tau = math.pi * 2
local angles = CFrame.Angles

local strides: { [string]: number } = { Bear = 5, Bull = 4.4, Dog = 1.8, Cat = 1.1, Gorilla = 2.8 }
local runs: { [string]: number } = { Bear = 20, Bull = 20, Dog = 10, Cat = 6, Gorilla = 12 }

local function blank(): Targets
	return {
		Sit = 0,
		Lie = 0,
		Rear = 0,
		Low = 0,
		Jaw = 0,
		Nod = 0,
		Turn = 0,
		Wag = 0.15,
		Roll = 0,
		Hop = 0,
		Lean = 0,
		Curl = 0,
	}
end

local function chew(t: number, every: number): number
	return Gait.Pulse(t, every, 0.55)
end

local function bear(view: View, t: number, targets: Targets)
	local state = view.State
	if state == "Rear" then
		targets.Rear, targets.Jaw, targets.Nod = 1, 0.9, 0.5
	elseif state == "Rake" then
		targets.Rear, targets.Jaw, targets.Nod = 0.45, 0.6, 0.1
	elseif state == "Pounce" then
		targets.Hop, targets.Lean, targets.Jaw = Gait.Window(t, 0, 0.8) * 1.6, 0.25, 0.7
	elseif state == "Bite" then
		targets.Nod, targets.Jaw, targets.Lean = -0.35, if t < 0.4 then 1 else 0.1, 0.15
	elseif state == "DragDown" then
		targets.Nod, targets.Low, targets.Lean = -0.55 + math.sin(t * 9) * 0.2, 0.3, -0.1
	elseif state == "Meal" then
		targets.Nod, targets.Low, targets.Jaw = -0.5, 0.35, chew(t, 0.85)
	elseif state == "Snap" then
		targets.Rear, targets.Jaw = Gait.Window(t, 0, 0.8) * 0.6, 0.9
	elseif state == "Idle" or state == "Rest" then
		targets.Nod = math.sin(t * 0.7) * 0.1 - 0.1
	end
end

local function bull(view: View, t: number, targets: Targets)
	local state = view.State
	if state == "Eat" then
		targets.Nod = -0.95 + math.sin(t * 2.4) * 0.06
	elseif state == "Graze" then
		targets.Nod = -0.35 + math.sin(t * 1.3) * 0.08
	elseif state == "Face" then
		targets.Nod = -0.25
	elseif state == "Paw" then
		targets.Nod, targets.Low = -0.5, 0.1
	elseif state == "Bellow" then
		targets.Nod, targets.Rear = 0.55, 0.12
	elseif state == "Charge" then
		targets.Nod, targets.Lean = -0.65, 0.08
	elseif state == "Carry" then
		targets.Nod, targets.Roll = 0.35, 0
	elseif state == "Skid" then
		targets.Lean = -0.18
	elseif state == "Snap" then
		targets.Nod = if t < 0.25 then -0.6 else 0.6
	end
end

local function dog(view: View, t: number, targets: Targets)
	local state = view.State
	local wag = 0.15
	if state == "Home" or state == "Lie" or state == "Sleep" or state == "LieDown" then
		targets.Lie = 1
		targets.Curl = if state == "Sleep" or state == "Home" then 1 else 0
		targets.Nod = if state == "Sleep" then -0.3 else 0
	elseif state == "Sit" or state == "SitStay" or state == "SitDown" or state == "Perch" then
		targets.Sit = 1
		wag = if state == "SitStay" then 0.8 else 0.2
	elseif state == "Bark" then
		targets.Nod, targets.Jaw, targets.Hop = 0.2, Gait.Pulse(t, 0.26, 0.5), Gait.Pulse(t, 0.4, 0.4) * 0.15
		wag = 0.6
	elseif state == "Lunge" then
		targets.Lean, targets.Hop, targets.Jaw = 0.25, Gait.Window(t, 0, 0.75) * 1.1, 1
	elseif state == "Drag" then
		targets.Nod, targets.Low, targets.Lean = -0.45, 0.25, -0.15
	elseif state == "Worry" then
		targets.Nod, targets.Low, targets.Turn = -0.35, 0.3, math.sin(t * 22) * 0.6
		targets.Roll = math.sin(t * 22) * 0.12
	elseif state == "Gnaw" then
		targets.Lie, targets.Nod, targets.Jaw = 0.8, -0.4, chew(t, 0.6)
	elseif state == "Tug" then
		targets.Lean, targets.Low, targets.Turn = -0.2, 0.4, math.sin(t * 6) * 0.3
	elseif state == "Pant" then
		targets.Jaw = 0.35 + math.sin(t * 38) * 0.15
		wag = 0.4
	elseif state == "Sniff" then
		targets.Nod, targets.Turn = -0.75, math.sin(t * 2.2) * 0.5
	elseif state == "Wag" or state == "Happy" or state == "Greet" then
		wag = 1
		targets.Hop = if state == "Happy" then Gait.Pulse(t, 0.55, 0.45) * 0.25 else 0
		targets.Nod = 0.2
	elseif state == "Petted" then
		wag, targets.Nod, targets.Roll, targets.Low = 1, 0.35, 0.12, 0.15
	elseif state == "RollOver" then
		targets.Lie, targets.Roll = 1, Gait.Window(t, 0.2, 2.2) * math.pi
	elseif state == "PlayBow" then
		targets.Lean, targets.Low, wag = -0.35, 0.2, 1
	elseif state == "Stretch" then
		targets.Lean, targets.Low = -0.3, 0.25
	elseif state == "LookAround" then
		targets.Turn = math.sin(t * 1.1) * 0.8
	elseif state == "Ignore" then
		targets.Turn = 0.9
	elseif state == "Snap" then
		targets.Lean, targets.Jaw = Gait.Window(t, 0, 0.6) * 0.3, 0.9
	end
	targets.Wag = wag
end

local function cat(view: View, t: number, targets: Targets)
	local state = view.State
	dog(view, t, targets)
	if state == "Groom" then
		targets.Sit, targets.Turn, targets.Nod = 1, 1.25, -0.45 + math.sin(t * 7) * 0.08
	elseif state == "Loaf" then
		targets.Lie, targets.Curl = 1, 0.4
	elseif state == "Bat" then
		targets.Sit = 0.6
	elseif state == "JumpUp" or state == "JumpDown" then
		targets.Low = if t < 0.35 then 0.6 else 0
		targets.Lean = if t < 0.35 then 0 else 0.25
	end
end

local function sense(view: View, t: number, targets: Targets, rig: string)
	local state = view.State
	if state == "Alert" then
		targets.Nod, targets.Wag = 0.25, 0.05
	elseif state == "Startle" then
		targets.Hop, targets.Lean = Gait.Window(t, 0, 0.5) * 0.7, -0.15
	elseif state == "Cower" or state == "Whine" then
		targets.Low, targets.Nod, targets.Lie, targets.Wag = 0.7, -0.35, 0.25, 0
	elseif state == "Howl" then
		targets.Sit, targets.Nod, targets.Jaw = 1, 0.95, 0.55 + math.sin(t * 3) * 0.1
	elseif state == "Stalk" then
		targets.Low, targets.Nod, targets.Wag = 0.35, -0.15, 0.05
	elseif state == "Beg" then
		targets.Sit, targets.Rear = 1, if rig == "Bear" then 0.55 else 0.2
		targets.Nod = 0.35 + Gait.Pulse(t, 1.2, 0.4) * 0.15
	elseif state == "Stand" then
		targets.Rear, targets.Nod = 1, 0.3 + math.sin(t * 5) * 0.06
	elseif state == "Sniff" and rig ~= "Dog" and rig ~= "Cat" then
		targets.Nod, targets.Turn = -0.5, math.sin(t * 2.2) * 0.4
	elseif state == "Arch" then
		targets.Hop, targets.Lean, targets.Jaw, targets.Wag = 0.25, -0.12, 0.7, 0
	elseif state == "Nudge" then
		targets.Nod, targets.Lean, targets.Wag = -0.35 + Gait.Pulse(t, 0.8, 0.4) * 0.35, 0.12, 0.7
	elseif state == "Retreat" then
		targets.Low, targets.Wag = 0.2, 0
	end
	local overlay, weight = Expression.Active(view, os.clock())
	if overlay == "Growl" then
		targets.Jaw, targets.Low = math.max(targets.Jaw, 0.55 * weight), targets.Low + 0.2 * weight
	elseif overlay == "Snort" then
		targets.Nod -= 0.3 * weight
	elseif overlay == "Hop" then
		targets.Hop += 0.6 * weight
	end
	local mood: string? = view.Extra.Mood
	if mood == "Playful" then
		targets.Wag = math.max(targets.Wag, 0.85)
	elseif mood == "Afraid" or mood == "Startled" then
		targets.Wag, targets.Low = math.min(targets.Wag, 0.05), targets.Low + 0.1
	end
end

local function gorilla(view: View, t: number, targets: Targets)
	local state = view.State
	if state == "Sit" then
		targets.Sit = 1
	elseif state == "Beat" then
		targets.Rear, targets.Nod = 1, 0.35
	elseif state == "Grab" then
		targets.Rear, targets.Lean = 0.55, 0.1
	elseif state == "Swat" or state == "Snap" or state == "Rip" or state == "Throw" or state == "Hurl" then
		targets.Rear = 0.6
	elseif state == "Slam" then
		targets.Rear, targets.Roll = 0.75, math.sin(t / 0.55 * math.pi) * 0.4
	elseif state == "Pound" then
		targets.Rear = if t < 1.55 then 0.95 else 0.25
		targets.Nod = 0.4
	end
end

local function gorillaArms(view: View, t: number, rear: number): (CFrame, CFrame)
	local state = view.State
	local counter = -rear * 1.15
	local left, right = angles(counter, 0, 0), angles(counter, 0, 0)
	if state == "Beat" then
		local beat = t * 8
		left = angles(1.7 + math.max(0, math.sin(beat)) * 0.5, 0, -0.5)
		right = angles(1.7 + math.max(0, -math.sin(beat)) * 0.5, 0, 0.5)
	elseif state == "Grab" then
		left, right = angles(1.25, 0, -0.25), angles(1.25, 0, 0.25)
	elseif state == "Swat" or state == "Snap" then
		local swing = math.clamp(t / 0.6, 0, 1)
		right = angles(1.1, 0, 1.2 - swing * 2.4)
		left = angles(0.6, 0, -0.3)
	elseif state == "Rip" then
		local pull = math.clamp((t - 0.3) / 0.3, 0, 1)
		left, right = angles(1.3, 0, -0.2 - pull), angles(1.3, 0, 0.2 + pull)
	elseif state == "Slam" then
		local side = math.sin(t / 0.55 * math.pi)
		left, right = angles(2.4 - side * 0.8, 0, -0.3), angles(2.4 + side * 0.8, 0, 0.3)
	elseif state == "Pound" then
		local up = if t < 1.55 then math.min(1, t / 0.6) else math.max(0, 1 - (t - 1.55) / 0.12)
		left, right = angles(-0.3 + up * 2.9, 0, -0.2), angles(-0.3 + up * 2.9, 0, 0.2)
	elseif state == "Throw" or state == "Hurl" then
		local swing = math.clamp(t / 0.7, 0, 1)
		local arc = -0.8 + swing * 3.2
		left, right = angles(arc, 0, -0.2), angles(arc, 0, 0.2)
	end
	return left, right
end

local function reset(targets: Targets)
	targets.Sit, targets.Lie, targets.Rear, targets.Low = 0, 0, 0, 0
	targets.Jaw, targets.Nod, targets.Turn, targets.Wag = 0, 0, 0, 0.15
	targets.Roll, targets.Hop, targets.Lean, targets.Curl = 0, 0, 0, 0
end

local function targetsFor(view: View, t: number): Targets
	local existing: Targets? = view.Extra.Targets
	local targets: Targets = existing or blank()
	if existing then
		reset(targets)
	else
		view.Extra.Targets = targets
	end
	local rig = view.Rig.Kind
	if rig == "Bear" then
		bear(view, t, targets)
	elseif rig == "Bull" then
		bull(view, t, targets)
	elseif rig == "Gorilla" then
		gorilla(view, t, targets)
	elseif rig == "Cat" then
		cat(view, t, targets)
	else
		dog(view, t, targets)
	end
	sense(view, t, targets, rig)
	return targets
end

local function ease(view: View, targets: Targets, dt: number)
	local fast = if view.State == "SitDown" or view.State == "LieDown" or view.State == "GetUp" then 4 else 7
	Gait.Ease(view, "Sit", targets.Sit, fast, dt)
	Gait.Ease(view, "Lie", targets.Lie, fast * 0.8, dt)
	Gait.Ease(view, "Rear", targets.Rear, 6, dt)
	Gait.Ease(view, "Low", targets.Low, 8, dt)
	Gait.Ease(view, "Jaw", targets.Jaw, 18, dt)
	Gait.Ease(view, "Nod", targets.Nod, 8, dt)
	Gait.Ease(view, "Turn", targets.Turn, 10, dt)
	Gait.Ease(view, "Wag", targets.Wag, 4, dt)
	Gait.Ease(view, "Roll", targets.Roll, 9, dt)
	Gait.Ease(view, "Hop", targets.Hop, 14, dt)
	Gait.Ease(view, "Lean", targets.Lean, 7, dt)
	Gait.Ease(view, "Curl", targets.Curl, 3, dt)
end

local function legNames(view: View): (string, string, string, string)
	if view.Rig.Kind == "Gorilla" then
		return "ArmL", "ArmR", "LegL", "LegR"
	end
	return "LegFL", "LegFR", "LegBL", "LegBR"
end

local function special(view: View, t: number, front: number): CFrame?
	local state = view.State
	local rig = view.Rig.Kind
	if rig == "Bull" and state == "Paw" then
		return angles(math.sin(t * tau / 0.45) * 0.55 + 0.2, 0, 0)
	elseif rig == "Bear" and (state == "Rake" or state == "Snap") then
		local swing = math.clamp(t / 0.6, 0, 1)
		return angles(1.2 - front, 0, 0.9 - swing * 1.8)
	elseif rig == "Cat" and state == "Bat" then
		return angles(1.1 + Gait.Pulse(t, 0.7, 0.4) * 0.8, 0, -0.2)
	end
	return nil
end

function Quad.Pose(view: View, dt: number, _now: number)
	local t = view.Elapsed
	local rigKind = view.Rig.Kind
	local targets = targetsFor(view, t)
	ease(view, targets, dt)
	local sit, lie, rear = Gait.Get(view, "Sit"), Gait.Get(view, "Lie"), Gait.Get(view, "Rear")
	local low, hop, lean, roll =
		Gait.Get(view, "Low"), Gait.Get(view, "Hop"), Gait.Get(view, "Lean"), Gait.Get(view, "Roll")
	local speed = view.Speed
	local run = runs[rigKind] or 10
	local phase = Gait.Advance(view, dt, strides[rigKind] or 3)
	local moving = math.clamp(speed / (run * 0.35), 0, 1) * (1 - lie) * (1 - sit)
	local gallop = math.clamp((speed - run * 0.55) / (run * 0.45), 0, 1)
	local swing = (0.38 + gallop * 0.32) * moving
	local fl, fr, bl, br = legNames(view)
	local frontHeight = view.Rig.Joints[view.Rig.Index[fl]].Y
	local breathe = Expression.Breath(view, dt, if view.State == "Sleep" then 1.6 else 2.6) * 0.012
	local bob = math.abs(math.sin(phase)) * 0.05 * frontHeight * moving * (1 + gallop)
	local rearAngle = rear * (if rigKind == "Gorilla" then 1.15 else 1.05)
	local sitAngle = sit * (if rigKind == "Gorilla" then 0.9 else 0.55)
	local pitch = rearAngle + sitAngle - lean + math.sin(phase * 2) * 0.05 * gallop
	view.Body = Gait.Pivot(view, angles(pitch, 0, roll) * CFrame.new(0, breathe * frontHeight, 0))
	view.Lift = bob + hop - low * frontHeight * 0.25 - lie * frontHeight * 0.82 - sit * frontHeight * 0.35
	local offsetFR = if gallop > 0.5 then 0.45 else math.pi
	local offsetBR = if gallop > 0.5 then math.pi + 0.45 else 0
	local frontFix = -(rearAngle + sitAngle) + lean
	local frontLeft = angles(Gait.Swing(phase, 0, swing) + frontFix * (1 - rear * 0.4) + lie * 1.4, 0, 0)
	local frontRight =
		angles(Gait.Swing(phase, offsetFR, swing) + frontFix * (1 - rear * 0.4) + lie * 1.4, 0, 0)
	local backFix = -(rearAngle + sitAngle) + lean + sit * 1.35 + lie * 1.15
	local backLeft = angles(Gait.Swing(phase, math.pi, swing) + backFix, 0, 0)
	local backRight = angles(Gait.Swing(phase, offsetBR, swing) + backFix, 0, 0)
	if rigKind == "Gorilla" then
		frontLeft, frontRight = gorillaArms(view, t, rear)
		if view.State == "Calm" or view.State == "Run" or view.State == "Rest" or view.State == "Grunt" then
			frontLeft = angles(Gait.Swing(phase, 0, swing * 1.2) - (rearAngle + sitAngle), 0, 0)
			frontRight = angles(Gait.Swing(phase, math.pi, swing * 1.2) - (rearAngle + sitAngle), 0, 0)
		end
		backLeft = angles(Gait.Swing(phase, math.pi, swing) - (rearAngle + sitAngle) + sit * 1.4, 0, 0)
		backRight = angles(Gait.Swing(phase, 0, swing) - (rearAngle + sitAngle) + sit * 1.4, 0, 0)
	else
		local paw = special(view, t, rearAngle)
		if paw then
			frontRight = paw
			if rigKind == "Bear" then
				frontLeft = angles(1.2 - rearAngle, 0, -0.9 + math.clamp((t - 0.45) / 0.45, 0, 1) * 1.8)
			end
		end
	end
	Gait.Set(view, fl, frontLeft)
	Gait.Set(view, fr, frontRight)
	Gait.Set(view, bl, backLeft)
	Gait.Set(view, br, backRight)
	local yaw, lookPitch = Gait.Look(view, "Head", 0.9, 0.6)
	local nod = Gait.Get(view, "Nod") + math.sin(phase * 2) * 0.05 * moving
	local turn = Gait.Get(view, "Turn") + Gait.Get(view, "Curl") * 0.9
	local shake = if view.State == "Carry" then math.sin(t * 14) * 0.45 else 0
	local mood: string? = view.Extra.Mood
	local tilt = Gait.Ease(view, "Tilt", if mood == "Curious" then 0.18 else 0, 4, dt)
	Gait.Set(view, "Head", angles(nod + lookPitch * 0.7 - pitch * 0.5, yaw + turn, shake + tilt))
	Gait.Set(view, "Jaw", angles(-Gait.Get(view, "Jaw") * 0.6, 0, 0))
	local wag = Gait.Get(view, "Wag")
	local clock = os.clock()
	local tucked = mood == "Afraid" or mood == "Startled" or mood == "Wary"
	local raised = mood == "Aggressive" or mood == "Annoyed" or view.State == "Arch"
	local tuck = Gait.Ease(view, "Tuck", if tucked then 1 elseif raised then -1 else 0, 5, dt)
	local tailYaw = math.sin(clock * (4 + wag * 14)) * (0.15 + wag * 0.55) * (1 - math.abs(tuck) * 0.6)
		+ Gait.Get(view, "Curl") * 1.1
	local tailPitch = (if rigKind == "Cat" then 0.5 + wag * 0.4 else wag * 0.35 - 0.1) - tuck * 0.55
	Gait.Set(view, "Tail", angles(tailPitch, tailYaw, 0))
end

return Quad
