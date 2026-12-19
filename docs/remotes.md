# RemoteEvents: authorization matrix

Every client request goes through `src/server/Net.luau`: rate limit per player and remote, then a
validator (`src/server/Validate.luau`, negative tests in `tests/Validate.spec.luau`), then the handler,
which checks ownership and game state on the server. Anything that fails is dropped (fail-closed).

## Client -> server

| Remote | Arguments | Rate limit | Validator | Server-side checks in the handler |
|---|---|---|---|---|
| `BuyEgg` | `eggId: string` | 0.5 s | known egg id, max 32 chars | enough coins, free slot; price is read from server config |
| `JoinArena` | `mode: string, slots: {number}` | 1 s | known mode; array of distinct integer slots 1..8, length = team size; non-array or oversized tables rejected | every slot holds a monster the player owns; not already queued or fighting |
| `LeaveArenaQueue` | none | 1 s | none needed | only removes the caller from queues |
| `Roar` | none | 0.2 s | none needed | caller is in a running fight; cooldown enforced by `Battle.roar` |
| `ReleaseMonster` | `slot: number` | 0.5 s | integer slot 1..8 | the caller owns a monster in that slot; refused while queued or fighting; pays nothing back |

## Server -> client (no input accepted)

`State`, `Notify`, `Hatched`, `BattleUpdate`, `ArenaStatus`, `Bitten` (Šumák bump direction), `Gulp` (creature model, eaten player: Hejkal opens its mouth and a toilet flushes; the server sends the player home), `Carry` (creature model, player, holding: Můra grabbed the player or set them down; the held player's own client hangs their character under the claws), `Splat` (where Stínožrout's glob landed, splash radius, slimed players, sound id), `Bonk` (where Hromotluk's club, the dog's feet or the cat's ball landed, hit radius, hit players, sound id, word: the client booms if there is a sound, throws dust, shakes the camera and shows the hit players the word, "BONK!" or "PLACK!"; the server itself pushes bonked players into the ground or lays stomped ones flat and lets them out). Created with `Net.event`; the server
ignores anything a client fires on them.
