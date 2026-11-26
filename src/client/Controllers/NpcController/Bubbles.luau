--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Theme = require(script.Parent.Parent.UIController.Theme)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Slot = {
	Owner: Npc?,
	Adornee: Vide.Source<BasePart?>,
	Text: Vide.Source<string>,
	Color: Vide.Source<Color3>,
	Shown: Vide.Source<boolean>,
	Shrink: Vide.Source<number>,
	Lift: Vide.Source<Vector3>,
	Stamp: Vide.Source<number>,
	Until: number,
	HideAt: number,
	Hidden: boolean,
	Destroy: () -> (),
}

local Bubbles = {}
local create = Vide.create
local slots: { Slot } = {}
local nextStep = 0
local hideSeconds = 0.3
local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
sight.RespectCanCollide = true

local function seen(head: BasePart, camera: Vector3): boolean
	local offset = head.Position - camera
	local hit = workspace:Raycast(camera, offset * 0.97, sight)
	return hit == nil or hit.Instance.Transparency >= 0.5
end

local function render(slot: Slot): BillboardGui
	local alpha, alphaSpring = VideRipple.useSpring(1, { frequency = 5, dampingRatio = 1 })
	local rise, riseSpring = VideRipple.useSpring(0, { frequency = 4, dampingRatio = 0.55 })
	Vide.effect(function()
		alphaSpring:setGoal(if slot.Shown() then 0 else 1)
	end)
	Vide.effect(function()
		if slot.Stamp() > 0 then
			riseSpring:setPosition(10)
			riseSpring:setGoal(0)
		end
	end)
	local function fill(): number
		return NpcLook.BubbleTransparency + (1 - NpcLook.BubbleTransparency) * math.clamp(alpha(), 0, 1)
	end
	return create("BillboardGui")({
		Name = "NpcBubble",
		Adornee = slot.Adornee,
		Enabled = function()
			return slot.Adornee() ~= nil
		end,
		Size = UDim2.fromOffset(NpcLook.BubbleWidth + 40, 180),
		SizeOffset = Vector2.new(0, 0.5),
		StudsOffsetWorldSpace = slot.Lift,
		MaxDistance = NpcLook.BubbleDistance,
		LightInfluence = 0,
		AlwaysOnTop = true,
		ResetOnSpawn = false,
		Active = false,
		[1] = {
			create("Frame")({
				Name = "Bubble",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = function()
					return UDim2.new(0.5, 0, 1, math.round(rise()) - 10)
				end,
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundColor3 = NpcLook.BubbleFill,
				BackgroundTransparency = fill,
				BorderSizePixel = 0,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0.12, 0) }),
					create("UIScale")({ Scale = slot.Shrink }),
					create("UIPadding")({
						PaddingTop = UDim.new(0, 8),
						PaddingBottom = UDim.new(0, 8),
						PaddingLeft = UDim.new(0, 14),
						PaddingRight = UDim.new(0, 14),
					}),
					create("TextLabel")({
						Name = "Line",
						Size = UDim2.fromOffset(0, 0),
						AutomaticSize = Enum.AutomaticSize.XY,
						BackgroundTransparency = 1,
						Text = slot.Text,
						TextColor3 = slot.Color,
						TextTransparency = function()
							return math.clamp(alpha(), 0, 1)
						end,
						TextSize = Theme.TextSize.Body,
						FontFace = Theme.Fonts.Heavy,
						TextWrapped = true,
						[1] = {
							create("UISizeConstraint")({ MaxSize = Vector2.new(NpcLook.BubbleWidth, 160) }),
						},
					}),
					create("Frame")({
						Name = "Tail",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(0.5, 0, 1, 8),
						Size = UDim2.fromOffset(12, 12),
						Rotation = 45,
						BackgroundColor3 = NpcLook.BubbleFill,
						BackgroundTransparency = fill,
						BorderSizePixel = 0,
					}),
				},
			}),
		},
	})
end

function Bubbles.Filter(list: { Instance })
	sight.FilterDescendantsInstances = list
end

function Bubbles.Start(parent: Instance)
	for _ = 1, NpcLook.BubbleSlots do
		local slot: Slot = {
			Owner = nil,
			Adornee = Vide.source(nil :: BasePart?),
			Text = Vide.source(""),
			Color = Vide.source(Color3.new(1, 1, 1)),
			Shown = Vide.source(false),
			Shrink = Vide.source(1),
			Lift = Vide.source(Vector3.new(0, 2, 0)),
			Stamp = Vide.source(0),
			Until = 0,
			HideAt = 0,
			Hidden = false,
			Destroy = function() end,
		}
		slot.Destroy = Vide.mount(function()
			return render(slot)
		end, parent)
		table.insert(slots, slot)
	end
end

local function claim(npc: Npc): Slot?
	local free, oldest = nil, nil
	for _, slot in slots do
		if slot.Owner == npc then
			return slot
		elseif slot.Owner == nil then
			free = free or slot
		elseif not oldest or slot.Until < oldest.Until then
			oldest = slot
		end
	end
	return free or oldest
end

local function shrink(slot: Slot, head: BasePart, camera: Vector3)
	local distance = (head.Position - camera).Magnitude
	local value = math.clamp(NpcLook.BubbleShrink / math.max(distance, 1), 0.55, 1)
	if math.abs(value - slot.Shrink()) > 0.03 then
		slot.Shrink(value)
	end
end

function Bubbles.Show(npc: Npc, text: string, color: Color3, seconds: number, now: number, camera: Vector3)
	local head = npc.Head
	if not head or npc.Distance > NpcLook.BubbleDistance or #slots == 0 then
		return
	end
	local slot = claim(npc)
	if not slot then
		return
	end
	slot.Owner = npc
	slot.Until = now + seconds
	slot.HideAt = 0
	slot.Text(text)
	slot.Color(color)
	slot.Lift(Vector3.new(0, math.min(NpcLook.BubbleLift, 0.9 + head.Size.Y * 0.5 * npc.Scale), 0))
	shrink(slot, head, camera)
	slot.Adornee(head)
	slot.Hidden = not seen(head, camera)
	slot.Shown(not slot.Hidden)
	slot.Stamp(slot.Stamp() + 1)
end

local function release(slot: Slot)
	slot.Owner = nil
	slot.HideAt = 0
	slot.Shown(false)
	slot.Adornee(nil)
end

function Bubbles.Step(now: number, camera: Vector3)
	if now < nextStep then
		return
	end
	nextStep = now + NpcLook.BubbleInterval
	for _, slot in slots do
		local owner = slot.Owner
		local head = owner and owner.Head
		if not owner then
			continue
		elseif not head or not owner.Model.Parent or (slot.HideAt > 0 and now >= slot.HideAt) then
			release(slot)
		elseif slot.HideAt == 0 and now >= slot.Until then
			slot.Shown(false)
			slot.HideAt = now + hideSeconds
		else
			shrink(slot, head, camera)
			if slot.HideAt == 0 then
				local hidden = not seen(head, camera)
				if hidden ~= slot.Hidden then
					slot.Hidden = hidden
					slot.Shown(not hidden)
				end
			end
		end
	end
end

function Bubbles.Forget(npc: Npc)
	for _, slot in slots do
		if slot.Owner == npc then
			release(slot)
		end
	end
end

function Bubbles.Destroy()
	for _, slot in slots do
		slot.Destroy()
	end
	table.clear(slots)
end

return Bubbles
