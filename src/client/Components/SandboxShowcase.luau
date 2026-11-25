--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Markers = require(script.Parent.Markers)

type Observer = { Disconnect: (self: any) -> () }
type Showcase = {
	Instance: Instance,
	_owned: { [string]: any },
	_key: string?,
	_anchor: BasePart?,
	_display: Model?,
	_observer: Observer?,
	_timer: thread?,
	_alive: boolean,
}

local slotSeconds = 180
local displaySize = 4
local spinSpeed = 0.8
local tilt = CFrame.Angles(0, 0, math.rad(-18))
local upAxis = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.zAxis)
local paid: { Tools.Tool } = {}
for _, tool in Tools.List do
	if tool.Paid == "Product" then
		table.insert(paid, tool)
	end
end

local function pick(self: Showcase): Tools.Tool?
	local candidates: { Tools.Tool } = {}
	for _, tool in paid do
		if self._owned[tool.Key] ~= true then
			table.insert(candidates, tool)
		end
	end
	if #candidates == 0 then
		return nil
	end
	local order = tonumber(string.match(self.Instance.Name, "%d+$")) or 1
	local slot = math.floor(workspace:GetServerTimeNow() / slotSeconds)
	return candidates[(slot + order) % #candidates + 1]
end

local function clear(self: Showcase)
	if self._display then
		self._display:Destroy()
		self._display = nil
	end
	if self._anchor then
		self._anchor:Destroy()
		self._anchor = nil
	end
	self._key = nil
end

local function anchorAt(frame: CFrame, parent: Instance): Part
	local anchor = Instance.new("Part")
	anchor.Name = "ShowcaseAnchor"
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = frame
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Parent = parent
	return anchor
end

local function spin(anchor: BasePart, handle: BasePart)
	local base = Instance.new("Attachment")
	base.Name = "ShowcaseSpin"
	base.CFrame = upAxis
	base.Parent = anchor
	local held = Instance.new("Attachment")
	held.Name = "ShowcaseSpin"
	held.Parent = handle
	held.WorldCFrame = anchor.CFrame * upAxis
	local hinge = Instance.new("HingeConstraint")
	hinge.Name = "ShowcaseSpin"
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.AngularVelocity = spinSpeed
	hinge.MotorMaxTorque = math.huge
	hinge.MotorMaxAcceleration = math.huge
	hinge.Attachment0 = base
	hinge.Attachment1 = held
	hinge.Parent = anchor
end

local function prompt(anchor: BasePart, tool: Tools.Tool, controllers: { [string]: any })
	local made = Instance.new("ProximityPrompt")
	made.ActionText = "View"
	made.ObjectText = tool.Name
	made.HoldDuration = 0
	made.MaxActivationDistance = 12
	made.RequiresLineOfSight = false
	made.Triggered:Connect(function()
		local ui = controllers.UIController
		if ui then
			ui:Open("Tools")
		end
	end)
	made.Parent = anchor
end

local function show(self: Showcase, controllers: { [string]: any })
	local model = self.Instance
	local tool = pick(self)
	local key = if tool then tool.Key else nil
	if key == self._key or not model:IsA("Model") then
		return
	end
	clear(self)
	local library = ReplicatedStorage:FindFirstChild("ToolModels")
	local source = if tool and library then library:FindFirstChild(tool.Key) else nil
	if not tool or not source or not source:IsA("Model") or not source.PrimaryPart then
		return
	end
	local anchor = anchorAt(Markers.At(model, "Item") * CFrame.new(0, displaySize / 2 + 0.5, 0), model)
	local display = source:Clone()
	local _, size = display:GetBoundingBox()
	local largest = math.max(size.X, size.Y, size.Z)
	if largest > 0 then
		display:ScaleTo(math.clamp(displaySize / largest, 0.6, 3))
	end
	display:PivotTo(anchor.CFrame * tilt)
	local box = display:GetBoundingBox()
	display:PivotTo(display:GetPivot() + (anchor.Position - box.Position))
	display.Parent = model
	spin(anchor, display.PrimaryPart :: BasePart)
	prompt(anchor, tool, controllers)
	self._anchor, self._display, self._key = anchor, display, key
end

return function(controllers: { [string]: any })
	local SandboxShowcase = Component.new({ Tag = "SandboxShowcase" }) :: any

	local function schedule(self: Showcase)
		local waiting = self._key == nil and pick(self) ~= nil
		local wait = if waiting then 5 else slotSeconds - workspace:GetServerTimeNow() % slotSeconds + 0.05
		self._timer = task.delay(wait, function()
			self._timer = nil
			if self._alive then
				show(self, controllers)
				schedule(self)
			end
		end)
	end

	function SandboxShowcase.Start(self: Showcase)
		self._alive = true
		self._owned = {}
		local data = controllers.DataController
		if data then
			self._observer = data:Observe({ "Tools", "Owned" }, function(owned: any)
				self._owned = if type(owned) == "table" then owned else {}
				show(self, controllers)
			end)
		else
			show(self, controllers)
		end
		schedule(self)
	end

	function SandboxShowcase.Stop(self: Showcase)
		self._alive = false
		if self._timer then
			task.cancel(self._timer)
			self._timer = nil
		end
		if self._observer then
			self._observer:Disconnect()
			self._observer = nil
		end
		clear(self)
	end

	return SandboxShowcase
end
