# Interface

## Owns

- `src/client/Controllers/UIController`: every screen, the toast queue, the persistent banner, the hit-line panel, window blur and the modal-open state; other systems call `Open`, `Close`, `Toggle`, `Toast(text, tone)`, `Banner(text?)`, `HitLine(title, detail?)` and read `IsModalOpen`.
- `src/client/Controllers/UIController/Screens/Hud`: sandbox HUD (menu tiles, key legend, hotbar, KO pill, hint and hit lines, touch cluster around the jump button).
- `Screens/Reticle.luau`: the crosshair and hit marker (`Hud/Crosshair.luau`) in their own inset-free ScreenGui, so screen centre matches the aim ray. It sits at the centre while the mouse is locked and follows the mouse otherwise (`SandboxController:IsPointing`, `GetPointer`); the sandbox controller hides the system cursor while it shows.
- `src/client/Controllers/UIController/Screens`: `FlightHud`, `Scan`, `Effects` (hurt vignette, edge flash, fade, sniper scope), `Toasts`, `Loading`, `LensDust` and the windows `Tools`, `Lab`, `Dummies`, `Travel`, `Social`, `Shop`, `Progress`, `Settings`, `Events` and the docked `Talk`.
- `src/client/Controllers/UIController/Requests.luau`: every request a screen sends (settings, progress claims, purchases, loadout, sandbox actions, PvP, talk); settings are applied at once locally and merged into one `ProgressSetting` send per 0.25 s.
- `src/client/Controllers/UIController/Apply.luau`: pushes saved FX and audio settings into `FxController` and `AudioController`.
- `src/client/Controllers/UIController/IconLayout.luau`: cell order of the icon atlases; `tests/Icons.luau` fails until every tool key has a glyph.
- `src/client/Controllers/UIController/Widgets/Plaque.luau`: world text on an invisible anchor part (SurfaceGuis in pixels per stud, so `Theme.TextSize` sets physical size); playground signs and score plates use it.
- `src/server/Services/SocialService.luau`: the rate-limited `SetPvp` request that sets the player's `Pvp` attribute.
- `assets/images/Icons`: `Interface`, `Tools` and `Extra` atlases (128 px white glyphs, tinted in code), the window `Shadow` and the `Scope` mask.

## Outside the code

- Atlas sources are 4x4 sheets in `codex-images/icons`; the atlases are rebuilt from them with the scratch packer and `scripts/prepare-images.ps1`.
- Tool cards show `ReplicatedStorage.ToolModels.<Key>` and the Dummies card shows `ReplicatedStorage.Rigs.Dummy` when present, else the tool glyph.
- UI sounds play from `SoundService.Sfx.UI.<Name>` (Click, Tab, Toggle, Open, Close, Equip, Toast, Error, Reward, Ko) and are skipped when missing.

## Invariants

- Screens read controller state (`SandboxController`, `FlightController`, `NpcController`, `GadgetController`, `EventController`) and player data; they never own game state.
- While a window is open the HUD ScreenGuis are disabled, touch movement is off, `SandboxController:SetBlocked(true)` swallows gameplay input and gamepad B closes it.
- Tool previews clone their model only while the card is on screen in an open window and drop it 120 s after the window closes.
- Nothing in the HUD writes a source every frame; only tweens, springs and the 10 Hz scan readout animate.

## Common changes

- Add a tool glyph: add a cell to a sheet, rebuild the atlas, add the key to `IconLayout.luau` in the same order and sync.
- Add a window: a module in `Screens`, a line in the `screens` table of `UIController/init.luau`, a tile in `Screens/Hud/Menu.luau`.
- Show a transient message from any system: `UIController:Toast(text, "Info" | "Good" | "Bad")`.

## Known limitations

- Floating damage numbers are not drawn: no system exposes per-hit damage on the client.
- Lab time and click-mode states are mirrored from `GadgetController` when the window opens or a row is pressed, since its getters are not reactive.
- Talk sends through `Packets.NpcTalk`, which the NPC brain has not added yet; until then the window toasts that talking is not ready.
- Unequipping clears the slot through `SandboxController:SetLoadout`; the server keeps its copy until `ToolLoadout` accepts id 0.
