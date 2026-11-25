--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Theme = require(script.Parent.Parent.UIController.Theme)

type Slot = {
	Target: Instance?,
	Adornee: Vide.Source<BasePart?>,
	Lift: Vide.Source<Vector3>,
	Raise: Vide.Source<number>,
	Text: Vide.Source<string>,
	Shown: Vide.Source<boolean>,
	Shrink: Vide.Source<number>,
	Stamp: Vide.Source<number>,
	Distance: number,
	Token: number,
	Destroy: () -> (),
}

local Captions = {
	Seconds = 3.5,
}

local create = Vide.create
local slotCount = 4
local reach = 260
local width = 300
local fadeSeconds = 0.3
local bubbleClear = 62
local slots: { Slot } = {}

local function render(slot: Slot): BillboardGui
	local alpha, alphaSpring = VideRipple.useSpring(1, { frequency = 5, dampingRatio = 1 })
	local rise, riseSpring = VideRipple.useSpring(0, { frequency = 4, dampingRatio = 0.6 })
	Vide.effect(function()
		alphaSpring:setGoal(if slot.Shown() then 0 else 1)
	end)
	Vide.effect(function()
		if slot.Stamp() > 0 then
			riseSpring:setPosition(12)
			riseSpring:setGoal(0)
		end
	end)
	local function seen(): number
		return math.clamp(alpha(), 0, 1)
	end
	return create("BillboardGui")({
		Name = "PlaygroundCaption",
		Adornee = slot.Adornee,
		Enabled = function()
			return slot.Adornee() ~= nil
		end,
		Size = UDim2.fromOffset(width + 40, 220),
		SizeOffset = Vector2.new(0, 0.5),
		StudsOffsetWorldSpace = slot.Lift,
		MaxDistance = reach,
		LightInfluence = 0,
		AlwaysOnTop = false,
		ResetOnSpawn = false,
		Active = false,
		[1] = {
			create("Frame")({
				Name = "Line",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = function()
					return UDim2.new(0.5, 0, 1, math.round(rise()) - slot.Raise())
				end,
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundColor3 = NpcLook.BubbleFill,
				BackgroundTransparency = function()
					return NpcLook.BubbleTransparency + (1 - NpcLook.BubbleTransparency) * seen()
				end,
				BorderSizePixel = 0,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
					create("UIScale")({ Scale = slot.Shrink }),
					create("UIStroke")({
						Color = Theme.Colors.HitLine,
						Thickness = Theme.StrokeThickness,
						Transparency = function()
							return 0.55 + 0.45 * seen()
						end,
					}),
					create("UIPadding")({
						PaddingTop = UDim.new(0, Theme.Spacing.Small),
						PaddingBottom = UDim.new(0, Theme.Spacing.Small),
						PaddingLeft = UDim.new(0, Theme.Spacing.Medium),
						PaddingRight = UDim.new(0, Theme.Spacing.Medium),
					}),
					create("TextLabel")({
						Name = "Text",
						Size = UDim2.fromOffset(0, 0),
						AutomaticSize = Enum.AutomaticSize.XY,
						BackgroundTransparency = 1,
						Text = slot.Text,
						TextColor3 = Theme.Colors.HitLine,
						TextTransparency = seen,
						TextSize = Theme.TextSize.Body,
						FontFace = Theme.Fonts.Heavy,
						TextWrapped = true,
						[1] = {
							create("UISizeConstraint")({ MaxSize = Vector2.new(width, 120) }),
						},
					}),
				},
			}),
		},
	})
end

function Captions.Start(parent: Instance)
	for _ = 1, slotCount do
		local slot: Slot = {
			Target = nil,
			Adornee = Vide.source(nil :: BasePart?),
			Lift = Vide.source(Vector3.zero),
			Raise = Vide.source(0),
			Text = Vide.source(""),
			Shown = Vide.source(false),
			Shrink = Vide.source(1),
			Stamp = Vide.source(0),
			Distance = 0,
			Token = 0,
			Destroy = function() end,
		}
		local gui: BillboardGui? = nil
		local stop = Vide.mount(function()
			local made = render(slot)
			gui = made
			return made
		end, parent)
		slot.Destroy = function()
			stop()
			if gui then
				gui:Destroy()
			end
		end
		table.insert(slots, slot)
	end
end

local function place(target: Instance): (BasePart?, Vector3, number)
	if target:IsA("BasePart") then
		return target, Vector3.new(0, target.Size.Y / 2 + 1, 0), 0
	elseif not target:IsA("Model") then
		return nil, Vector3.zero, 0
	end
	local head = target:FindFirstChild("Head")
	if target:GetAttribute("Npc") ~= nil and head and head:IsA("BasePart") then
		local lift = math.min(NpcLook.BubbleLift, 0.9 + head.Size.Y * 0.5 * target:GetScale())
		return head, Vector3.new(0, lift, 0), bubbleClear
	end
	local anchor = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart")
	if not anchor then
		return nil, Vector3.zero, 0
	end
	local box, size = target:GetBoundingBox()
	return anchor, box.Position + Vector3.new(0, size.Y / 2 + 1.2, 0) - anchor.Position, 0
end

local function claim(target: Instance, distance: number): Slot?
	local free, farthest = nil, nil
	for _, slot in slots do
		if slot.Target == target then
			return slot
		elseif slot.Target == nil then
			free = free or slot
		elseif not farthest or slot.Distance > farthest.Distance then
			farthest = slot
		end
	end
	if free then
		return free
	end
	return if farthest and farthest.Distance > distance then farthest else nil
end

local function release(slot: Slot, token: number)
	if slot.Token ~= token then
		return
	end
	slot.Shown(false)
	task.delay(fadeSeconds, function()
		if slot.Token == token then
			slot.Target = nil
			slot.Adornee(nil)
		end
	end)
end

function Captions.Show(target: Instance, text: string, at: number)
	local left = Captions.Seconds - (workspace:GetServerTimeNow() - at)
	local camera = workspace.CurrentCamera
	if left < 0.4 or text == "" or not camera then
		return
	end
	local anchor, lift, raise = place(target)
	if not anchor then
		return
	end
	local distance = (anchor.Position + lift - camera.CFrame.Position).Magnitude
	local slot = if distance <= reach then claim(target, distance) else nil
	if not slot then
		return
	end
	slot.Token += 1
	local token = slot.Token
	slot.Target, slot.Distance = target, distance
	slot.Text(text)
	slot.Lift(lift)
	slot.Raise(raise)
	slot.Shrink(math.clamp(NpcLook.BubbleShrink / math.max(distance, 1), 0.6, 1))
	slot.Adornee(anchor)
	slot.Shown(true)
	slot.Stamp(slot.Stamp() + 1)
	task.delay(left, release, slot, token)
end

function Captions.Forget(target: Instance)
	for _, slot in slots do
		if slot.Target == target then
			slot.Token += 1
			slot.Target = nil
			slot.Shown(false)
			slot.Adornee(nil)
		end
	end
end

function Captions.Destroy()
	for _, slot in slots do
		slot.Token += 1
		slot.Destroy()
	end
	table.clear(slots)
end

return Captions
