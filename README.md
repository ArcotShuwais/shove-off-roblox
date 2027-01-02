# SHOVE OFF!

A mobile-first arcade **knockback battle royale** for Roblox. No guns, no building, no slow lobbies.

12 fighters drop onto a floating arena made of 12 rings of tiles around a solid core. The outer ring turns red, shakes, then drops into the void. You get **SHOVE** (a short forward blast) and, if you grab a **Power Orb**, one extra ability. Launch rivals off the edge. Last one standing wins. A round lasts up to about 3 minutes, and empty slots are filled with bots.

**Repo:** <https://github.com/ArcotShuwais/shove-off-roblox>

| Part | What is in the game |
| --- | --- |
| Arena | 8 crumbling rings + core, 224 studs across, with glowing neon rims along a cyan-to-crimson colour ramp, pulsing outer edge on the next drop ring, starry cosmic sky, soft nebula puffs, swirling void vortex, bobbing floating rocks/monoliths, and light void sparks. A ring drops every 9.5 s after a 2.5 s red warning; the whole floor is gone after about 85 s, so that is the longest a round lasts. |
| Dead-player lobby | Floating viewing island beside the arena at the same Y height (`X = 158`, 30 studs clear of `TotalRadius`), with raised viewing steps, low glass/neon rails, invisible safety barriers, working jump and chat, one `LeaderboardFront` board (Top Wins & Top KOs, top 8, bigger phone-readable rows, facing the seats and arrival spot), a server-synced `"Next round in Xs"` countdown during `Podium`, and a glowing `SPECTATE` pad (+ bottom bar button) that toggles between the lobby and arena spectate view. Arrival faces the arena with the pad and single board in view (`Config.Lobby.Board...` and `ArriveLook`). Leaderboard data updates at round end, every 60 s and about a second after a real player scores a knockout. |
| SHOVE | Forward cone, 2.5 s cooldown, checked on the server. |
| 4 abilities (from Power Orbs) | **Dash Strike** (snappy 20-stud dash the way you face, rivals or not, that stops before the edge), **Ground Slam** (blast everyone within 15 studs), **Tornado Push** (a wide wind wall that sweeps 46 studs), **Shockwave Push** (internal ID `MagnetPull`: 360-degree AoE blast shoving every rival within 20 studs outward). Each orb shows its ability colour and emblem, and every ability is **one-time use** until you grab another orb. |
| Coins and quests | 2 per ring-out, 10 per win, 1 per orb (2 for Premium owners), plus 3 daily quests picked per UTC day per player from an 8-quest pool (`SHOVE 5 OFF`, `GRAB 3 ORBS`, `REACH TOP 6`, `WIN 1 ROUND`, `LAND 10 HITS`, `PLAY 2 ROUNDS`, `USE 3 ABILITIES`, `REACH TOP 3`), plus 1 repeatable quest (`KO 3 RIVALS` → +15 coins, +50 XP) unlocked once all 3 dailies are done. |
| Shop (the **SHOP** button) | 5 tabs: **Cosmetics**, **Equip**, **Bundles**, **Pass** and **Buy Coins**. The coin balance sits in the header of every tab. **Pass** shows the Premium perks, dynamic 10-tier Free vs Premium reward breakdown, permanence note, and buy button above the tier track. |
| Coin shop (Shop → **Cosmetics** tab) | 9 items: 5 basics for 50–120 coins and a rare top shelf at 1500, 3000 and 6000 coins. Battle Pass items are never sold here. |
| Poses | Code-built poses on the R6/R15 rig: an idle stance whenever you stand still (pads, match, lobby) and a victory pose on the podium, matching the logo cards. |
| Robux shop (Shop → **Bundles** / **Buy Coins** tabs) | 3 one-time GamePass bundles (real IDs wired, each gives permanent cosmetics plus a one-time coin bonus of 250 / 600 / 1500) and 3 repeatable Developer Product coin packs (300 / 800 / 2000 coins, real IDs wired, section 13). |
| Battle Pass | 10 tiers, 3300 XP, a Free row and a Premium row (GamePass `2136138874`, 249 Robux). Shown in the **PASS** button and in Shop → **Pass**. Premium owners get permanent perks: +25% coins on knockouts, round wins, orbs and quests, and +20% pass XP (combat is unchanged). Launch promo: the first 100 real players who complete 5 games receive Season 1 Premium Pass free (shared `KnockoutBR_LaunchPromo_v1` / `season1_play5_first100`). |
| Item logos | `assets/logos/<itemId>.png`: Kitler's real item logos (13 PNGs). All 22 cosmetics have an uploaded logo wired in `Config.ItemIcons` (section 9); the other 9 exist only as Roblox uploads. |
| Orb logos | `assets/orbs/`: `dash.png`, `slam.png`, `tornado.png`, `magnetpull.png` (4 PNGs), all uploaded to Roblox and wired in `Config.Orbs.EmblemImages`. |
| Daily retention | 7-day login streak (25 / 50 / 75 / 100 / 125 / 150 / 200 coins, wraps after day 7, resets on missed day, **DAILY** button) plus a Daily First Win Bonus (+50 coins once per UTC day). Both reset at 00:00 UTC and are saved atomically server-side. |
| Saving | Coins, lifetime wins/KOs (mirrored to `OrderedDataStore`s for the lobby leaderboard), daily streak (`lastLoginDay`, `streakDay`, `lastFirstWinDay`), UTC daily + repeatable quests (`dailyQuests`), pass XP, claims, shop items, planted receipts and equipped cosmetics are saved per player. |
| HUD | Built for small landscape phones (checked at 705×338) and desktop. |

---

## 1. File map

```
KnockoutBR.rbxlx                 the whole game pre-built as a Roblox place file (open this in Studio)
default.project.json             Rojo project file (maps src/ into the Roblox services)
selene.toml                      lint settings (std = "roblox")
README.md                        this file
assets/logos/                    Kitler's real item logos, one PNG per item Id (uploaded IDs are in Config.ItemIcons)
assets/orbs/                     ability orb logos: dash.png, slam.png, tornado.png, magnetpull.png (IDs go in Config.Orbs.EmblemImages)
.github/workflows/build-place.yml  rebuilds KnockoutBR.rbxlx from src/ with Rojo on every push
src/
├── ReplicatedStorage/
│   └── KnockoutBR/
│       └── Shared/
│           └── Config.luau      (ModuleScript)  every tunable number, colours, sound IDs, bot names
├── ServerScriptService/
│   └── KnockoutBR/
│       ├── Main.server.luau     (Script)        server entry point: lighting, remotes, arena start
│       ├── Arena.luau           (ModuleScript)  builds the arena, warning + crumble, reset, podium, spawn pads
│       ├── ShoveService.luau    (ModuleScript)  SHOVE + the shared knockback toolbox (launch / push / hit tests / FX parts)
│       ├── Abilities.luau       (ModuleScript)  the 4 Power Orb abilities (server-side hits and knockback)
│       ├── OrbService.luau      (ModuleScript)  Power Orb pedestals, pickup, respawn timer, ring-drop cleanup
│       ├── BotService.luau      (ModuleScript)  bot models (name + avatar), bot AI, bot animations
│       ├── Economy.luau         (ModuleScript)  coins, quests, DataStore load/save (all pcall wrapped)
│       ├── BattlePass.luau      (ModuleScript)  pass XP, claims, Premium GamePass, cosmetic effects
│       ├── ShopService.luau     (ModuleScript)  coin shop purchases, equip and unequip, Robux prompts
│       ├── RobuxService.luau    (ModuleScript)  GamePass bundles, Developer Products (coin packs + Chaos Actions), ProcessReceipt
│       ├── ActionService.luau   (ModuleScript)  Chaos Actions: fires or holds a bought action (section 14)
│       ├── BoostService.luau    (ModuleScript)  Boosts: tier skip, streak saver, quest reroll, 2x coins (section 15)
│       ├── GiftService.luau     (ModuleScript)  Gifting: Premium Pass and Bundles via saved grants (section 16)
│       ├── VipService.luau      (ModuleScript)  VIP Status GamePass: [VIP] tag, gold chat, VIP Lounge (section 17)
│       └── RoundManager.luau    (ModuleScript)  round states, fighters, spawning, ring-outs, credit, winner, HUD messages
└── StarterPlayer/
    └── StarterPlayerScripts/
        └── KnockoutBR/
            ├── HUD.client.luau    (LocalScript)  HUD, action buttons, Battle Pass and Cosmetics panels, spectator camera
            ├── CosmeticFx.client.luau (LocalScript)  draws the shove trails, dash trails and ring-out effects
            ├── ActionFx.client.luau (LocalScript)  Chaos Actions: banner, world effects, quick REVIVE button
            ├── DashGuard.client.luau (LocalScript)  stops your own dash at the arena edge, without lag
            ├── PoseClient.client.luau (LocalScript)  draws the equipped poses on every character, each frame
            └── ClientFx.luau      (ModuleScript) screen shake + local 2D sounds
```

In Studio, the game tree looks like this (Rojo creates it for you):

```
ReplicatedStorage
└── KnockoutBR (Folder)
    └── Shared (Folder)
        └── Config (ModuleScript)
ServerScriptService
└── KnockoutBR (Folder)
    ├── Main (Script)
    ├── Arena (ModuleScript)
    ├── ShoveService (ModuleScript)
    ├── Abilities (ModuleScript)
    ├── OrbService (ModuleScript)
    ├── BotService (ModuleScript)
    ├── Economy (ModuleScript)
    ├── BattlePass (ModuleScript)
    ├── ShopService (ModuleScript)
    ├── RobuxService (ModuleScript)
    ├── ActionService (ModuleScript)
    ├── BoostService (ModuleScript)
    ├── GiftService (ModuleScript)
    ├── VipService (ModuleScript)
    └── RoundManager (ModuleScript)
StarterPlayer
└── StarterPlayerScripts
    └── KnockoutBR (Folder)
        ├── HUD (LocalScript)
        ├── CosmeticFx (LocalScript)
        ├── DashGuard (LocalScript)
        ├── PoseClient (LocalScript)
        ├── ActionFx (LocalScript)
        └── ClientFx (ModuleScript)
```

You do **not** need to add RemoteEvents, a SpawnLocation, a Baseplate, or any model by hand. The server creates the arena, the remotes, the orbs and the bots in code at runtime. (`Main` also deletes a default `Baseplate` / `SpawnLocation` if the place has them.)

---

## 2. Get it into Roblox Studio (pick ONE option)

Everything below happens on a PC or Mac with Roblox Studio. Nothing needs to be done on the phone.

### Option A — Open the ready-made place (fastest, no tools)

1. Install Roblox Studio from <https://create.roblox.com/docs/studio/setup> and sign in.
2. Download `KnockoutBR.rbxlx` from this repo and open it (**File → Open from File…**, or double-click the file).
3. Press **Play (F5)**. That is it.

`KnockoutBR.rbxlx` is built from the same `src/` files with Rojo 7.5.1. GitHub rebuilds it on every push, or run `rojo build -o KnockoutBR.rbxlx` yourself (Option B).

### Option B — Live sync with Rojo (best while editing code on the PC)

1. Install Rojo 7.5 or newer. Easiest ways:
   - Install **Rokit** (or Aftman) and run `rokit add rojo-rbx/rojo`, **or**
   - Download the Rojo binary from <https://github.com/rojo-rbx/rojo/releases> and put it on your PATH.
2. Install the **Rojo** plugin in Studio: Studio → **Plugins → Manage Plugins → Creator Store** → search "Rojo" (by rojo-rbx) → Install.
3. Clone the repo, then in a terminal inside the project folder run:

   ```bash
   rojo serve
   ```

   It prints `Rojo server listening on localhost:34872`.
4. In Studio, create a new **Baseplate** place (or open `KnockoutBR.rbxlx`).
5. In Studio: **Plugins → Rojo → Connect**. The Explorer fills with the tree above.
6. Press **Play**. The old `Baseplate` and `SpawnLocation` are removed automatically by `Main`.

Notes:
- `rojo serve` only syncs. To save a place file, run `rojo build -o KnockoutBR.rbxlx`.
- If you sync into a place that was saved with old copies, **Plugins → Rojo → Disconnect** then **Connect** again.

### Option C — Paste the scripts by hand (no Rojo at all)

Create these folders and scripts in Studio's Explorer. **Names must match exactly** (they are case-sensitive).

| Step | In Explorer, create | Class | Name | Paste the contents of |
| --- | --- | --- | --- | --- |
| 1 | `ReplicatedStorage` → Folder | Folder | `KnockoutBR` | – |
| 2 | inside `KnockoutBR` → Folder | Folder | `Shared` | – |
| 3 | inside `Shared` | ModuleScript | `Config` | `src/ReplicatedStorage/KnockoutBR/Shared/Config.luau` |
| 4 | `ServerScriptService` → Folder | Folder | `KnockoutBR` | – |
| 5 | inside that folder | Script | `Main` | `src/ServerScriptService/KnockoutBR/Main.server.luau` |
| 6 | inside the same folder | ModuleScript | `Arena` | `src/ServerScriptService/KnockoutBR/Arena.luau` |
| 7 | inside the same folder | ModuleScript | `ShoveService` | `src/ServerScriptService/KnockoutBR/ShoveService.luau` |
| 8 | inside the same folder | ModuleScript | `Abilities` | `src/ServerScriptService/KnockoutBR/Abilities.luau` |
| 9 | inside the same folder | ModuleScript | `OrbService` | `src/ServerScriptService/KnockoutBR/OrbService.luau` |
| 10 | inside the same folder | ModuleScript | `BotService` | `src/ServerScriptService/KnockoutBR/BotService.luau` |
| 11 | inside the same folder | ModuleScript | `RoundManager` | `src/ServerScriptService/KnockoutBR/RoundManager.luau` |
| 12 | inside the same folder | ModuleScript | `Economy` | `src/ServerScriptService/KnockoutBR/Economy.luau` |
| 12a | inside the same folder | ModuleScript | `BattlePass` | `src/ServerScriptService/KnockoutBR/BattlePass.luau` |
| 12b | inside the same folder | ModuleScript | `ShopService` | `src/ServerScriptService/KnockoutBR/ShopService.luau` |
| 12c | inside the same folder | ModuleScript | `RobuxService` | `src/ServerScriptService/KnockoutBR/RobuxService.luau` |
| 12d | inside the same folder | ModuleScript | `ActionService` | `src/ServerScriptService/KnockoutBR/ActionService.luau` |
| 12e | inside the same folder | ModuleScript | `BoostService` | `src/ServerScriptService/KnockoutBR/BoostService.luau` |
| 12f | inside the same folder | ModuleScript | `GiftService` | `src/ServerScriptService/KnockoutBR/GiftService.luau` |
| 12g | inside the same folder | ModuleScript | `VipService` | `src/ServerScriptService/KnockoutBR/VipService.luau` |
| 13 | `StarterPlayer` → `StarterPlayerScripts` → Folder | Folder | `KnockoutBR` | – |
| 14 | inside that folder | LocalScript | `HUD` | `src/StarterPlayer/StarterPlayerScripts/KnockoutBR/HUD.client.luau` |
| 14b | inside that folder | LocalScript | `PoseClient` | `src/StarterPlayer/StarterPlayerScripts/KnockoutBR/PoseClient.client.luau` |
| 14c | inside that folder | LocalScript | `CosmeticFx` | `src/StarterPlayer/StarterPlayerScripts/KnockoutBR/CosmeticFx.client.luau` |
| 14d | inside that folder | LocalScript | `DashGuard` | `src/StarterPlayer/StarterPlayerScripts/KnockoutBR/DashGuard.client.luau` |
| 14e | inside that folder | LocalScript | `ActionFx` | `src/StarterPlayer/StarterPlayerScripts/KnockoutBR/ActionFx.client.luau` |
| 15 | inside the same folder | ModuleScript | `ClientFx` | `src/StarterPlayer/StarterPlayerScripts/KnockoutBR/ClientFx.luau` |

Do **not** paste a script into a different place — the `require` paths in the code expect exactly the tree above. Delete any default `Baseplate` and `SpawnLocation` (or leave them; `Main` deletes them). You do not need to create any RemoteEvents.

---

## 3. Controls

| Action | Phone | PC (Studio test) |
| --- | --- | --- |
| SHOVE (always available) | Big round button, bottom-right corner | **E** or the button |
| Held Power Orb ability | Second round button right above SHOVE (shows the ability emblem and short name while you hold it; it disappears after one use) | **Q** or the button |
| Move | Left thumbstick (Roblox default) | WASD |
| Battle Pass / shop | **PASS** and **SHOP** buttons, top-left | click the same buttons |

Jumping is switched off for fighters, which also hides the mobile jump button, so the right thumb belongs to the two action buttons.

---

## 4. Test it in Studio

1. Press **Play (F5)**. With one player you get **you + 11 bots**.
2. Watch the Output window. You should see `[SHOVE OFF!] Server ready. Phase 1: core fun loop.` and no red errors.

What to check, in order:

| Time | What should happen |
| --- | --- |
| 0 s | Big gold **3 … 2 … 1** countdown in the middle, tick sound for each number. Top bar shows `ALIVE 12/12`, `ROUND 1`, `--:--`. Under it the coin pill shows `COINS 0` and `+0 THIS ROUND`, and the left side shows three quest lines (for example `KNOCK OUTS 0/3`, `ROUND WINS 0/1`, `ORB GRABS 0/5`). Ten glowing orbs float on pedestals on the three inner rings. Each orb has its ability's colour and a drawn emblem (DASH fist, SLAM ground burst, TORNADO swirl, PUSH magnet emblem), so you can see what it holds before you grab it. |
| 3 s | **"SHOVE!"** flash, round timer starts (3:10 counting down), fighters are released. Bots run at each other and go for orbs. |
| any time | Tap **SHOVE** (or E). A blast ring fires forward. Anyone in the cone gets launched, with a hit sound, screen shake and a white flash. |
| grab an orb | Walk through a floating orb: it vanishes, a chime plays, a toast shows **"GOT DASH STRIKE!"** (or another name) and a second round button appears above SHOVE in that ability's colour with the same emblem and its short name (DASH / SLAM / TORNADO / PUSH). The orb comes back after 6 s with the same ability. |
| use the ability | Tap the ability button (or Q). Every ability is one-time use: it fires once, the button disappears and you need another orb. **DASH** always works and goes the way you face. The other three require a rival in range; if nobody is in range they are **not** used up and the screen shows `NO TARGET IN RANGE`. Check each one: **DASH** moves you 20 studs forward, knocks aside anyone passed, and stops before the arena edge or a red ring (already at the rim facing out: `TOO CLOSE TO THE EDGE`, charge kept); **SLAM** hops, smashes down, bursts a ring and launches everyone nearby outward with a thud and a big shake; **TORNADO** sends a wide glowing wall toward the nearest rival that carries everyone it touches; **PUSH** (Shockwave Push, internal ID `MagnetPull`) expands a glowing pink shockwave ring and shoves every rival within 20 studs radially away from you. |
| grab a second orb | The ability button swaps to the new orb's ability, emblem and short name, ready to use right away. |
| ~7 s | The outer ring turns bright red, shakes, and "FLOOR CRUMBLING!" + three ticks play. |
| ~9.5 s | That ring drops into the void with a thud and a small shake. The next ring gets its warning ~7 s later, and so on every 9.5 s. When ring 3 drops, the orbs on it fall too. |
| when you fall | The screen shows "KNOCKED OUT!" and you hear a falling whoosh. The camera then follows the fight until the next round. |
| last one standing | Winner is teleported to a gold podium above the centre. Banner shows **"YOU WIN!"** or **"<Name> WINS!"** for 3 s, with a victory fanfare. A real winner gets 10 coins (13 with Premium) and quest progress toward `ROUND WINS`. |
| earn coins | Grab an orb (1 coin, 2 for Premium), knock out a rival (2 coins) or win a round (10 coins). A short coin chime plays and a small `+N` floats up beside the coin pill. `COINS` keeps the session total and `+N THIS ROUND` counts only this round. Bots never earn coins. |
| finish a quest | When a quest line reaches its goal (for example `KNOCK OUTS 3/3`), a toast shows `QUEST DONE! +30 COINS`, the reward is added, and that line is swapped for a new quest with 0 progress. |
| +3 s | Arena and orbs reset, new bots, **ROUND 2** countdown. `+N THIS ROUND` goes back to 0. Quests and quest progress carry over to the next round; the `COINS` total never goes down. |

More tests:

- **Two or more players:** Studio → **Test → Local Server** tab → Players: `2` → **Start**. Two Studio windows open. Each player is a fighter; bots fill the remaining 10 slots. A player who joins while a round is running watches as a spectator and takes a bot's slot in the next round. Close one window mid-round: the round keeps going with the rest.
- **Phone layout:** Studio → **Test → Device** tab → pick a phone (for example an iPhone or a small Android in landscape) → **Play**. The SHOVE button is sized from the screen height (86–132 px); the ability button is 80 % of that and sits directly above it.
- **Saved coins (Studio):** saved coins need DataStore access. In Studio, turn on **Game Settings → Security → Allow Studio to access API services** (and API access on the experience). With it off the Output may show a DataStore error from Roblox; the game still runs and coins last for that session only. To test saving: finish one round, stop the play test, press Play again, and check that `COINS` came back. Player data keys are `u_<UserId>` in the `KnockoutBR_Coins_v1` DataStore.
- **Feel and balance:** everything is in `Config` (section 6).

Checks to run before a commit:

```bash
selene src
rojo build default.project.json -o KnockoutBR.rbxlx
```

Get selene from <https://github.com/Kampfkarren/selene/releases> (0.33.0 was used here).

---

## 5. Connect Roblox Studio to your AI assistant (Studio MCP)

Roblox Studio has a built-in **MCP server**. MCP (Model Context Protocol) lets an AI assistant such as Codex, Claude Code, Cursor or VS Code read and edit the open place, run Luau, and start or stop Play mode. It runs as a **local process on your PC using `stdio`** — there is no port or URL to open in a browser.

Steps (from Roblox's official page: <https://create.roblox.com/docs/studio/mcp>):

1. Update **Roblox Studio** to the latest version, sign in, and open a place (for example `KnockoutBR.rbxlx`). Save a copy first (or rely on Version History) before letting an assistant edit it.
2. In Studio, open the **Assistant** window (top-right corner).
3. Click **⋯** → **Manage MCP Servers**.
4. Turn on **Enable Studio as MCP server**.
5. In the same panel, open **Quick connect** and turn on your AI client (the list only shows clients installed on this PC; supported: **Codex CLI, Claude Code, Claude Desktop, Cursor, VS Code, Gemini CLI, Antigravity**). If your client is not listed, install it, restart Studio, and look again.
6. **Restart your AI client** so it loads the new MCP setting. Studio's MCP panel shows a **green indicator with the number of connected clients** when it worked.
7. Check it from the assistant: ask *"List my open Roblox Studio windows."* It should name the place you have open.

If Quick connect is not available, set it up by hand:

- **JSON config** (Claude Desktop, Cursor, and most MCP clients; for VS Code use the top-level key `servers` instead of `mcpServers`):

  ```json
  {
    "mcpServers": {
      "Roblox_Studio": {
        "command": "cmd.exe",
        "args": ["/c", "%LOCALAPPDATA%\\Roblox\\mcp.bat"]
      }
    }
  }
  ```

  On macOS:

  ```json
  {
    "mcpServers": {
      "Roblox_Studio": {
        "command": "/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP"
      }
    }
  }
  ```

- **Claude Code** on Windows, then start a new session:

  ```powershell
  claude mcp add -s user Roblox_Studio -- cmd.exe /c 'cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat'
  ```

- **CLI clients** use the same command: Windows `cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat`, macOS `/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP`.

Useful things to ask the assistant once it is connected (examples):

- *"Open KnockoutBR.rbxlx in Studio, start a play test, read the Output for errors, and stop it."*
- *"Use `execute_luau` to tell me how many Power Orbs are in `workspace.KnockoutBR.Orbs`."*
- *"Read `ServerScriptService.KnockoutBR.Abilities` and explain Ground Slam."*

Safety notes from Roblox: an MCP client can read and change **any place you can open** in Studio, not only the one on screen, so only connect clients you trust. If tools do not appear, restart both Studio and the client and check the command/path.

---

## 6. Tuning guide (all in `Config.luau`)

| Want to change | Edit this in `Config` |
| --- | --- |
| SHOVE knockback (the main feel knob) | `Shove.Knockback` (68) and `Shove.Upward` (32). Try 55–90 and 24–45. |
| How long a push lasts / the stun | `Shove.HoldTime` (0.16 s), `Shove.StunTime` (0.35 s) |
| SHOVE reach and forgiveness | `Shove.Range` (11), `Shove.ConeDegrees` (70), `Shove.TargetRadius` (2.5), `Shove.MaxTargets` (3) |
| SHOVE cooldown | `Shove.Cooldown` (2.5 s). Bot cooldowns: `Bot.ShoveCooldownMin/Max`. |
| How many orbs and where | `Orbs.SpotsPerRing` = `{ [1] = 2, [2] = 4, [3] = 4 }` → 10 orbs. Keep the total between 8 and 12. |
| Orb respawn time | `Orbs.RespawnTime` (6 s) |
| Orb pickup reach / look | `Orbs.PickupRadius` (4), `Orbs.PickupHeight` (9), `Orbs.OrbHeight`, `Orbs.OrbSize`, `Orbs.LightBrightness`, `Orbs.LightRange`, `Orbs.EmblemSize` (42 px max emblem, scaled down on phones and at distance), `Orbs.EmblemOffsetY` (2.4 studs above the orb in world space), `Orbs.EmblemMaxDistance` (120 studs). Each orb is coloured by its ability (`Abilities.<Ability>.Color`). |
| Orb logo images | `Orbs.EmblemImages` (`DashStrike`, `GroundSlam`, `TornadoPush`, `MagnetPull`): all four uploaded IDs are wired (matching `assets/orbs/dash.png`, `slam.png`, `tornado.png`, and `magnetpull.png`). Empty strings fall back to the drawn glyphs. |
| Which ability each orb holds | `Orbs.AbilityCycle` = `{ "DashStrike", "GroundSlam", "TornadoPush", "MagnetPull" }`, in pedestal order and cycling over the 10 pedestals |
| Do bots go for orbs? | `Orbs.BotSeekChance` (0.4; set 0 to switch off) |
| **Dash Strike** | `Abilities.DashStrike`: `AimRange` (24, bots only), `Distance` (20), `Duration` (0.25 s = 80 studs/s), `HitGrace` (0.15 s), `EdgeMargin` (5 studs inside the floor's current edge, also after rings fell), `WarnedMargin` (1.5 studs before a red ring), `EdgeBrake` (0.2 s standstill after a dash the edge cut short), `HitRadius` (4), `Knockback` (62), `Upward` (28), `StunTime` (0.38). One-time use, no cooldown |
| **Ground Slam** | `Abilities.GroundSlam`: `Radius` (15), `Knockback` (80), `Upward` (42), `JumpSpeed` (70), `RiseTime` (0.2 s), `SlamSpeed` (68), `FallTime` (0.09 s), `StunTime` (0.45). One-time use, no cooldown |
| **Tornado Push** | `Abilities.TornadoPush`: `AimRange` (30), `HalfWidth` (8), `Distance` (46), `Speed` (36), `Knockback` (62), `Upward` (24), `StunTime` (0.4). One-time use, no cooldown |
| **Shockwave Push** (`MagnetPull`) | `Abilities.MagnetPull`: `DisplayName` (`SHOCKWAVE PUSH`), `ShortName` (`PUSH`), `Radius` (20), `VerticalRange` (10), `TargetRadius` (2.5), `Knockback` (66), `Upward` (30), `StunTime` (0.4), `BotRange` (18). Internal ID and emblem `79513636383397` kept. One-time use, no cooldown |
| Ability button name / emblem / colour / sound | `Abilities.<Ability>.ShortName`, `.Glyph`, `.Color`, `.Sound`, `.DisplayName` |
| When bots try an ability | `Abilities.<Ability>.BotRange` |
| Crumbles per round | `Crumble.Interval` (9.5 s, keep 8–11), `Crumble.WarningTime` (2.5 s) |
| Premium perks | `BattlePass.PremiumPerks.CoinMultiplier` (1.25), `BattlePass.PremiumPerks.XpMultiplier` (1.2) |
| Arena size | `Arena.CoreRadius`, `Arena.RingCount`, `Arena.TileDepth` — keep `CoreRadius + RingCount * TileDepth == TotalRadius` (the game checks this on start) |
| Fighter count | `Round.Fighters` (12) |
| Coins per elimination / round win / orb | `Coins.Elimination` (2), `Coins.RoundWin` (10), `Coins.OrbPickup` (1; Premium owners get 2 because the +25% orb perk pays a minimum +1) |
| Coin save throttle / DataStore name | `Coins.SaveMinInterval` (6 s between round-end saves), `Coins.DataStoreName` (`"KnockoutBR_Coins_v1"`; change it to start everyone from zero). The default save record `DEFAULT_SAVE = { coins = 0 }` is at the top of `Economy.luau`. |
| Quests active at once | `Quests.ActiveCount` (3). Keep it at or below the number of quests in the pool. |
| Quest pool and rewards | `Quests.Pool` — `Knockouts3` (knock out 3 → 30), `Knockouts6` (6 → 60), `Wins1` (win 1 round → 40), `Wins2` (win 2 rounds → 90), `Orbs5` (grab 5 orbs → 20), `Orbs10` (10 → 45). Add or edit entries freely; `label` is the HUD text and `kind` must be `Eliminations`, `RoundWins` or `OrbPickups`. |
| Countdown / podium length | `Round.IntermissionTime` (3), `Round.PodiumTime` (3) |
| Credit window | `Round.KillCreditWindow` (5 s) |
| Bot difficulty | `Bot.AggroRange`, `Bot.ReactionMin/Max`, `Bot.FirstReactionMin/Max`, `Bot.WalkSpeedMin/Max`, `Bot.RetreatRatio` |
| Bot names / colours | `Bot.Names`, `Bot.SkinTones`, `Bot.ShirtColors`, `Bot.PantsColors` |
| Ring colours, warning red, void colour | `Arena.RingColors`, `Arena.WarningColor`, `Arena.VoidColor` |
| Sounds | `Sounds.<Cue>.id / volume / pitch` (see note below) |

How the numbers fit together, so rounds stay about 80–95 seconds:

- 8 tile rings + the centre core = 9 drops × 9.5 s = **85.5 s** until the whole arena is gone.
- Ring geometry: ring 1 starts at radius 16, each ring is 12 studs deep, ring 8 ends at radius 112 → **224 studs edge to edge** (14 s to cross at walk speed 16).
- Orbs live on rings 1–3 (radius 22–46 studs). Ring 3 falls at drop 6 (about 57 s), ring 2 at drop 7, so orbs are around for most of the round.
- `Round.MaxDuration` (95 s) is only a safety net: at that time everything left drops at once.

---

## 7. How it works (short tour for beginners)

**Server (`ServerScriptService.KnockoutBR`)**

- `Main` — turns off Roblox auto-spawn (`Players.CharacterAutoLoads = false`), sets the look, makes the Remotes folder (`RequestShove`, `RequestAbility`, `RoundState`, `GameFx`, `PassAction`, `PassState`, `ShopAction`, `ShopState`), then calls `Arena.init()` and `RoundManager.init/start`.
- `Arena` — builds ~550 separate tile parts in 12 rings plus a solid core, a glowing void and floating rocks. `startCrumble()` warns the outer ring, then drops it. `getSafeRadius()` tells the bots how far from the centre is still safe. `getRingTileCenters(ring)` gives `OrbService` the spots for its pedestals. `reset()` rebuilds the floor; `showPodium()` puts up the winner's podium.
- `ShoveService` — the basic SHOVE plus the shared knockback toolbox:
  - `launch(target, velocity, holdTime, stunTime)` puts a `LinearVelocity` on the victim's `HumanoidRootPart` for a split second, then lets physics take over. `Humanoid.PlatformStand` stays on during the flight and stun, so the victim cannot steer. Every push in the game goes through this one function.
  - `push(target, direction, power, upward, stunTime)` is `launch` along a flat direction. The upward part is never negative, so no push can drive anyone down into the floor.
  - `findTargets(...)` is the forward-cone hit test (used by SHOVE). `credit(...)` records the last hitter for the 5-second ring-out credit. `cancel(fighter)` stops a launch and gives control back (ring-out, podium).
  - `tryShove(attacker, fighters)` checks the fighter is alive, not stunned and off cooldown, then hits up to 3 fighters in the cone. Cool-downs are kept on the server.
- `Abilities` — the four orb abilities. `Abilities.use(fighter, fighters)` checks the fighter, the round and the stun state, picks the nearest rival in range, then runs one of:
  - **Dash Strike** — a snappy flat `launch` the way the player faces (the HUD sends its facing, bots aim at a rival) at `Distance / Duration` (20 studs in 0.25 s, no lift), with a loop that knocks aside anyone passed (once per dash), leaves a short streak and is cut short at `Arena.getFloorRadius() - EdgeMargin` so it cannot go off the edge, even after rings fell. `DashGuard` (LocalScript) holds the same line on the player's own device, because the server sees positions late. The dasher stays on their feet.
  - **Ground Slam** — a short upward `launch`, then a short, gentle downward `launch` (gravity finishes the fall, so the feet cannot clip the floor). When the feet are back at floor height it draws the shockwave ring and pushes everyone inside `Radius` outward.
  - **Tornado Push** — two see-through wall parts move forward 46 studs at 36 studs/s. Any fighter inside the wall is pushed along with it (once per wall).
  - **Shockwave Push** (`MagnetPull`) — gathers every rival within `Radius` (20 studs + `TargetRadius`), plays two expanding floor rings and a waist-height shockwave blast, flashes a radial streak to each hit rival, and shoves all of them radially away from the caster. Returns `noTarget` (keeping the charge) if nobody is in range.
  - On success the charge is spent (`fighter.ability = nil`): every ability is one-time use, and the HUD removes the button. If no rival is in range the ability returns `noTarget`, keeps the charge, and the HUD shows `NO TARGET IN RANGE`. `Abilities.give(fighter, abilityId)` gives the ability held by the orb that was touched.
- `OrbService` — builds a pedestal and a glowing, bobbing orb on tile centres of rings 1–3. Each pedestal's ability comes from `Orbs.AbilityCycle`; the orb takes that ability's colour and carries a drawn emblem badge (a `BillboardGui` tile with white bars), and the pedestal is tinted to match. While the round is active a Heartbeat loop checks every fighter (players and bots) against every active orb, hides a grabbed orb for `RespawnTime` seconds, and calls back to the round manager. `onRingDrop` lets pedestals on a crumbled ring fall too. `getSeekPoint` gives bots the nearest safe orb.
- `BotService` — builds each bot from a random `HumanoidDescription`, gives it a random name, and runs its AI 10 times a second: chase and shove the nearest rival; use a held ability when a rival is inside that ability's `BotRange`; walk between safe spots inside `safeRadius × 0.6` (sometimes toward a free orb); retreat to the centre past `safeRadius × 0.8`; never chase onto a doomed ring.
- `Economy` — coins and quests for real players only. `addCoins` and `addProgress` are called from the same three server events: ring-out credit (`eliminate`), orb pickup (`onOrbPickup`) and round win (`finishRound`). It sends `Coins` and `QuestComplete` messages to that one player. On join it loads the saved total with `GetAsync`, then adds it to anything already earned; at round end it saves every player (throttled by `Coins.SaveMinInterval`); on leaving it saves once more, waiting briefly for a load that is still running so a fresh save cannot overwrite saved coins with zero. Every DataStore call is in `pcall`: with API access off the game runs on session coins, and a failed save never changes the in-memory total. `resetRound()` sets "coins this round" back to 0; quest progress carries over between rounds.
- `BattlePass` — pass XP, claims, Premium ownership, the cosmetic effects (section 10) and which pose a character should hold (the `Pose` attribute; `PoseClient` draws it).
- Legend Pose cape (`Cape = true` in `Config.Poses`): `PoseClient` places loose anchored, non-colliding strips behind the torso every frame on each client. Nothing is joined to the character, so it cannot affect movement or the rig.
- `CosmeticFx` — draws each trail and ring-out on every client from the `GameFx` event (`kind = "Cosmetic"`); one builder per item Id, everything removed within about 2 seconds.
- `ShopService` — coin buy, equip and unequip, checked on the server, plus the Robux prompt requests (section 9).
- `RobuxService` — GamePass bundle ownership on join plus `PromptGamePassPurchaseFinished`, and Developer Product receipts through `ProcessReceipt` with `Economy.grantPurchase` (section 13).
- `RoundManager` — one loop runs `Waiting → Intermission → Active → Podium → back to Intermission`. It spawns real players, fills empty slots with bots, runs the ring-out check, handles credit, the podium, and sends HUD state 5 times a second (including the real SHOVE and ability cool-downs, the coin totals and the active quests). Phase changes run through a small `safeCall` wrapper so an unexpected error is logged instead of freezing the round loop.

**Client (`StarterPlayerScripts.KnockoutBR`)**

- `HUD` — builds the whole ScreenGui in code: top bar (alive/timer/round), a coin pill under it (`COINS <total>` and `+<n> THIS ROUND`), a quest panel on the left with one line per active quest (`KNOCK OUTS 1/3`), a small `+N` popup that floats up beside the coin pill, big round SHOVE button with a dark cooldown fill and countdown number, a second round button above it for the held ability (hidden until you grab an orb; shows the ability's short name and colour), a centre banner (3-2-1, SHOVE!, winner), a "FLOOR CRUMBLING!" warning, toasts (hits, knockouts, "GOT GROUND SLAM!", "QUEST DONE! +30 COINS"), and a spectator camera that follows the fight while you are out. Cooldowns start on the tap for instant feedback, then snap to the server's value, so a rejected tap (for example Shockwave Push with nobody in range) does not leave the button stuck.
- `ClientFx` — screen shake (applied after Roblox's camera step, fading out fast) and local 2D sounds (`SoundService:PlayLocalSound`), so hits are loud on a phone speaker.

**Design choices worth knowing**

- **One extra button, not a replacement.** Picking up an orb keeps your SHOVE and adds the ability. That keeps every pickup a clear upgrade or swap alongside your basic SHOVE.
- **No jumping.** Jumping is disabled for fighters, which also hides the mobile jump button, so the right thumb belongs to the action buttons, and nobody can jump-spam out of knockback.
- **Joining late.** Roblox servers start as soon as they are created. With zero players the game sits in `Waiting`; the first player joining starts the 3-second countdown right away. A player who joins while a round is already being set up or played watches as a spectator and takes a bot's slot in the next round.
- **Sounds** are public Creator Store assets from Roblox's licensed libraries (Pro Sound Effects, APMOfficial) plus a public UI click, played through `Config.Sounds`. If a sound ever goes quiet, paste another `rbxassetid://` ID there; the game runs without sound if an ID fails. The ability cues have not been listened to yet (no Studio here) — swap them freely to taste.

---

## 8. Coins and quests

**Coins (real players only — bots never earn or keep coins)**

| Event (server side) | Coins | Quest kind it moves | Config key |
| --- | --- | --- | --- |
| Your hit causes a ring-out (within `Round.KillCreditWindow`) | 2 | `Eliminations` | `Coins.Elimination` |
| You win the round (last one standing) | 10 | `RoundWins` | `Coins.RoundWin` |
| You grab a Power Orb | 1 | `OrbPickups` | `Coins.OrbPickup` |
| You finish a quest | its `reward` | – | `Quests.Pool[i].reward` |

- The HUD shows `COINS <session total>` and `+<n> THIS ROUND` in a small pill under the top bar. Every gain plays the `Coin` sound, and a short `+N` popup floats up beside the pill.
- Coins are spent in the coin shop (section 9). Battle Pass tiers pay coins too.

**Quests**

- Each real player has `Quests.ActiveCount` (3) active quests, picked at random from `Quests.Pool` (6 entries) when they join.
- Progress moves only on the server, from the same three events as coins. The client never reports progress or coins.
- The HUD shows one line per active quest on the left: `KNOCK OUTS 1/3`, `ROUND WINS 0/1`, `ORB GRABS 2/5`.
- When a quest reaches its goal, its reward is paid as coins, a toast shows `QUEST DONE! +30 COINS`, the `QuestDone` sound plays, and the quest is replaced by a new one from the pool (never one that is already active, as long as the pool has a free entry).
- Quest progress and the coin total carry across rounds in one session; they do not reset between rounds. `+<n> THIS ROUND` resets to 0 when the next round is built (`enterIntermission`). A new session starts with new random quests at 0 progress.

**Saving (DataStoreService)**

- One DataStore, `Coins.DataStoreName` (`KnockoutBR_Coins_v1`), one key per player: `u_<UserId>`, value = one table per player: `{ coins, passXp, passClaimed, passPremium, passEquipped, shopOwned, receipts, bundleGrants }`. `receipts` is the list of paid Developer Product purchase IDs and `bundleGrants` is the list of bundle Ids whose one-time coin bonus was already paid. Missing fields become 0 / false / empty. A plain number from an older build is still read as the coin total.
- Default save record: `DEFAULT_SAVE` (all zero / empty) in `Economy.luau`. It is used when the DataStore has no entry for a player (new player), when a load fails, and when API access is off in Studio. The game runs normally on it.
- Load: on join `GetAsync` runs inside `pcall` up to 3 times, with a 1 s then 2 s wait between tries. The per-player `loaded` flag becomes true only after a `GetAsync` call actually succeeded (a missing key is a success: a brand new player gets a fresh record). If all 3 tries fail the player is marked not loaded: the record is never saved or overwritten on leave, by the auto-save loop or in `BindToClose`, the player cannot spend or earn coins, quests, pass XP, shop items or receipts, and after a short plain notice the player is kicked with `Could not load your data, please rejoin.`
- Save: at round end (all players, throttled to one write per player per `Coins.SaveMinInterval` = 6 s), on `PlayerRemoving` (final, not throttled; waits up to 5 s for a load that is still running so it cannot overwrite saved coins with 0), and on server shutdown through `game:BindToClose` (every online player, not throttled, with a short wait of up to 12 s so the writes can finish). A write is skipped when nothing changed. Shop and pass actions also save about 2 s later.
- Every DataStore call (`GetAsync` and `SetAsync`; there is no `UpdateAsync`) is inside `pcall`. With API access off (the Studio default) the calls fail quietly: no error screens, and the game runs on the session total. A failed save never changes the in-memory total; the next save tries again.
- Quest progress is not saved. Bots have no data.

---

## 9. Shop

The **SHOP** button opens the Shop panel in the Roblox dark tab style, with six tabs: **Cosmetics** (the coin shop below), **Equip** (everything you own), **Bundles** (Robux GamePass bundles), **Pass** (the Season 1 track, sharing its state with the **PASS** button panel, so a claim in one shows in the other), **Buy Coins** (Robux Developer Product coin packs) and **Actions** (Robux Chaos Actions, section 14, with Boosts, section 15, and Gifts, section 16, below them). The coin balance pill stays in the header on every tab. Each tab has a small "How to get" line at the top (coins from matches and quests, Robux for bundles and coin packs) and scrolls inside its own list, never the whole HUD. Items and prices are in `Config.Shop.Items`; the server module is `ShopService.luau`.

**Item logos:** `assets/logos/` holds Kitler's real item logos as PNG files named by item Id. The uploaded asset IDs are in `Config.ItemIcons`; an item listed there shows its logo in the Shop, the Equip tab and the Battle Pass. To add one, upload the PNG as an **Image** in Studio's Asset Manager and add `itemId = "rbxassetid://..."` to that table. Use the **Image** ID, not the Decal ID the Creator Hub shows (a Decal ID renders blank); the Decal IDs are in the comments beside each entry. Items without an entry keep their code-drawn tile. All 22 cosmetics have a logo wired.

| Item | Kind | Coins |
| --- | --- | --- |
| Brawler | Title | 50 |
| Hero Stance | Pose (idle stance and podium) | 60 |
| Victory Flex | Pose (podium) | 80 |
| Champion Cheer | Pose (podium) | 100 |
| Winner's Bow | Pose (podium) | 120 |
| Gilded Legend | Title (rare top shelf) | 1500 |
| Lava Shove Trail | Shove trail (rare top shelf) | 3000 |
| Royal Eclipse Ring-Out | Ring-out effect (rare top shelf) | 6000 |
| Legend Pose | Pose, podium (rare top shelf) | 6000 |

**Battle Pass items are never sold in the coin shop.** Do not add an Id from `Config.BattlePass.Tiers` to `Config.Shop.Items`. Ring King, Gold Burst Trail, Crimson Blast Trail, Emerald Dash Trail, Starburst Ring-Out and Ice Shatter Ring-Out used to be sold here; anyone who bought one keeps it. Nothing in the coin shop appears in the Battle Pass. Match pay is small (2 / 10 / 1) so a round pays about 12–20 coins; quest rewards and Battle Pass coin rewards are unchanged.

- Tapping an item you cannot afford shows "Need 594 more" for a moment; a locked Battle Pass tier shows "Need 354 more XP".
- The server checks the price and ownership, takes the coins, equips the item and saves.
- The **Equip** tab lists everything you own from the shop, the Battle Pass and Robux bundles, grouped by kind. One item per kind can be equipped; **Unequip** clears it. The list rebuilds only when something you own or wear changes, so a coin or XP update never swallows a tap.
- What each kind does: **Title** shows on the HUD and above your head (on a phone your own floating title is hidden from you only, because it sits behind the top bar; everyone else sees it), **Shove trail** bursts in front of you on SHOVE, **Dash trail** bursts when you use Dash Strike, **Ring-out effect** fires at the rival who just fell, on the player who knocked them out, **Pose** sets your idle stance on the pads between rounds and plays on the podium after a win.
- Items without a logo have their own code-drawn tile: the colour and the white glyph are in `HUD.client.luau` (`UI.TileColors`), one entry per item Id.

---

## 10. Battle Pass - Season 1: SHOVE OFF!

The **PASS** button and the shop's **Pass** tab show the same vertical list: one row per tier, Premium card on the left and Free card on the right. Every list uses one up/down `ScrollingFrame` (`styleVerticalScroll` in `HUD.client.luau`); never nest a second one inside it, because the outer list takes the mouse wheel. Everything is in `Config.BattlePass`; the server module is `BattlePass.luau`.

| Tier | Total XP | Free | Premium |
| --- | --- | --- | --- |
| 1 | 100 | 25 Coins | Neon Cyan Shove Blast Trail |
| 2 | 250 | Title: Rookie | 100 Coins, Electric Spark Dash Trail |
| 3 | 450 | 30 Coins | Confetti Pop (ring-out) |
| 4 | 700 | 40 Coins | 150 Coins, Ice Shatter Ring-Out |
| 5 | 1000 | 50 Coins | Lightning Strike (ring-out) |
| 6 | 1350 | 50 Coins | Emerald Dash Trail |
| 7 | 1750 | 50 Coins | 200 Coins, Title: Unstoppable |
| 8 | 2200 | 60 Coins | Crimson Blast Trail (shove) |
| 9 | 2700 | 75 Coins | Starburst Ring-Out |
| 10 | 3300 | Gold Burst Trail (shove) | Title: Ring King, Black Hole Ring-Out |

- **XP (server only):** 20 per knockout, 100 per round win, 40 per finished quest.
- **Claiming:** the server checks that the tier is reached and, for Premium, that you own the pass. Each reward can be claimed once. The newest cosmetic is equipped right away.
- **Already owned rewards:** some players own a pass item before they claim its tier (an old shop purchase or a Robux bundle). The claim then pays fixed coins from `Config.BattlePass.DuplicateCoins`, once: Gold Burst 80, Emerald Dash 90, Crimson Blast 100, Starburst 110, Ring King 120, Ice Shatter 130. Other pass items are simply equipped, with no coins.
- **Premium:** `PremiumGamePassId = 2136138874`, `PremiumPriceRobux = 249`. The price in `Config` is only the label; the real price is set in the Roblox Creator Hub, so change both together. The server checks `UserOwnsGamePassAsync` on join and `PromptGamePassPurchaseFinished` after a purchase. Premium owners also get the permanent perks in `Config.BattlePass.PremiumPerks` (+25% coins from knockouts, round wins, orbs and quests, rounded with `math.round`; +20% pass XP from every source), applied on the server inside `Economy.addCoins` and `BattlePass.addXp`. The Battle Pass Rewards tab shows a small "PREMIUM PERKS: +25% COINS • +20% XP" strip above the tier track.
- Skipping one tier for Robux is a Boost (section 15).
- In Studio, `BattlePass.setStudioPremium(player, true/false)` fakes ownership for tests. It does nothing on live servers.

---

## 11. Troubleshooting

| Problem | Fix |
| --- | --- |
| Nothing happens on Play, Output is empty | Make sure `Main` is a **Script** (not a LocalScript/ModuleScript) inside `ServerScriptService.KnockoutBR`, and that the folder is named `KnockoutBR`. |
| `Infinite yield possible on 'ReplicatedStorage:WaitForChild("KnockoutBR")'` | `Config` is not in `ReplicatedStorage.KnockoutBR.Shared` with that exact name. |
| `RequestAbility is not a valid member of Folder "Remotes"` | An old client script is still cached. Stop the play test and start it again; in Studio use **Plugins → Rojo → Disconnect / Connect** if you sync. |
| No orbs appear | They are placed on rings 1–3. Check `Config.Orbs.SpotsPerRing` and that the Output has no `[SHOVE OFF!]` warning. The `Orbs` folder is in `Workspace.KnockoutBR`. |
| Coins do not save between sessions | DataStores need API access. In Studio: **Game Settings → Security → Allow Studio to access API services**; in a published game, the experience must allow DataStores. Until then coins last for the session only. The game does not break; Output may show a Roblox DataStore error from the blocked call. |
| A new quest list every time I rejoin | Quests are kept in memory on purpose: each session starts with new random quests at 0 progress. Coins, pass and shop data are saved. |
| A quest line shows a strange label or the same quest twice | Check `Config.Quests.Pool` (each entry needs `id`, `kind`, `label`, `goal`, `reward`) and keep `Quests.ActiveCount` at or below the pool size. `kind` must be `Eliminations`, `RoundWins` or `OrbPickups`. |
| Orbs appear but cannot be grabbed | Pickup only runs while the round is **Active**. Walk through the floating orb (pickup radius 4 studs). |
| A player lands on a Baseplate instead of the arena | Delete `Baseplate` from Workspace, or let `Main` do it (it removes children named exactly `Baseplate` and `SpawnLocation`). |
| Bots stand still / slide with no animation | Roblox could not build a bot rig from `HumanoidDescription` (Output shows a `[SHOVE OFF!]` warning). The code then copies the first player's character instead. Animation IDs are in `Config.Bot.AnimationIdle/AnimationRun`. |
| Players fall through at spawn, or the game errors on start about the arena | You edited `Config.Arena`: keep `CoreRadius + RingCount * TileDepth == TotalRadius`, and keep `SpawnRingRadius` smaller than `CoreRadius`. |
| The default jump button still shows on a phone | Jumping is disabled with `SetStateEnabled(Jumping, false)`. If a device still shows the button, ignore it; SHOVE sits in the bottom-right corner and the ability button above it. |
| GitHub Actions did not rebuild `KnockoutBR.rbxlx` | Actions may be switched off for the repo. Open the **Actions** tab and enable workflows, or run `rojo build -o KnockoutBR.rbxlx` on a PC and commit the file. |

---

## 12. Latest test results (1 January 2027, Roblox Studio)

| Test | Result |
| --- | --- |
| `selene src` (`selene.toml`, `std = "roblox"`) | 0 errors, 0 warnings (re-run after the 1 January code changes) |
| `rojo build` | Builds `KnockoutBR.rbxlx` |
| All 24 Battle Pass rewards | Claimed once each through the real remote; claiming again gives nothing; tier 10 is refused at 3299 XP |
| Player without Premium (faked in Studio) | Free row only: 380 coins, 2 cosmetics; Premium claims refused |
| Player with Premium | Every Premium reward claimed; coin total correct |
| All 13 pass cosmetics | Appear in the Equip tab, equip, and show their title tag or coloured burst |
| DataStore | Coins, XP, claims, shop items and equipped cosmetics came back after Stop and Play |
| Premium pass | Roblox reports `Season 1 Premium Pass`, 249 Robux, for sale; the Buy button opens Roblox's own prompt |
| Premium purchase | Bought through the Studio test client/server by Kitler: worked. Studio test purchases do not charge Robux |
| Full round | Round 1 ran to the podium, reset, and round 2 started with 12 fighters; no game errors or warnings in Output |
| Phone view 705×338 and desktop 1365×768 | All 5 Shop tabs and the Battle Pass fit, no cut text, lists scroll inside their own box, one panel open at a time |
| Claims in both places | A claim in Shop → Pass shows in the PASS panel, and the other way round |
| Starter Bundle test purchase (Studio test player) | Prompt showed Starter Bundle, 199 Robux; paid 250 coins once and unlocked 3 items; asking for it again and rejoining paid nothing more |
| Owner of all 3 bundles joins | 2350 coins once; still 2350 after rejoining |
| Coin pack test purchases (Studio) | Prompts showed 300 / 800 / 2000 coins at 49 / 99 / 199 Robux; test purchases paid 300, 800 and 2000 coins once each; still 3100 coins and 3 receipts after rejoining |
| 8-ring arena | 12 spawns and 10 orbs in place; rings drop every 9.5 s from the outside in. Natural rounds with 11 bots and an idle player ended after 38-46 s, because the bots knock each other out before the floor runs out. With two fighters held on the core to the end, the core dropped at 85.6 s and the podium came at 86.7 s |
| Premium perks (owner / free) | Knockout 3 / 2, round win 13 / 10, orb 2 / 1, quests 38 / 30, 50 / 40, 25 / 20, 75 / 60; pass XP 24 / 20, 120 / 100, 48 / 40 |
| List scrolling | Studio Play on desktop and a simulated 705x338 touch phone: Shop Pass tab and PASS panel reach Tier 10 by mouse wheel, scroll bar drag and touch drag, and Claim works there; Cosmetics and Equip scroll on both; Bundles and Buy Coins fit on desktop and scroll on the phone; zero console errors |
| Perks strip | Fits at 705x338 and on desktop; the tier track scrolls inside its own box |
| Black Hole logo | Shows on its tile in the Equip tab, Shop → Pass and the PASS panel |
| Rare shelf | All 4 items bought for 5500 coins (the prices at the time; now 16500), equipped, and showed their tile, tag, burst colour or pose |
| Poses on R15 and R6 | All 5 idle and 5 podium poses match their cards on a real R15 win; the same 10 poses checked on R6 display rigs (not with a live R6 player) |
| Every cosmetic, one at a time | Studio Play on an isolated QA DataStore: 5 titles (match, podium, lobby), 4 shove trails, 2 dash trails, 6 ring-outs on real knockouts, 5 poses on real wins; equipped choices survived a rejoin and equips of unowned items were refused |
| No pass items in the coin shop | Studio Play on isolated QA saves: 9 items, none from the pass; direct buy requests for the 6 removed items refused; all 6 still equip when owned; claiming their tiers paid 80 / 90 / 100 / 110 / 120 / 130 once, and 0 on a second claim or after a rejoin |
| Pre-publish check | Studio Play on fresh QA saves. Phone 705x338 by tap and swipe: all 5 Shop tabs, both PASS tabs, equip and unequip, Daily, SHOVE, ability button, death lobby and spectate. Desktop: the same tabs, plus one full round at real speed: 12 of 12 spawned, a ring fell every 9.5 s, podium with cape, 3-2-1, next round 12 of 12, no errors or warnings. 9 shop items with no pass items, 22 of 22 icons, already-owned tier rewards paid 80 / 90 / 100 / 110 / 120 / 130 once, Dash Strike moved about 10 studs with no rival alive |
| Chaos Actions | Studio Play on fresh QA saves with fake receipts: all 5 fire with their effect and banner, a repeat buy fires again, a repeated receipt never does, podium and intermission buys are held (also through a rejoin) and fire next round. Actions tab checked at desktop and 705x338 with the 5 real prices. Each button opens the Roblox prompt for its own product ID, and a free Studio test purchase through the quick REVIVE button put the player back in the round. A purchase with real Robux and matches with several real players were not tested |
| Lobby boards and revive shield | Studio Play on a QA save, desktop and 705x338: both boards list the same players, a knockout raised the count on both during the round, and walking onto the pad still starts spectate. Free Studio test purchase: shield on behind the purchase window and for 2.1 s after closing it; 2 s with no window; about 10 s if the window is never closed |
| Boosts | Studio Play on fresh QA saves with fake receipts: each of the 4 works once per receipt, again on a repeat buy, and never twice for the same receipt. Tier skip: 320 → 520 → 770 XP (one tier each, claims unchanged). Streak saver: lost day 4 came back as day 5 today. Reroll: 3 different quests, repeatable progress kept, kept after a rejoin. 2x coins: two boosts still pay 2x, one real boost ended cleanly after 15 minutes (payout returned to normal 13 for 10 orb with Premium, timer and banner cleared). Forced save failure returned `NotProcessedYet` and rolled back all four boosts cleanly (no tier, streak, quest or boost change kept, 0 receipts saved); retrying the same receipts returned `PurchaseGranted` and applied once, and a third call did nothing extra. With placeholder `0` IDs, all four buttons say **Coming soon** (`locked`, text fits at desktop and `663×311` phone panel size) and direct `buyBoost` calls do not open `PromptProductPurchase`. Real purchases, rendered screenshots of the placeholder shop, and several real players were not tested |
| Gifts | Studio Play on fresh QA saves with fake receipts and GamePass IDs zeroed: self-gift blocked; no-target receipt saved as held gift (`Send x1`, duplicate receipt did not double-hold); failed save rolled back gift grant; gifting Premium set `giftedPremium = true` and unlocked `+25%` coins (`10 → 13`), `+20%` XP (`100 → 120`), Tier 1 Premium claim, and `Owned` state; gifting Starter / Deluxe / Ultimate granted all 10 cosmetics and `2350` bonus coins once (duplicate receipt paid `0`); all gift flags, perks, and held gifts survived rejoin. With placeholder `0` IDs, all four buttons say **Coming soon** (`locked`, text fits at desktop and `663×311` phone panel size), direct `buyGift` calls never open `PromptProductPurchase`, and real GamePass owners report `hasIt = true` for all four gifts. Real two-account delivery, buyer/receiver banners on two separate clients, rendered screenshots, and real Robux purchases were not tested |
| VIP Status | Studio Play on a QA save with `VipGamePassId = 0` and Studio-only `setStudioVip`: with VIP off, no `[VIP]` tag, no gold chat, seat blocked (seat stayed in place, zero warnings), `Coming soon` card button (`locked`, text fits at desktop and `663×311` phone panel size), and `buyVip` did not open `PromptGamePassPurchase`. With VIP on, gold `[VIP]` tag (`255, 214, 80`, dark outline `22, 14, 4`) showed alone (`h=22`) and stacked cleanly above logo title (`h=96`, no overlap), `LegacyChatService` set gold `ChatColor`/`NameColor` and `VIP` tag, VIP sat cleanly on `VipSeat_1` (`13.2` studs clear of spectate pad, `35.6+` clear of both boards), card flipped to `Owned` (`fits=true`), and coin payout stayed unchanged (no coin bonus). Rendered screenshots, real GamePass purchases, and multi-player visibility were not tested |
| Skip All Tiers | Studio Play on fresh QA saves with fake receipts and `PremiumGamePassId = 0`: failed save returned `NotProcessedYet` and kept Tier 1 (`100` XP, `0` receipts); retry reached Tier 10 (`3300` XP exact, `prem=false`, `claimed=0`); duplicate receipt did nothing; from Tier 6 (`1350` XP) added only the remaining `1950` XP to reach Tier 10; at Tier 10 `canBuy=false`, prompt was not opened, and button/banner showed `All tiers unlocked` (`locked`, `fits=true` at desktop and `663×311` phone panel size). With placeholder `0` ID, button showed `Coming soon` (`locked`, `fits=true`) and direct `buyBoost` did not open `PromptProductPurchase`. Zero errors or warnings in Output. Rendered screenshots and real Robux purchases were not tested |
| Battle Pass skip UI & locked-tier prompt | Studio Play on fresh QA saves with real screenshots at desktop (`2137×764`) and `705×338` phone (`703×337`): `PassSkipBar` and `ShopPassSkipBar` show `Skip 1 Tier  49 R$` and `Skip All Tiers  399 R$` with no overlap (and `Top tier` / `All tiers unlocked` at Tier 10); Shop → **Actions** → **BOOSTS** keeps both rows cleanly; tapping Locked on Tier 4 opened `SkipTierPrompt` (`"Tier 4 is not unlocked yet. Skip to it for 49 R$?"`), **Not now** closed with nothing charged, **Skip 1 Tier 49 R$** opened prompt `900011` and receipt unlocked exact Tier 1 (`100` XP), real Tier 1 Free claim paid `+25` coins (`2375 → 2400`). With `0` IDs, both skip bars and `SkipTierPrompt` showed `Coming soon` (`locked`) and never called `PromptProductPurchase`. Zero errors or warnings in Output |
| Legend Pose, Royal Eclipse, Brawler title match their cards | Studio Play on a QA save, desktop and 705x338: crossed arms with a gold cape in the match, lobby and on a real podium win, after a respawn and a rejoin; dark sun with gold rim, rays and violet swirl on a real knockout; steel title with an orange edge. R6 arms checked on a display rig |
| Coin pay | +2 per ring-out, +1 per orb, +10 for the win; Robux coins are not counted in "this round" |
| Ability orbs | All four uploaded orb logos (`DashStrike`, `GroundSlam`, `TornadoPush`, `MagnetPull`, resolved from Creator Hub Decal IDs to Image IDs) load cleanly on both the orbs (42 px max above the ball, circular clip with no white corners) and the HUD ability button; zero console errors |
| Cosmic arena look pass | Dark starry sky, soft `ParticleEmitter` nebula/under-glow (no hard edges), 6 swirling neon vortex rings, bobbing crystal islands/near debris/monoliths, light void sparks, 8-ring cyan-to-crimson ramp with neon outer rims and next-drop-ring pulse; 60.1 FPS in Studio desktop view with zero console errors and all gameplay constants unchanged |
| Dead-player lobby | Force-eliminated player landed on the parallel lobby island (`X = 158`, `Y = 0`, 30 studs clear of arena) with clear arena view, working jump (`+7.19` studs) and chat, working `SPECTATE` pad & HUD button toggle (`SPECTATE` ↔ `LOBBY`), safe deliberate-reset respawn back onto the lobby, and clean return to arena start pad on the next round; zero game errors in Output |
| Social pass | Lobby `LEADERBOARD` board verified with empty state and populated fake rows (`YOU` highlighted in gold, posts tucked cleanly below the board); `Podium` countdown showed `"Next round in 2s"` → `"1s"` and started the next round at zero; overhead `PassTitleTag` titles hardened with world-space offset (`MaxDistance = 180`), `onVictory` refresh, and visually verified on two characters side by side; zero console errors |
| Daily retention | Verified in Studio Play against an isolated QA DataStore (real `KnockoutBR_Coins_v1` record untouched): fresh old-format save paid Day 1 (`+25`) and auto-opened `DAILY LOGIN STREAK`; same-day rejoin paid `0` and stayed closed while syncing state; missed day (`today - 2`) reset to Day 1 (`+25`); Day 6 consecutive paid Day 7 (`+200`); post-Day-7 wrapped to Day 1 (`+25`); live Round 2 win paid `+13` (win × 1.25 Premium) + `+50` flat Daily First Win Bonus with popup auto-dismiss; same-day Win #2 paid `+0` First Win Bonus; `lastFirstWinDay` survived rejoin as `CLAIMED TODAY`; zero console errors |
| Pass benefits & daily/repeat quests | Verified in Studio Play against an isolated QA DataStore (real `KnockoutBR_Coins_v1` untouched): Shop → `Pass` benefits card and standalone `PASS` → `Premium` tab both show `+25% COINS`, `+20% BATTLE PASS XP`, dynamic 10-tier Free vs `[PREMIUM]` breakdown, `249 Robux one-time • Rewards stay forever, no time limit`, and `Buy Premium — 249 Robux` cleanly above the fold (also checked at `663×311` phone panel size); 8-quest daily pool verified deterministic per `(userId, utcDay)` and different across players/days; live `PLAY 2 ROUNDS` and `REACH TOP 6` ticked up naturally in Round 1; completing all 3 dailies unlocked `DAILIES DONE • REPEAT` / `KO 3 RIVALS (+15c)`, paid twice across 7 eliminations (`500 → 619 dailies → 638 repeat #1 → 657 repeat #2`, `264 XP`), and clean same-day rejoin preserved all 3 claimed dailies + `repeatClaims=2` + `repeatProgress=1`; zero console errors |
| Safety & save audit | Verified in Studio Play against an isolated QA DataStore (real `KnockoutBR_Coins_v1` untouched): hardened `Economy` (`data.loaded` guards on `getPass`/`getShopOwned`/`addCoinsTo`/`recordWin`/`recordKO`/`onPlayerRemoving`, stamped `lastSavedAt`/`lastSavedStatsSig` only on success, added `scheduleSave` debounce coalescing 3 simultaneous quest completions into 1 write with zero queue warnings) and `RoundManager` (lobby OOB safety net now runs in `Intermission`/`Active`/`Podium`, stale phase/mode guards after `LoadCharacter()`, velocity/`PlatformStand` clear on spawn). Full save/rejoin preserved `coins`, `passXp`, `passClaimed`, `passEquipped`, `shopOwned`, `streakDay`, `wins`, `kos`, `dailyQuests`, `bundleGrants`, `receipts`, overhead `Ring King` title and lobby leaderboard row (`8` Wins / `20` KOs). Mid-round elimination, lobby OOB rescue, lobby reset, spectate toggle and next-round arena spawn all passed. Shop audit verified 15/15 cosmetics (0 missing icons, 0 bad prices), 3 bundles, 3 coin packs, Pass buy button, duplicate bundle/receipt/pass-claim refusals, unaffordable buy refusal (`853` vs `2000`), and live `Gilded Legend` title equip; zero game errors in Output |
| One-time abilities | The button disappears after one use and a second tap does nothing; with nobody near, `NO TARGET IN RANGE` shows and the charge is kept |
| Shockwave Push (internal ID `MagnetPull`) | One tap shoves every rival within 20 studs radially away from the caster at once (66 knockback, 30 upward, 0.4 s stun); nobody is pulled toward the caster; charge is kept if nobody is in range |
| Slam, Tornado | Each hit the nearest rival, also when facing away |
| Dash at the rim | Full floor (edge 112): got no further out than 108. After the outer ring fell (edge 100): stopped at 97.3. Never fell |
| Dash without a target | Studio Play on a QA save: zero rivals alive (standing and running) moves about 10 studs and uses the charge; at the void, on a red ring and on the last floor (core only) it stopped at least 4 studs inside the edge, standing or running with the key held; into a rival 9 to 10 studs ahead it pushed them 38 studs |
| Natural bot round with abilities | 17 abilities used, 11 knock-outs, podium after 41 s, no game errors in Output |
| Data load failure (forced) | 3 attempts, kicked with "Could not load your data, please rejoin.", nothing saved |

Not tested yet:

- The new panels and rewards with 2 or more real players (an earlier 2-player test passed before them).
- Deluxe and Ultimate as a purchase (their join bonus was tested), and any purchase with real Robux.

---

## 13. Robux shop (Bundles and Buy Coins)

The **SHOP** panel has a **Bundles** tab and a **Buy Coins** tab. Every ID is in `Config.Robux`. All 3 bundle GamePasses and all 3 coin pack Developer Products are real and wired. With an ID of `0` the button says **Coming soon** and does nothing. Nothing in this shop is time-limited.

### Creator Hub items

**GamePasses (one-time purchase) — already created and wired in `Config.Robux`:**

| Pass name in Creator Hub | Robux | Config line | Unlocks |
| --- | --- | --- | --- |
| Starter Bundle | 199 | `BundleStarterGamePassId = 2135975296` | Hero Stance pose, Neon Cyan Shove Blast Trail, Confetti Pop ring-out, +250 coins once |
| Deluxe Bundle | 399 | `BundleDeluxeGamePassId = 2135991222` | Victory Flex pose, Gold Burst Trail, Ice Shatter Ring-Out, +600 coins once |
| Ultimate Bundle | 799 | `BundleUltimateGamePassId = 2136300584` | Champion Cheer pose, Crimson Blast Trail, Lightning Strike ring-out, Unstoppable title, +1500 coins once |

**Developer Products (repeatable coin packs) — created and wired in `Config.Robux`:**

| Product name in Creator Hub | Robux | Coins added | Config line |
| --- | --- | --- | --- |
| 300 Coins | 49 | 300 | `CoinPack300ProductId = 3757517068` |
| 800 Coins | 99 | 800 | `CoinPack800ProductId = 3757517825` |
| 2,000 Coins | 199 | 2,000 | `CoinPack2000ProductId = 3757518785` |

`ProcessReceipt` maps each ProductId to its pack, so product 3757517068 grants 300 coins, 3757517825 grants 800 coins and 3757518785 grants 2000 coins.

If you set a different Robux price in the Creator Hub, change the matching `RobuxPrice` in that bundle or coin pack too: it is only the text on the button, the real price comes from Roblox.

### How it works (server, `RobuxService.luau`)

- **Bundles:** the **Bundles** tab shows each of the 3 bundles with its item icons, what it unlocks by item name, the Robux price, and **Owned** once bought. On join each non-zero bundle GamePass ID is checked with `UserOwnsGamePassAsync` (the same way the Premium pass is checked). An owned bundle puts its cosmetic Ids into the player's `shopOwned` list, so they show up in the **Equip** tab and work exactly like bought items. `PromptGamePassPurchaseFinished` unlocks a bundle right after a purchase. The **Bundles** tab shows **Owned** instead of the price.
- **Bundle coin bonus:** each bundle has a `CoinBonus` (250 / 600 / 1500). `Economy.grantBundleBonus` pays it once per player: the granted flag (`bundleGrants[bundleId]` in the player's save record) and the coins are written in one save, so a rejoin or a second `PromptGamePassPurchaseFinished` never pays twice. A player who already owns the pass at join and was never paid gets the bonus on join.
- **Buy Coins:** tapping a pack calls `PromptProductPurchase`. `ProcessReceipt` pays the coins through `Economy.grantPurchase`, which adds the coins and records the `PurchaseId` in the player's DataStore record (`receipts`) and saves ONCE. Only after that save succeeds does the server return `PurchaseGranted`; if the save fails nothing is credited and it returns `NotProcessedYet`, so Roblox retries the receipt later. A receipt that is already recorded pays nothing and is granted again safely, so coins can never be doubled or lost.
- No time-limited boosts, no subscriptions, no premium currency to spend: packs add coins and bundles add permanent cosmetics.

## 14. Chaos Actions (Robux, instant)

The **Actions** tab in the SHOP sells five one-tap effects for Robux. No coins, no inventory: each one fires as soon as it is bought and can be bought again any number of times. When one fires, everyone sees a short banner such as `Player triggered METEOR SHOWER!`.

### Developer Products (created and wired)

These are Kitler's real products from Creator Hub → your game → Monetization → **Developer Products**. Each ID has its own line at the top of `Config.Robux` in `Config.luau`.

| Product name | Robux | Config line | Product ID |
| --- | --- | --- | --- |
| Revive Now | 49 | `ActionReviveProductId` | `3757906154` |
| Nuke Shove | 79 | `ActionNukeShoveProductId` | `3757906853` |
| Meteor Shower | 99 | `ActionMeteorShowerProductId` | `3757907316` |
| Mega Tornado | 59 | `ActionMegaTornadoProductId` | `3757907834` |
| Collapse Outer Ring | 99 | `ActionCollapseRingProductId` | `3757908549` |

If an ID is ever set back to `0`, its button says **Coming soon** and nothing can be bought. `RobuxPrice` in `Config.Robux.Actions` is only the button text; the real price is the one in Creator Hub, so keep them equal.

### What each one does

| Action | Effect |
| --- | --- |
| Revive Now | Puts a knocked-out buyer back into the running round with a 2 second shield. The shield is on at once, and its 2 seconds start when Roblox's purchase window closes (after `MaxWindowWait`, 8 seconds, at the latest). **Bought while alive it is armed**: it fires the moment the buyer is knocked out, and stays saved until then, even into later rounds. A quick **REVIVE** button also shows while spectating. |
| Nuke Shove | One huge blast that throws every rival within 40 studs of the buyer. If nobody is in range it waits and fires when a rival comes near. |
| Meteor Shower | 6 meteors over 4 seconds. A warning ring shows 1.2 s before each hit; the tile breaks at once and anyone there is thrown. Every second meteor lands near a random rival, the others anywhere, never aimed at the buyer. |
| Mega Tornado | A big tornado crosses the arena in 6 seconds, dragging and throwing rivals along its path. It spares the buyer. |
| Collapse Outer Ring | Starts the normal warning and crumble on the outermost ring that is still there. If a ring is already flashing, the next one follows it. The centre never drops. |

Tuning is in `Config.Actions`. Knockouts caused by an action count as the buyer's knockouts.

### How it works

- **No Robux for nothing:** an action bought in the intermission, on the podium or between rounds is **held** and fires at the start of the next round. Held actions are in the player's save (`heldActions`), so they survive leaving and rejoining. If a round ends before an effect did anything, it is held again. One shower or tornado runs at a time; the next one waits its turn.
- **Receipts:** actions use the same `ProcessReceipt` and the same saved `receipts` list as the coin packs. The receipt and the held action are written in one save, and only then does the server answer `PurchaseGranted`, so a repeated receipt never fires twice. If the save fails it answers `NotProcessedYet` and Roblox tries again.
- **Server only:** the client can only ask the server to open the Roblox purchase prompt (`buyAction`). Effects start from a receipt in `ActionService`, for the player who paid, and there is no remote that fires them.
- Dash Strike stops at the arena edge, but not at a hole made by a meteor.

## 15. Boosts (Robux, instant)

Five more repeatable Developer Products, in the **BOOSTS** part of the shop's **Actions** tab. No coins, no inventory.

### Developer Products (created and wired)

These are Kitler's real products from Creator Hub → your game → Monetization → **Developer Products**. Each ID has its own line at the top of `Config.Robux` in `Config.luau`.

| Product name | Robux | Config line | Product ID |
| --- | --- | --- | --- |
| Skip 1 Tier | 49 | `BoostTierSkipProductId` | `3758107788` |
| Skip All Pass Tiers | 399 | `BoostSkipAllTiersProductId` | `3758113622` |
| Streak Saver | 29 | `BoostStreakSaverProductId` | `3758108722` |
| Quest Reroll | 19 | `BoostQuestRerollProductId` | `3758109257` |
| 2x Coins Server Boost | 99 | `BoostDoubleCoinsProductId` | `3758109703` |

If an ID is ever set back to `0`, its button says **Coming soon** and nothing can be bought. `RobuxPrice` in `Config.Robux.Boosts` is only the button text; keep it equal to the Creator Hub price.

### What each one does

| Boost | Effect |
| --- | --- |
| Skip 1 Battle Pass Tier | Adds the XP of the next tier, so exactly one tier is reached and the progress inside the tier stays. Rewards still have to be claimed, each one once. Premium is never given. At tier 10 the button says **Top tier**. Also shown inside both Battle Pass views (`PASS` panel and Shop → **Pass**), and tapping a locked tier opens a confirmation prompt offering Skip 1 Tier or **Not now**. |
| Skip All Tiers | Adds exactly the XP needed to reach tier 10 (all remaining tiers at once). Rewards still have to be claimed, each one once, and claimed rewards are never granted twice. Premium is never given. At tier 10 purchases are blocked and the button says **All tiers unlocked**. Also shown inside both Battle Pass views beside Skip 1 Tier. |
| Streak Saver | For a login streak that was broken by a missed day. The streak goes back to the lost day and today counts as the next one: lost on day 4, today becomes day 5. Day 1 was already paid at the join, so only the difference is added, and today pays exactly what it would have paid without the break. It can be used until 00:00 UTC on the day the player comes back. Otherwise the button says **Not needed**. A finished 7-day week is not a broken streak. |
| Quest Reroll | Replaces the 3 daily quests with 3 others from the pool, at 0 progress, for the same UTC day. Progress on the repeatable quest stays and the daily reset does not move. Works again on every purchase. |
| 2x Coins Server Boost | Everyone in the server earns double coins for 15 minutes, with one banner naming the buyer and a countdown beside the coin pill. A second purchase adds 15 minutes; it never becomes 4x. Doubled: knockouts, round wins, orbs and quests (the same sources as the Premium bonus). Not doubled: login streak, daily first win, pass rewards, bundles and coin packs. The boost belongs to that server and ends if the server closes. |

Length and multiplier of the coin boost are in `Config.Boosts.DoubleCoins`.

### How it works

- **Receipts:** the same `ProcessReceipt` and saved `receipts` list as the coin packs. `Economy.commitBoost` makes the change and records the receipt in one save, and only then does the server answer `PurchaseGranted`. If the save fails, the change is undone and Roblox tries again later.
- **No Robux for nothing:** the server does not open the prompt when a boost cannot do anything. If one is paid anyway, it is kept in the save (`heldActions`): a Streak Saver is used by itself at the next broken streak, a Tier Skip once there is a tier left to reach.
- **Server only:** the client can only ask the server to open the prompt (`buyBoost`).

## 16. Gifting (Robux, instant)

Four repeatable Developer Products, in the **GIFTS** part of the shop's **Actions** tab. Because Roblox does not let scripts grant a GamePass to another account, gifting grants the exact same benefits through saved ownership flags (`giftedPremium`, `giftedBundles`) in the player's DataStore record.

### Developer Products (created and wired)

These are Kitler's real products from Creator Hub → your game → Monetization → **Developer Products**. Each ID has its own line at the top of `Config.Robux` in `Config.luau`.

| Product name | Robux | Config line | Product ID |
| --- | --- | --- | --- |
| Gift Premium Pass | 249 | `GiftPremiumProductId` | `3758110537` |
| Gift Starter Bundle | 199 | `GiftStarterProductId` | `3758110812` |
| Gift Deluxe Bundle | 399 | `GiftDeluxeProductId` | `3758111046` |
| Gift Ultimate Bundle | 799 | `GiftUltimateProductId` | `3758111254` |

If an ID is ever set back to `0`, its button says **Coming soon** and nothing can be bought. `RobuxPrice` in `Config.Robux.Gifts` is only the button text; keep it equal to the Creator Hub price.

### How it works

- **Unified ownership checks:** `Economy.hasPremium(userId)` (also exposed as `BattlePass.HasPremium(userId)`) returns `true` when the player owns the Premium GamePass **or** has `giftedPremium = true`. Every Premium check (coin bonus, XP bonus, reward claims, UI state) reads this helper, and `checkPremium` never clears a gifted flag when `PremiumGamePassId` is `0`. `RobuxService.hasBundle(userId, bundleId)` similarly checks GamePass ownership **or** `giftedBundles[bundleId]`.
- **Player picker:** tapping a gift opens a compact list of other players in the server (buyers cannot gift to themselves). Anyone who already owns it shows **has it** and cannot be picked.
- **Fallback if no target is available:** if the buyer picks nobody, the target leaves before the receipt arrives, or the target already owns it, the gift is **held on the buyer's save** (`heldGifts`) and the receipt returns `PurchaseGranted` immediately so Robux is never eaten or left pending. The buyer's row shows **Send x1** so they can hand it over later for free without paying again.
- **Banners and receipts:** the receiver's gift is saved first (idempotent via `"gift:" .. purchaseId` in their `receipts`), then the buyer's receipt is saved, so one receipt can never grant twice. The receiver sees `PLAYER gifted you the PREMIUM PASS!` (or bundle name) and the buyer sees a confirmation line.

## 17. VIP Status (GamePass)

One permanent cosmetic/social GamePass, shown as a compact **VIP Status** card at the bottom of the shop's **Bundles** tab. **No coin bonus and no XP bonus** (the Premium Pass already gives +25% coins and +20% XP).

### GamePass (created and wired)

This is Kitler's real GamePass from Creator Hub → your game → Monetization → **Passes**. Its ID is on `VipGamePassId` in `Config.Robux` in `Config.luau`.

| Pass name | Robux | Config line | GamePass ID |
| --- | --- | --- | --- |
| VIP Status | 249 | `VipGamePassId` | `2136542855` |

If `VipGamePassId` is ever set back to `0`, all VIP features stay off and the buy button says **Coming soon**. `VipPriceRobux` in `Config.Robux` is only the button label; keep it equal to the real GamePass price set in Creator Hub (`249`).

### What VIP includes

- **Gold `[VIP]` overhead tag:** stacked cleanly inside `PassTitleTag` above any equipped title and badge (or alone if no title is equipped), in gold with a thin dark outline so it reads on bright arena rings.
- **Gold chat text:** applied server-side only via `LegacyChatService` (`ChatColor`, `NameColor`, and `[VIP]` chat tag) after verifying GamePass ownership. Never trusts a client claim.
- **VIP Lounge corner:** elevated dark-marble south-east terrace (`11.4 × 13.6` studs) with a gold-trimmed step, crimson red carpet runner, draped gold ropes on brass stanchions, a double-sided gold `★ VIP LOUNGE ★` entrance arch, two plush velvet sofas + two club armchairs (6 arena-facing VIP-only seats), two round gold-rimmed marble cocktail tables with warm lamps, and an overhead gold chandelier with a warm spotlight. Clear of the spectate pad, single `LeaderboardFront` board, spawn, and steps. Only VIP players can sit; others are popped off with a short notice.
- **Ownership:** checked on the server with `UserOwnsGamePassAsync`, cached per session, and re-checked on rejoin.

---

## 18. Launch Gift Promo (First 100 Players)

Configured in `Config.LaunchPromo` (`Config.luau`) and run by `LaunchPromoService.luau`.

- **Cap & 5-game rule:** the first **100** real players (`UserId > 0`, never bots) who **complete at least 5 matches** (`gamesPlayed`, saved in `KnockoutBR_Coins_v1`) receive the Season 1 Premium Pass for free. Joins with no finished match do not count. Players who already own Premium (GamePass, saved gift, or prior `season1_first100` winners) keep Premium and do **not** use up a spot.
- **Cross-server atomic counter (fresh 0/100 run):** stored in DataStore `KnockoutBR_LaunchPromo_v1` under new key **`season1_play5_first100`** (`{ count, claimed = { [userId] = true } }`), updated with `UpdateAsync` so the 100-player cap is shared across all servers and never exceeded or double-counted. The prior `season1_first100` key is listed read-only in `LegacyKeys` and is never overwritten.
- **Grant path:** reuses `Economy.grantGift(player, "launch_s1_play5_first100", { Kind = "premium", Id = "launch_promo_s1_play5" }, nil)`, writing the exact same saved `passPremium`/`giftedPremium` flags as a gifted Premium Pass. Winners get all Premium rewards plus **+25% coins** and **+20% XP**, and the real GamePass ID (`2136138874`) and purchase flow are untouched.
- **HUD & feedback:** a compact top-right pill displays `Launch gift: X/100 left • G/5 games played` (or `0/100 left • sold out`), and the live gold-trimmed `LaunchGiftBoard` sign on the north side of the dead-player lobby displays `X / 100 CLAIMED` (`Y / 100 LEFT • PLAY 5 GAMES FOR FREE PASS`, or `SOLD OUT` at 0) with tall phone-readable text (synced via `Workspace` attributes and `Arena.updateLaunchGiftBoard`). Winners see an unmissable centered `FREE PREMIUM PASS RECEIVED!` popup once (delivered via both `GameFx` and `LaunchGiftClaimedSpot`), a gold chat system message, and Premium unlocked immediately in the **PASS** panel. Players who already own Premium, rejoin, or finish after 100 never see the popup.
- **Safety:** if the promo DataStore or ownership check fails transiently, gameplay is never blocked and the service retries safely on the periodic refresh loop or next join.
