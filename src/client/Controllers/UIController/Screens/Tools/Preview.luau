--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)

local create = Vide.create

export type Props = {
	Key: string,
	Shown: () -> boolean,
	Active: () -> boolean,
	Locked: () -> boolean,
	Hovered: () -> boolean,
	Fallback: string,
}

local restYaw = math.rad(65)
local fov = 24

local function Preview(props: Props): GuiObject
	local camera = create("Camera")({ FieldOfView = fov }) :: Camera
	local model: Model? = nil
	local focus = CFrame.identity
	local distance = 6
	local hasModel = Vide.source(false)
	local yaw, spring = VideRipple.useSpring(restYaw, { frequency = 0.6, dampingRatio = 1 })

	local function place(angle: number)
		camera.CFrame = CFrame.lookAt(
			focus.Position + Vector3.new(math.sin(angle), 0.35, math.cos(angle)).Unit * distance,
			focus.Position
		)
	end

	local viewport = create("ViewportFrame")({
		Name = "Preview",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		CurrentCamera = camera,
		Ambient = Color3.fromRGB(150, 150, 160),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-1, -1.5, -0.6),
		ImageColor3 = function()
			return if props.Locked() then Color3.fromRGB(70, 72, 76) else Color3.new(1, 1, 1)
		end,
		Visible = function()
			return props.Shown() and hasModel()
		end,
		[1] = { camera },
	})

	local releaseTimer: thread? = nil
	Vide.effect(function()
		local wanted = props.Shown() and props.Active()
		if releaseTimer then
			task.cancel(releaseTimer)
			releaseTimer = nil
		end
		if wanted and not model then
			local library = ReplicatedStorage:FindFirstChild("ToolModels")
			local source = library and library:FindFirstChild(props.Key)
			if source and source:IsA("Model") then
				local clone = source:Clone()
				local box, size = clone:GetBoundingBox()
				focus = box
				distance = math.max(size.X, size.Y, size.Z) * 0.6 / math.tan(math.rad(fov / 2))
				clone.Parent = viewport
				model = clone
				place(Vide.untrack(yaw))
				hasModel(true)
			end
		elseif not props.Active() and model then
			releaseTimer = task.delay(Theme.Motion.CacheSeconds, function()
				releaseTimer = nil
				if model then
					model:Destroy()
					model = nil
					hasModel(false)
				end
			end)
		end
	end)
	Vide.effect(function()
		spring:setGoal(if props.Hovered() then restYaw + math.pi * 2 else restYaw)
	end)
	Vide.effect(function()
		local angle = yaw()
		if model then
			place(angle)
		end
	end)
	Vide.cleanup(function()
		if releaseTimer then
			task.cancel(releaseTimer)
		end
	end)

	return create("Frame")({
		Name = "PreviewFrame",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[1] = {
			viewport,
			Icon({
				Name = "Glyph",
				Icon = props.Fallback,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.7, 0.7),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Color = function()
					return if props.Locked() then Theme.Colors.LockedTint else Theme.Colors.Text
				end,
				Visible = function()
					return not hasModel()
				end,
			}),
			Icon({
				Name = "Lock",
				Icon = "Lock",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.4, 0.4),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Color = Theme.Colors.Text,
				Visible = props.Locked,
			}),
		},
	})
end

return Preview
