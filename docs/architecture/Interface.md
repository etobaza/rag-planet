# Interface

## Owns

- `src/client/Controllers/UIController`: every screen, the toast queue, the persistent banner, the hit-line panel, window blur and the modal-open state; other systems call `Open`, `Close`, `Toggle`, `Toast(text, tone, icon?)`, `Banner(text?)`, `HitLine(title, detail?)` and read `IsModalOpen`.
- `src/client/Controllers/UIController/Screens/Hud`: sandbox HUD (menu tiles, key legend, hotbar, KO pill, hint and hit lines, touch cluster around the jump button).
- `Screens/Reticle.luau`: the crosshair and hit marker (`Hud/Crosshair.luau`) in their own inset-free ScreenGui, so screen centre matches the aim ray. It sits at the centre while the mouse is locked and follows the mouse otherwise (`SandboxController:IsPointing`, `GetPointer`); the sandbox controller hides the system cursor while it shows.
- `Screens/Scan`: the scan panel while scanning, and the hit card (`HitCard`) for 4 s after the local player hits a dummy, unless `MiniScan` is off. Both show the same `Figure` (dummy body, `AnatomyRig` bones and organs from `Anatomy`, lost parts ghosted); a hit flashes the struck part and pings a ring on it. The card adds name, state, headline injury, heart and blood.
  - Right-centre on keyboard and gamepad. On touch the card is a short strip at top-right, left of the Fly button, and the panel is docked at the left under the round row, starts folded (no ECG), draws over the menu tiles (`Order = 2`, above the docked Pet and Talk at 1, which clear the touch controls) and sinks taps. On every device its body scrolls rather than grow past the screen.
- `src/client/Controllers/UIController/Screens`: `FlightHud`, `Wanted` ([Wanted](Wanted.md)), `Feats`, `Scan`, `Effects` (hurt vignette, edge flash, fade, sniper scope), `Toasts`, `Loading`, `LensDust` and the windows `Tools`, `Lab`, `Dummies`, `Travel`, `Multiplayer` ([Multiplayer](Multiplayer.md)), `Shop` ([Shop](Shop.md)), `Progress`, `Rewards` ([Daily rewards](DailyRewards.md)), `Settings`, `Events` and the docked `Talk`.
- `src/client/Controllers/UIController/Requests.luau`: every request a screen sends (settings, progress claims, purchases, loadout, sandbox actions, PvP, multiplayer, talk); settings are applied at once locally and merged into one `ProgressSetting` send per 0.25 s.
- `src/client/Controllers/UIController/Apply.luau`: pushes saved FX and audio settings into `FxController` and `AudioController`.
- `src/client/Controllers/UIController/ChatTags.luau`: TextChatService prefixes, `[VIP]` for the `ChatTag` perk and the sender's `Title` attribute. `UsePasses.luau` is the reactive `Passes` attribute reader.
- `src/client/Controllers/UIController/IconLayout.luau`: cell order of the icon atlases; `tests/Icons.luau` fails until every tool key has a glyph. `EventIcons.luau` maps event keys to glyphs for the Events window and Shop charges. `Start` preloads every atlas (`Icons.Sheets`).
- `src/client/Controllers/UIController/Widgets/Plaque.luau`: world text on an invisible anchor part (SurfaceGuis in pixels per stud, so `Theme.TextSize` sets physical size); playground signs and score plates use it.
- `assets/images/Icons`: `Interface`, `Tools`, `Extra` (sources `sheet-x1` to `x4`), `Rows` (`sheet-r1` to `r4`; all four full) and `Labels` (`sheet-l1` to `l4`, 3 free cells) atlases (128 px white glyphs, tinted in code), the window `Shadow` and the `Scope` mask.

## Outside the code

- Atlas sources are 4x4 sheets in `codex-images/icons`, packed in order (sheet k cell i is slot 16k+i); the atlases are rebuilt from them with the scratch packer and `scripts/prepare-images.ps1`. The packer gives the `Rows` body-type cells one shared scale and foot line; other cells are cropped at grey 48 and fit to 108 px, centred. `city.png` holds drawn glyphs not yet packed (Lifesaver, Ambulance, Hospital, Medic, Boat, Anchor, Memory, Dent).
- The dash gauge (`gauge` in `Screens/FlightHud.luau`) draws from `assets/images/Flight/DashBar.png`, packed by `codex-images/dash/pack.py` from `kit-slant.png`: 72 px rows of plate, frame, inner fill (the plate inset past the frame line, gloss baked in) and chevron strip (12 periods); the script prints the inner box and slant that the `art` table holds. It has soft edges, so it skips `prepare-images.ps1`.
- The gauge's fill is the inner sprite clipped at the charge, with a slanted cap cut from the sprite's right end, so nothing leaves the frame. A gold notch marks the touch gear's cap.
- Tool cards show `ReplicatedStorage.ToolModels.<Key>` and the Dummies card shows `ReplicatedStorage.Rigs.Dummy` when present, else the tool glyph.
- UI sounds play from `SoundService.Sfx.UI.<Name>` (Click, Tab, Toggle, Open, Close, Equip, Toast, Reward, Ko, Talk) and are skipped when missing.

## Invariants

- Screens read controller state (`SandboxController`, `FlightController`, `NpcController`, `GadgetController`, `EventController`) and player data; they never own game state.
- While a window is open the HUD ScreenGuis are disabled, touch movement is off, `SandboxController:SetBlocked(true)` swallows gameplay input and gamepad B closes it. Any open window, docked Talk and Pet included (`SetFreed`), suspends the mouse lock until it closes.
- Aim assist (`src/client/Controllers/SandboxController/Assist.luau`, setting `AimAssist`) runs only while the preferred input is touch or gamepad and an aimed tool is held: it slows the look near a target, pulls gently only while the player acts, and bends near misses (`Assist.Bend`). The server still judges every hit.
- Tool previews clone their model only while the card is on screen in an open window and drop it 120 s after the window closes.
- Nothing in the HUD writes a source every frame; only tweens, springs and the 10 Hz scan readout animate, and looping tweens (ECG, heartbeat) run only while shown.
- A setting with a `Perk` shows the pass that grants it and its price until the player owns it ([Shop](Shop.md)). The Track tab's Title row cycles owned titles only.
- One glyph per meaning: a setting row shows the glyph named after its key (`Widgets/Setting`), choice settings can pass `ChoiceIcons`, toasts default to `Notice`, `Success` or `Warning` by tone, and the legend and touch Use and Alt icons follow the held tool (`Hud/State.UseIcon`, `AltIcon`).
- Badges, NEW and TRIAL tags sit at `ZIndex` 4 above their icon. The hotbar scroller pads its slots so scaled and tagged slots never clip.
- The walking Fly button sits under the top-right menu row on every device, so the touch cluster's right column stops at Jump and Fall; View, Slow and the other one-shot actions are in the top-left round row (`Touch.Row`). On touch the menu is two rows of two, as a third row sat over the joystick: Travel has no tile and the round Dummy button opens the Dummies window. Right-centre belongs to the scan panel and hit card off touch.

## Common changes

- Add a tool glyph: add a cell to a sheet, rebuild the atlas, add the key to `IconLayout.luau` in the same order and sync.
- Add a window: a module in `Screens`, a line in the `screens` table of `UIController/init.luau`, a tile in `Screens/Hud/Menu.luau`.
- Show a transient message from any system: `UIController:Toast(text, "Info" | "Good" | "Bad", icon?)`.

## Known limitations

- Floating damage numbers are not drawn: no system exposes per-hit damage on the client.
- Saved settings with no consumer are not shown: `AutoGrab`, `InjuryFeed`, `DamageNumbers`, `MoveSpeed`, `Severing`. Dummy settings are in [Dummy settings](DummySettings.md).
- Lab time and click-mode states are mirrored from `GadgetController` when the window opens or a row is pressed, since its getters are not reactive.
- Talk opens and targets through `TalkController` with any tool in hand ([Dummy minds](DummyMinds.md)).
- Unequipping clears the slot through `SandboxController:SetLoadout`; the server keeps its copy until `ToolLoadout` accepts id 0.
