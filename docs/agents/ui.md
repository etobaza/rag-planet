# UI

Read when: adding or changing screens, HUD, popups or any other UI. The rules in [AGENTS.md](../../AGENTS.md) still apply. When writing a new screen, also read [ui-examples.md](ui-examples.md).

All UI is code, written with [Vide](https://centau.github.io/vide/). `UIController` (`src/client/Controllers/UIController`) mounts every screen into its own ScreenGui and owns which screens are open. It ships with no screens; its `screens` table is empty.

## Design

Keep UI minimal within the game's own look: show only what the player needs to read or press. Leave out explanatory descriptions, long text, extra line breaks and small decorative elements unless the design calls for them. Use the project's icons and elements where they help, never to fill space.

Build layouts around the player's actions: the main action draws the eye, and nothing else competes with it. A screen must be clear at first sight, with no onboarding or explanation; if it needs a description, simplify the layout instead.

Reuse art only where it fits the element's shape and role. Never stretch an image made for one element onto another, such as a button background behind a shop row; an image that must stretch uses `ScaleType = Enum.ScaleType.Slice` with a `SliceCenter` made for it. Judge each element by its role and importance: shared widgets and art suit ordinary elements, while one meant to stand out needs its own background, border or motion that fits what it shows, and elements that compete for attention should not look alike. If that art does not exist, generate it when the user has asked for images (see [assets.md](assets.md)), or tell them what is missing.

## Rules

- Build every screen, HUD and popup in Vide under `UIController/Screens`. Never author game UI in StarterGui or through Studio MCP, never build UI with `Instance.new`, and never add a second UI library (React, Roact, Fusion).
- Keep one path per screen: no authored or legacy copy beside the Vide one, and no flags that switch between them.
- Screens show state; they never own game state or decide outcomes. Controllers keep UI-facing state in Vide sources and expose read methods (below). Screens read player data with `context.Data` and send requests through controllers or `Packets`. Screens pull what they show; never write adapter objects that push values into a screen.
- UI-only state (the selected tab, an expanded panel) is a local `Vide.source` inside `Render`.
- `Theme` holds the shared look: colors, fonts, text sizes, spacing, radius, motion and display orders. Layout numbers that only one screen uses stay in that screen's file. Keep one accent color, and add a color to `Theme` only when no existing one fits.
- Read images from the generated modules (`local Images = require(ReplicatedStorage.Assets.Images)`, then `Image = Images.Icons.Coin`). Never keep a hand-written list of image ids or keys. To make new images, see Generating images in [assets.md](assets.md).
- Lay out with `UIListLayout`, `UIGridLayout`, `UIFlexItem`, `UIPadding` and `AutomaticSize`, not hand-placed offsets. Scale each corner cluster with a `UIScale` bound to `context.Scale`, never a full-screen frame.
- Size text with `Theme.TextSize`, never below `Caption`, and never use `TextScaled` (`check.ps1` rejects it). On phones it shrinks short labels until Roblox clips them mid-word ("MAX" became "MA"), it turns wrapping back on, and it re-fits the text whenever a size changes. Shorten the copy, or break the line with `\n`.
- Keep touch targets at least 44 pixels on the smallest screen. `Theme.ButtonSize` (60 high) stays above that down to the minimum scale of 0.75. Keep modals within 720 by 400 at scale 1 so phones show them at that scale, and scroll longer content inside the body.
- Never put controls under Roblox's top bar: it takes clicks there, so a button in that strip never activates. Keep the default insets. The only exception is a screen with `Insets = Enum.ScreenInsets.TopbarSafeInsets` (as in `Topbar`): it gets the free part of the bar, where clicks work.
- A Frame does not stop clicks reaching a button below it, even with `Active` set. To block clicks over an area, as `Modal`'s window does over its backdrop, make that area a button with no handler (`Text = ""`, `AutoButtonColor = false`, `Selectable = false`).
- Choose compact layouts by `context.Size()`, not by device type. `TouchEnabled` and `PreferredInput` say nothing about the room available.
- Name every element after what it is (`Buy`, `Price`), so Studio MCP and tests can find it: `PlayerGui.Shop.Shop.Window.Body.Buy`.
- In every `create(...)({ ... })` and widget props table, write properties and events as named fields and put all children, layouts and `Vide.changed` actions in one array at `[1] = { ... }`. Never put children directly in the props table: Selene rejects tables that mix named and positional entries (`mixed_table`).
- Bind a property by passing a function or a source: `Text = function() return ... end`. Create components, effects and springs only while rendering: in `Render`, in a component, or in a `show`, `switch`, `indexes` or `values` callback. Never create them inside a property function or an effect.
- Animate with `VideRipple.useSpring` or `useTween`. Never connect `Heartbeat` or `RenderStepped` in UI, or write a source every frame for anything else. Use `show` or `switch` for parts that appear and disappear, and `indexes` or `values` for lists.
- Clean up connections, threads and anything created outside the tree with `Vide.cleanup`. The tree itself is destroyed with its screen.
- In Studio, Vide runs in strict mode and calls every binding and effect twice, so they must have no side effects beyond what they set.

## Motion and full-screen effects

- Hover and press move an inner element with a `UIScale`, while the hit area stays fixed, as in `Button`. Drive them from the button's `GuiState`, never `MouseEnter`/`MouseLeave`, which fire again when the pointer crosses a child, so the effect flickers.
- Never change `Size`, text, `Font` or `TextSize` on hover or press. Never animate the size or scale of a container that holds wrapped text: its line breaks move between frames and the text twitches. Slide or fade such containers instead, as `Modal` does, and keep button text on one line (`Button` does).
- Start an entrance from the hidden value in the frame the element appears: create the tween or spring at the closed value, then set the goal in an effect. Never show an element first and start its animation a frame later, or it flashes in its final state.
- Build every full-screen dim, fade, flash or vignette with `Backdrop`. It reaches `Theme.SafeAreaBleed` past every edge of the screen's area, so it also covers notches, rounded corners and the strip under the top bar. A frame sized `UDim2.fromScale(1, 1)` covers only the inset area and leaves bare bands on phones.
- To hide something by sliding it off screen, move it by its own size plus `Theme.SafeAreaBleed`, then hide it once the motion ends. Stopping at the screen edge leaves it visible in the inset bands on phones. Screens never clip to the safe area, so nothing cuts it off on the way.
- Switching from one modal straight to another is instant: the old one disappears and the new one appears fully open, so two windows never overlap and the backdrop never flickers. Opening a modal when none is open animates.
- No UI lives in StarterGui, and every screen is built hidden before it first shows. Nothing flashes at join or respawn.

## Files and contract

```text
src/client/Controllers/UIController/
	init.luau      screens table, mounting, open state
	Types.luau     Screen and Context
	Theme.luau     shared look and ContentScale
	Preview.luau   Edit-mode preview for Studio MCP
	Widgets/       Label, Button, Backdrop, Modal
	Screens/       one module per screen
```

- A screen module returns a `Types.Screen`: `Layer` (`"World"`, `"Hud"`, `"Modal"` or `"Overlay"`), optional `StartsOpen`, optional `Insets`, and `Render(context)`, which runs once, when the screen first mounts, and returns the root GuiObject.
- `World` sits under the HUD and every window, for full-screen camera effects (vignette, lens dust, scope); `Overlay` sits above windows, for toasts and loading.
- `Insets` defaults to `Theme.Insets[Layer]`: `CoreUISafeInsets` (below Roblox's top bar) for Hud and Overlay, `DeviceSafeInsets` for Modal and `None` for World. Use `None` only for non-interactive full-bleed effects.
- Each screen gets a ScreenGui named after it, with its DisplayOrder from `Theme.DisplayOrder[Layer]`. Open screens mount at startup and the rest one per frame after that, so the first open has no build spike. A screen's ScreenGui is disabled once it has finished closing.
- A screen that fails to render warns `[UIController] <Name> failed to render` and stays closed; the others still mount.
- Opening a modal closes the other modals. Hud and Overlay screens can be open together.
- Other systems use `UIController:Open(name)`, `:Close(name)`, `:Toggle(name)` and `:IsOpen(name)`. `IsOpen` is reactive inside a binding, and an unknown name is an error.

| Context field | Use |
| --- | --- |
| `Name` | This screen's name, for `context.Close(context.Name)`. |
| `Controllers` | The controller registry. |
| `IsOpen()` | Whether this screen is open. |
| `Progress()` | 0 closed to 1 open, animated on open and close. |
| `Size()` | This screen's area in pixels, after insets. |
| `Scale()` | Content scale for that area: 1280 by 720 is 1, clamped to 0.75 to 1.25. |
| `Open(name)`, `Close(name)` | Open or close any screen. |
| `Data(path)` | Player data at `path` as a reactive value, nil until loaded (see [player-data.md](player-data.md)). |

## Adding a screen

1. Create `Screens/<Name>.luau`, starting from the HUD or modal example in [ui-examples.md](ui-examples.md).
2. Add `<Name> = require(script.Screens.<Name>)` to the `screens` table in `init.luau`.
3. Run `./scripts/check.ps1`, then preview the screen at phone and laptop sizes (see Checking the result).

## Widgets

- **Label:** text with the `Theme` font, size and color. It fills its parent's width and grows to fit its text. With `Wrapped = false` it ends in "…" instead of overflowing. Set `Outlined` for text over the 3D world.
- **Button:** a fixed hit area with a hover and press spring, in `Primary` (accent) or `Secondary` style. `Disabled` takes a function, and the content is `Text` or `Children`.
- **Backdrop:** a full-screen fill that reaches every edge on every device. `Transparency` and `Color` can be reactive. With `Activated` it catches clicks (`Interactable` can gate it), and `FreeMouse` unlocks a locked mouse while it shows.
- **Modal:** the window for modal screens, with a `Backdrop` that closes the modal on click and frees a locked mouse, a title and a close button. It scales to fit the screen, slides open and closed while the backdrop fades, and keeps gamepad selection inside the window.
- Widgets take a value or a function for each reactive prop and return `GuiObject`.
- New shared widgets follow the same pattern: one module per widget in `Widgets/`, with its props declared as `export type Props = { ... }` (the UI check reads it), PascalCase props named after the Roblox property they set, and a `GuiObject` return type. In a children list, the type checker expects every entry to match the type of the first typed entry, so consistent return types let widgets mix.
- Parts used by only one screen stay in that screen, or in a `Screens/<Name>/` folder (see [systems.md](systems.md)).

## State from controllers

A controller that owns UI-facing state keeps it in a source and exposes a read method. A screen that calls the method inside a binding updates whenever the controller sets the source.

```lua
local stock = Vide.source({} :: { [string]: number })

function ShopController.GetStock(_self: any, id: string): number
	return stock()[id] or 0
end
```

```lua
Text = function()
	return `{context.Controllers.ShopController:GetStock(itemId)} left`
end,
```

World-space UI (BillboardGui, SurfaceGui) built by a client component uses Vide the same way: `Vide.mount` in `Start`, the returned destroy function in `Stop`. It may require `Theme` and `Widgets` from `UIController`, since they are plain modules.

## Checking the result

- `./scripts/check.ps1` runs `scripts/check-ui.ps1`, which checks names that the type checker cannot: every named field in a `create("Class")({ ... })` table must be a property or event of that class, every `Vide.changed("Property")` must name a property of the instance it is on, and every named field passed to a widget or component must be in that module's `export type Props`.
- The check reads Roblox's classes from the same definitions file luau-lsp uses. It covers components required by a relative path (`script.Parent...`) that export a `Props` type, so give every new widget or component one.
- The type checker checks prop values for widgets and components, but not for `create` tables, and nothing checks read-only properties. Preview new screens and changes to layout, size or structure; a change to only text, colour or behaviour needs no preview.
- **Preview in Edit mode:** run this with Studio MCP `execute_luau` (no Play session needed), capture it with `screen_capture`, then call `Preview.Clear()`:

  ```lua
  local Preview = require(game.StarterPlayer.StarterPlayerScripts.Controllers.UIController.Preview)
  return Preview.Show("Shop", { Size = Vector2.new(705, 338), Data = { Cash = 1500 } })
  ```

  It clones the UI modules on every call, so changes Rojo has synced show without restarting Studio. It draws into `StarterGui.UIPreview`, which is never saved with the place. It passes no controllers unless you give them in `Controllers`, and `Open` and `Close` do nothing. `Size` is the whole area the screen gets; at runtime Hud and Overlay screens also lose the strip under Roblox's top bar.
- **Phone and laptop:** take each preview at a phone size (`Vector2.new(705, 338)`) and at a laptop size (`Vector2.new(1366, 768)`, or no `Size` for the whole viewport). Look at both captures. Cramped rows, clipped text and controls with nothing to do fail review, even when the measurements fit.
- **Play test:** run one when behaviour matters (data, packets, opening and closing), and check the output for `[UIController]` warnings.
