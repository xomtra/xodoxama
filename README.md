# Kaiju Egg (prototype)

A small Roblox game prototype: hatch eggs into monsters, place them in your base to earn coins and
send them into the arena for duels (1v1) or squad fights (3v3). Rewards come from the game; nothing
is wagered and the loser keeps their monsters. The prototype has **no monetization**.

Status: prototype, not released. Target content maturity rating: Moderate (9+).

## Setup

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder.
   It installs the pinned versions of Rojo, Wally, selene, StyLua, luau-lsp and Lune from `rokit.toml`.
2. Install the Rojo plugin in Roblox Studio (`rojo plugin install`).
3. Run `rojo serve`, open a place in Studio and click **Connect** in the Rojo plugin.
4. Build a place file without Studio: `rojo build -o build/game.rbxl`.

The code uses Luau string requires (`require("../Types")`) inside `src/shared`, so it needs a current
Roblox Studio.

## Layout

| Path | Synced to | What |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | config and pure game rules, no Roblox services (also run under Lune) |
| `src/server` | `ServerScriptService.Server` | entry point, player data, remotes, services |
| `src/client` | `StarterPlayerScripts.Client` | UI and input only; the client never decides outcomes |
| `tests` | not synced | pure-logic tests, run with `lune run scripts/test` |
| `assets/source` | not synced | source art in Git LFS (see `docs/art.md`) |

The map (Workspace.Bases with `Anchor` and `Slot1`..`Slot8` parts, Workspace.Arena with pits that have
`PadA`/`PadB` and props tagged `Breakable`) is built from plain parts by `src/server/Services/World.luau`
when the place has none, so an empty Baseplate place is enough. A map built in Studio later wins.

## Playing a local test in Studio

1. `rojo serve` (the Mac setup uses port 34872: `rojo serve --port 34872`), open a new **Baseplate**
   place in Studio and click **Connect** in the Rojo plugin.
2. **Play** (F5) for one player: buy an egg, wait for it to hatch, open **Aréna** and try **Trénink**.
3. For duels: **Test > Clients and Servers**, 2 players. Both pick a monster and click **Souboj 1v1**.
4. Without *Game Settings > Security > Enable Studio Access to API Services* each test starts with a
   fresh profile that is not saved. That is fine for a test with kids.
5. The roaming creatures (Stínožrout, Hromotluk, Hejkal) are smooth meshes built at runtime. Turn on
   *Game Settings > Security > Allow Mesh / Image APIs* (needed in Studio and in the published game),
   otherwise they show up as dark blobs. Their source models are in `art/creatures/`.

## Checks (same as CI)

```sh
stylua --check .
selene src
rojo sourcemap -o sourcemap.json
luau-lsp analyze --sourcemap=sourcemap.json --definitions=globalTypes.d.luau --platform=roblox src
lune run scripts/test
rojo build -o build/game.rbxl
```

## Rules for contributors

- Every `RemoteEvent` is created through `src/server/Net.luau` with a validator and a rate limit.
- Player data changes need a migration in `src/server/Data/Migrations.luau` and a `schemaVersion` bump.
- No Robux for random items, no paid trading, no wagering on fights, no pushy shop text. See `docs/adr/`.

See `SECURITY.md` for reporting vulnerabilities. License: not decided yet (all rights reserved until then).
