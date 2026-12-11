# Shop

Passes, products and grants are in [Progression and economy](Progress.md); this is the storefront and the places that prompt a purchase.

## Owns

- `src/client/Controllers/UIController/Screens/Shop`: the Shop window. `Catalog` builds items and pages and knows what an item costs bought separately; `Card`, `Hero` and `Look` draw them.
- `src/client/Controllers/UIController/Prices.luau`: reactive live Robux prices, with the config price until one loads. `Prices.Text` is the Robux glyph and price for a button.
- `src/client/Controllers/UIController/Widgets/Modal.luau`: `Zoom` lets a window grow past the content scale where the screen has room; the Shop uses it.
- `src/client/Controllers/UIController/Widgets/Shine.luau`: a light band swept across a surface by a phase source.
- `src/client/Controllers/UIController/Widgets/Tile.luau`: `Promo` gives a HUD tile a periodic icon wiggle, gold glint and shine while it otherwise looks like its neighbours; the Shop tile uses it while no window is open.

## Outside the code

- `assets/images/Store`: 320 px copies of the store icons, in `Pass`, `Event`, `Tool` and `Offer`, named after the pass key, event key, tool key or product name. Masters and the icon style are in `codex-images/store`.
- Live prices differ from `Store.luau`: managed and regional pricing are on, so never show a config price where a live one is known.
- The `Shockwave` pass and its `Gift.Shockwave` product are live; ids are in `Store.Setup`.

## Invariants

- A saving is computed (`Catalog.Saving`): the price against the parts bought separately, from live prices only when every part has one, hidden under 8%.
- The Starter pack is available on join. The Comeback bundle unlocks after time away and stays available, including for players whose old offer expired.
- The offer countdown is a display loop. Purchased one-time offers stay visible as owned.
- Each page leads with its first unowned, available hero; an owned pass card stays, dimmed.
- Locked things prompt their purchase where the player meets them: Lab toggles, perk settings (`Widgets/Setting`), the Events window (Start without a charge, Unlimited Events) and the flight Shock button. The server still decides every outcome.
- The on-demand shockwave (`Flight.ShockAction`) needs the `Shockwave` perk on the server; `FlightController.Shock` prompts the pass instead of sending. Landing slams and impact shockwaves stay free.

## Common changes

- Add a pass or product: add it to `Store.luau` and `Setup`, add its art under `assets/images/Store`, sync, then give it a pitch in `Catalog`.
- Feature an item: add it to a page's `Heroes` in `Catalog`.

## Known limitations

- Studio owns every pass (`GameConfig.UnlockAll`), so locked states and prompts only show in a published server.
- The `Passes` attribute is 0 until ownership loads, so an owner pressing Q in the first seconds can see the pass prompt.
