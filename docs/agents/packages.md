# Packages

Read when: using a package for the first time in a task, or adding, removing or updating a Wally package. The rules in [AGENTS.md](../../AGENTS.md) still apply.

Shared packages are in `ReplicatedStorage.Packages`; server-only ones in `ServerScriptService.ServerPackages`. Add new ones to `wally.toml` and run `scripts/install.ps1`. Commit `wally.toml` and `wally.lock`.

| Package | Use it for |
| --- | --- |
| `Trove` | Cleaning up connections, instances and threads owned by a system or component. |
| `Signal` | Custom events between systems. Prefer `Fire`. |
| `Component` | Tag-driven behaviour; see [components.md](components.md). |
| `Input` | Client input: `Input.Keyboard.new()`, `Input.Mouse.new()`, `Input.Gamepad.new()`, `Input.Touch.new()`, and `Input.PreferredInput.observe(callback)` to adapt UI to the current device. Create them in a controller's `Start` and `Destroy` them in `Destroy`. |
| `WaitFor` | Waiting for authored instances with a timeout, such as `WaitFor.Child(parent, "Name", 15)`. It returns a Promise: use `:andThen`/`:catch`, and on failure `warn` with the full path and leave that feature disabled rather than hanging. |
| `TableUtil` | Table helpers (`Copy`, `Sync`, `Reconcile`, `Map`, `Filter`, `Keys`, `Values`, ...). Use it instead of rewriting common helpers. |
| `ProfileStore` | Server only, used by `DataService` alone. |
| `Packet` | Typed, batched networking; see [networking.md](networking.md). |
| `Vide` | All UI: reactive sources, `create`, `show`, `switch`, `indexes`, `values`, `cleanup`; see [ui.md](ui.md). |
| `VideRipple` | UI animation: `useSpring` and `useTween` inside Vide components, with Ripple's `config` presets and easings. |
| `ReplicaClient`, `ReplicaServer` | Replicating player data to clients, used by `DataController` and `DataService`; see [player-data.md](player-data.md). `ReplicaServer` is server only. |

Promise, Symbol and Signal also arrive as dependencies of Component and WaitFor, ReplicaShared as a dependency of the Replica packages, and Ripple as a dependency of VideRipple. Do not add packages that duplicate these, Packet, Replica or Vide (no Comm, Net, TypedRemote, ReplicaService, Janitor, Knit, React, Roact or Fusion) without the user's agreement.

Neither Packet ([5uphi's DevForum post](https://devforum.roblox.com/t/packet-networking-library/3573907)) nor Replica ([MadStudioRoblox/Replica](https://github.com/MadStudioRoblox/Replica)) is published on Wally by its author, so `wally.toml` uses community uploads that were checked against upstream: `rajden28/packet` is Packet 1.7.3 unmodified, and `danieluntask/replicaclient`, `replicaserver` and `replicashared` are Replica at commit `9cae236` with only their requires changed to load from Wally. They are pinned exactly (`@=`) so an unchecked version never installs. To update one, diff the new version against upstream first and accept only packaging changes, then run `./scripts/install.ps1`, `./scripts/check.ps1` and a Play test.
