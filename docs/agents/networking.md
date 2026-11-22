# Networking

Read when: adding or changing packets, or anything that sends data between client and server. The rules in [AGENTS.md](../../AGENTS.md) still apply.

- Define every Packet channel in `src/shared/Packets.luau`.
- `Packet(name, ...types)` declares an event; `:Response(...types)` makes it a request with a 10-second default timeout. Raise `ResponseTimeout` for anything that waits on a save.
- Services bind `OnServerEvent`/`OnServerInvoke` in `Start` and clear them in `Destroy`. Validate the sender, every argument and range on the server.
- Rate limit every packet the client can send with `Utils/RateLimit`, as in the example under Adding a system in [systems.md](systems.md): the handling service creates `RateLimit.new(count, window)` (`count` calls per `window` seconds per player), checks `limiter:Allow(player)` first in the handler, and calls `limiter:Remove(player)` on `Players.PlayerRemoving`. An over-limit event is ignored; an over-limit request returns a rejection that matches its response types, such as `false` for `Packet.Boolean8` or `0` for a number. Debounce buttons on the client so normal use never hits the limit.
- Use the same module for limits that are not per packet (per action, per target, shared across packets); its key can be any value. Packet itself also drops a player's traffic above 8 KB per frame.
- Packet is for actions and Replica is for state. Clients send requests and receive events through Packet; the server's player data reaches clients through Replica (see [player-data.md](player-data.md)). Do not add packets that mirror data a replica already holds.
- Prefer Packet over RemoteEvents and RemoteFunctions. Use attributes only for simple values that belong to an instance, such as a plot's owner or the Bootstraps' `Ready`.
