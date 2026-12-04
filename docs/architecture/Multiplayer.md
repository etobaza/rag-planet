# Multiplayer

## Owns

- `src/server/Services/MultiplayerService`: this server's code and listing, room rules, every hop (quick join, join by code, make room, leave), invite auto-join and the `SetPvp` opt-in. `Listing.luau` wraps the MemoryStore map, `Travel.luau` retries teleports.
- `src/shared/Multiplayer/Code.luau`: game codes. `src/shared/Multiplayer/Directory.luau`: records, rows, wire format, search, sorts and the quick-join pick, tested by `tests/Multiplayer.luau`.
- `src/shared/Config/Multiplayer.luau`: room options and bits, limits, timings, sorts and result texts.
- `src/client/Controllers/UIController/Screens/Multiplayer`: the window (Play, Open games, Room, Join code tabs). `Requests.luau` sends for it (`Multiplayer`, `Games`, `Friends`, `Invite`).

## Outside the code

- Solo start comes from experience settings, not code: Max Players 6 and Server Fill set to Customize with 5 reserved slots. The service warns when `Players.MaxPlayers` differs from config.
- MemoryStore sorted map `MultiplayerGames`: one record per server keyed by its code, expiring unless the heartbeat refreshes it.
- Workspace attributes: `MultiplayerCode` (set while this server's record is stored) and `MultiplayerFlags` (room rules), read by the window.
- Invites carry the code as `LaunchData`; an invited player who arrives in their own server is sent to that code.
- Rooms are reserved servers made with a fresh GUID; the record keeps it (`PrivateServerId` matches it in production). Rules travel as `TeleportData.Flags`, read from the first arrival.
- Off in Studio (no JobId). VIP servers get no code.

## Invariants

- The server picks every destination; the client sends only an action, rule bits and a typed code, each rate limited and validated.
- Codes come from the JobId, so a friend's `GameId` maps to the code their server stores, public or room.
- A room's rules come only from the teleport data that made it. Fighters, Armed and FightBack go through `ProgressService:Force`; FriendlyFire sets every player's `Pvp` attribute and blocks `SetPvp`.
- FriendsOnly rooms are stored but never listed: reachable by code, invite or a friend's Join.

## Common changes

- Add a room rule: an entry in `Options` with a free bit below `Bits.Room`, plus `Forces` when it maps to a forced setting. The listing row stores flags in one byte.
- Change the server size: `MaxPlayers` in config and the experience setting together.

## Known limitations

- Location and the Nearest sort use the first player's country, not the datacenter; Roblox exposes no server region.
- Settings and Dummies windows do not show that a room forces a rule.
- Friends in rooms show only if `GetFriendsOnlineAsync` returns their `GameId` for reserved servers.
- A code collision leaves the second server unlisted (warned) until it closes.
- Solo start, quick join into reserved slots, invites and rooms are untested with real accounts.
