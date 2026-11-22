# Systems

Read when: adding, changing, splitting or wiring together a service or controller, or touching `Registry.luau` or `Lifecycle.luau`. The rules in [AGENTS.md](../../AGENTS.md) still apply.

A system is a service (server) or controller (client): a ModuleScript table run by `src/shared/Lifecycle.luau`.

- **Services** own state, validation and game rules. Never trust the client: validate every request on the server.
- **Controllers** own input, camera, UI and presentation. They request changes from services; they never decide outcomes.

## When to make a new system

Make a new service when a feature has all three: its own state that other code should change only through its methods (a shop's stock, a round's timer, a player's inventory); its own lifetime, such as connections, per-player setup and cleanup, or timers; and its own requests from clients. If a system's methods start being about two unrelated things, or other systems keep reaching into its data, split it into two systems.

On the client, all UI belongs to one `UIController`, with one child module per screen (see [ui.md](ui.md)). Make a separate controller only for non-UI client behaviour with its own state and per-frame work: `CameraController`, `VehicleController`, `PlacementController`. Screens reach those controllers through the registry.

Do not make a system for:

- part of an existing feature: add a child module to that system instead (see below),
- behaviour attached to tagged instances: use a component (see [components.md](components.md)),
- constants: use `src/shared/Config`,
- stateless helpers: use a plain module next to the code that uses it, or in `src/shared/Utils` if several systems need it.

## Adding a system

1. Create `src/server/Services/NameService.luau` or `src/client/Controllers/NameController.luau`.
2. Return a table with a unique `Name` matching the file name, and optional `Init`, `Start` and `Destroy`.
3. Add a `require` to that side's `Registry.luau`, after every system it depends on.

```lua
--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lifecycle = require(ReplicatedStorage.Lifecycle)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)

local ExampleService: Lifecycle.System = { Name = "ExampleService" }
local services: { [string]: any } = {}
local getCashLimit = RateLimit.new(5, 1)
local playerRemoving: RBXScriptConnection? = nil

function ExampleService.Init(_self: Lifecycle.System, registry: { [string]: any })
	services = registry
end

function ExampleService.Start(_self: Lifecycle.System)
	Packets.GetCash.OnServerInvoke = function(player: Player)
		if not getCashLimit:Allow(player) then
			return 0
		end
		local data = services.DataService:GetData(player)
		return if data then data.Cash else 0
	end
	playerRemoving = Players.PlayerRemoving:Connect(function(player: Player)
		getCashLimit:Remove(player)
	end)
end

function ExampleService.Destroy(_self: Lifecycle.System)
	Packets.GetCash.OnServerInvoke = nil
	if playerRemoving then
		playerRemoving:Disconnect()
		playerRemoving = nil
	end
end

return ExampleService
```

The matching packet in `Packets.luau` would be `GetCash = Packet("GetCash"):Response(Packet.NumberF64)`, and a controller calls it with `local cash = Packets.GetCash:Fire()`.

## Lifecycle rules

- Order: every system's `Init` runs in registry order, then every `Start` in registry order. Startup happens once per session; there is no hot reload.
- `Init(self, registry)` receives the complete name-to-system table. Store it and set up local state only. Do not call other systems here: they may not be initialised yet.
- `Start(self)` connects events, binds packets and begins work. Other systems are safe to call from here on.
- Hooks must return promptly. Never yield or run permanent loops inside them; use `task.spawn` or connections instead.
- `Destroy(self)` disconnects connections, destroys instances and cancels owned threads, through a Trove (`ReplicatedStorage.Packages.Trove`, as `AppController` does) or plain connection lists. It must tolerate a partially completed `Init` and being called when `Start` never ran.
- Module loading must have no side effects: no connections, instances or yields at require time.
- Errors in `Init`/`Start` are reported as `[System.Phase]`; the lifecycle then destroys initialised systems in reverse order and stops startup. Duplicate names and repeated starts are rejected.
- The server calls `Destroy` through `BindToClose`; the client bootstrap does so when destroyed. Both bootstraps set a `Ready` attribute once startup succeeds.

## Using other systems

- Access other systems through the registry captured in `Init` (`services.DataService:GetData(player)`), not by requiring their modules directly. Direct requires break when the registry order changes and hide dependencies.
- Dependencies must point one way. If two systems need each other, give one a `Signal` (`ReplicatedStorage.Packages.Signal`) that the other connects to in `Start`, as `DataService.PlayerLoaded` does.

## Structuring a system across files

Keep each system's concerns in separate files. Once a system has more than one concern (or its file passes about 300 lines), turn it into a folder. Rojo maps a folder containing `init.luau` to a single ModuleScript with the other files as its children, so the registry `require` does not change. For example, `src/server/Services/ShopService/` holds `init.luau`, `Catalog.luau`, `Purchasing.luau` and `Types.luau`, and `src/client/Controllers/CameraController/` holds `init.luau`, `Modes.luau` and `Smoothing.luau`.

| File | Role |
| --- | --- |
| `init.luau` | The only file with `Name`, `Init`, `Start` and `Destroy`, and the only one in `Registry.luau`. Owns the system's state, connections and packet handlers, and routes each request to a child module. |
| Child modules (`Catalog`, `Purchasing`, `Modes`, ...) | One concern each. Plain modules: no lifecycle, no connections or state at module level, never registered. They receive what they need (the registry, the player, state) as arguments. |
| `Types.luau` | Types shared between the system's files. |

- Only `init.luau` wires children together. Children may require `Types` and pure siblings such as `Catalog`, but never `init.luau` and never in a cycle.
- Split by responsibility, not by line count: data lookup, validation and mutation, networking, and presentation belong in different files.
- Non-UI controllers follow the same pattern, as `CameraController` does.
- The `ShopService` code below leaves out the rate limiting that every client-callable handler needs; add it as in Adding a system above (see [networking.md](networking.md)).

```lua
--!strict

local Catalog = require(script.Parent.Catalog)
local Types = require(script.Parent.Types)

local Purchasing = {}

function Purchasing.Buy(context: Types.Context, player: Player, itemId: string): boolean
	local item = Catalog.Get(itemId)
	if not item then
		return false
	end
	return context.Services.DataService:AdjustCash(player, -item.Price)
end

return Purchasing
```

```lua
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)
local Purchasing = require(script.Purchasing)
local Types = require(script.Types)

local ShopService = { Name = "ShopService" }
local context: Types.Context = { Services = {} }

function ShopService.Init(_self: any, registry: { [string]: any })
	context.Services = registry
end

function ShopService.Start(_self: any)
	Packets.Buy.OnServerInvoke = function(player: Player, itemId: string)
		return Purchasing.Buy(context, player, itemId)
	end
end

function ShopService.Destroy(_self: any)
	Packets.Buy.OnServerInvoke = nil
end

return ShopService
```
