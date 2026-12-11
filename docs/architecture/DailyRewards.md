# Daily rewards

The login calendar. Grants, trials, event charges and cosmetics are in [Progression and economy](Progress.md).

## Owns

- `src/shared/Progress/Calendar.luau`: pure rules shared by server and UI (which day is next, streak, streak bonus, what a row pays this player); tested by `tests/Progress.luau`.
- `src/shared/Config/Progress.luau`: the 28 rows in `calendarRows`, `CalendarWeek` and `Streak`.
- `src/server/Services/ProgressService/Claims.luau`: the claim (`Progress.Actions.Calendar`); `Rewards.Owner` tells `Calendar.Resolve` what the player already has.
- `src/client/Controllers/UIController/Screens/Rewards`: the Daily Rewards window. `Board` is the calendar itself and is also the Journal's Rewards tab; `Day` draws a card, `Prize` turns a row into name, art and toast text.
- `src/client/Controllers/UIController/init.luau`: opens the window once per session after loading, when today is unclaimed and no window is open.

## Outside the code

- `assets/images/Store/Rewards.png`: 3x2 atlas of 320 px cells (streak flame, title medal, tool crate, small KO pile, emerald skin, gold skin); cell order is `cells` in `Prize`. Sources and `pack.py` are in `codex-images/rewards`.
- Other card art reuses the store icons in `assets/images/Store` (`Tool`, `Event`, `Offer`).
- Saved under `Calendar` in player data: `Days` (rewards claimed, never reset), `Last` (UTC day of the last claim) and `Streak`.

## Invariants

- One claim per UTC day. Missing a day resets the streak, never the calendar position; after day 28 the calendar starts over.
- Every seventh day is a jackpot: a Robux-only tool to keep, plus a title or skin.
- The server and the cards call the same `Calendar.Resolve`, so a card never promises something the claim does not pay.
- A prize the player cannot use (tool or cosmetic already owned, event with unlimited uses, no ladder tool left) pays the row's `Fallback` KOs instead.
- Claimed cards show the row's headline prize, not what it would pay now.
- The streak bonus is KOs only, and reward KOs are never doubled by the 2x KOs pass.

## Common changes

- Change a day: edit its row in `calendarRows`. A row whose prize can be moot (tool, single-tool trial, event) needs a `Fallback`; `tests/Progress.luau` checks it.
- Change a jackpot: its tool must be `RobuxOnly` with store art in `assets/images/Store/Tool`.
- Add card art: add a cell to `pack.py` and to `cells`, repack, then `scripts/prepare-images.ps1` and `scripts/sync-assets.ps1`.

## Known limitations

- Studio owns every pass (`GameConfig.UnlockAll`), so event and trial days show their KO fallback there.
- A claimed next-tool or trial day shows a generic card, because the granted tool is not saved.
- The day flips at 00:00 UTC for everyone, not at local midnight.
