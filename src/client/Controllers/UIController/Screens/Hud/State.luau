--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Input = require(script.Parent.Parent.Parent.Input)
local Types = require(script.Parent.Parent.Parent.Types)

export type State = {
	Context: Types.Context,
	Device: () -> Input.Device,
	Walking: () -> boolean,
	Slot: () -> number,
	Loadout: () -> { number },
	Tool: () -> Tools.Tool?,
	Holding: () -> boolean,
	Ragdolled: () -> boolean,
	Hint: () -> string?,
	Compact: () -> boolean,
	Centered: () -> boolean,
	Clean: () -> boolean,
	FreeCam: () -> boolean,
	Sandbox: any,
	Ui: any,
}

local State = {}

function State.New(context: Types.Context): State
	local controllers = context.Controllers
	local sandbox = controllers.SandboxController
	return {
		Context = context,
		Device = Input.UseDevice(),
		Walking = function()
			return sandbox:IsWalking()
		end,
		Slot = function()
			return sandbox:GetSlot()
		end,
		Loadout = function()
			return sandbox:GetLoadout()
		end,
		Tool = function()
			return sandbox:GetTool()
		end,
		Holding = function()
			return sandbox:IsHolding()
		end,
		Ragdolled = function()
			return sandbox:IsRagdolled()
		end,
		Hint = function()
			local text = sandbox:GetHint()
			return if text ~= "" then text else nil
		end,
		Compact = function()
			return context.Size().Y < 500
		end,
		Centered = function()
			return sandbox:IsCentered()
		end,
		Clean = function()
			return sandbox:IsClean()
		end,
		FreeCam = function()
			return sandbox:IsFreeCam()
		end,
		Sandbox = sandbox,
		Ui = controllers.UIController,
	}
end

return State
