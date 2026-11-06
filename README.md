# Loot Legends

A cartoony Roblox heist game: sneak in, grab the loot, get out — alone or with your crew.

All the code lives in this folder as `.luau` files. **Rojo** copies it into Roblox Studio live while you work, so you never edit scripts inside Studio.

---

## 1. One-time setup (about 10 minutes)

You need **Roblox Studio** (already installed if you've made a game before) and a terminal. On Windows, use **PowerShell** or **Git Bash**.

### Install Rokit (the tool manager)

Rokit installs the exact tool versions this project uses (listed in `rokit.toml`).

1. Download `rokit-…-windows-x86_64.zip` from https://github.com/rojo-rbx/rokit/releases (latest release).
2. Unzip it and double-click `rokit.exe`, or run `./rokit.exe self-install` in a terminal from that folder.
3. **Close and reopen** your terminal so it can find `rokit`.

### Install the project's tools

In a terminal **inside this project folder**:

```bash
rokit install
```

This installs Rojo, Lune, StyLua, Selene and luau-lsp. If it asks whether to trust a tool, answer yes.

### Install the Rojo plugin into Studio

```bash
rojo plugin install
```

Restart Studio afterwards. You'll see a **Rojo** button in the **Plugins** tab.

---

## 2. Every time you work

1. Start the Rojo server in this folder (leave this terminal open):

   ```bash
   rojo serve
   ```

2. Open Roblox Studio and create a new **Baseplate** place (or open your saved place).
3. Go to **Plugins → Rojo → Connect**. Studio now mirrors the code in `src/`. Save the place file wherever you like (it's ignored by git).
4. Press **Play** (F5). In the **Output** window (View → Output) you should see:
   - `[LootLegends] Server ready`
   - `[LootLegends] Client ready`

Any code change you save in this folder appears in Studio within a second.

> **Tip:** the default Baseplate has a big grey floor at the origin. That's fine — the game builds its own lobby and maps away from it. You can delete the Baseplate part if you like.

### Testing with several players

In Studio: **Test** tab → set the dropdown under **Clients and Servers** to *2 Players* (or more) → **Start**. Studio opens a server window plus one window per player. Close them all with **Cleanup**.

### Make a place file without Studio

```bash
rojo build -o LootLegends.rbxlx
```

Double-click the file to open it in Studio.

---

## 3. Tests and checks (outside Studio)

Pure game logic (payouts, grading, random numbers, daily resets, mini-game anti-cheat) is tested with **Lune**:

```bash
lune run tests/run
```

Run one test file by name:

```bash
lune run tests/run lockpick
```

Print a simulated new player's progression (pacing check, see BALANCE.md):

```bash
lune run scripts/sim_progression
```

Run **everything** — tests, strict type checking, lint and formatting:

```bash
lune run scripts/check
```

If only formatting fails, fix it automatically:

```bash
stylua src tests scripts
```

---

## 4. Where things are

| Folder | What's inside | Ends up in Studio as |
|---|---|---|
| `src/server` | Server scripts. `Services/` hold game systems (heists, guards, loot…) | `ServerScriptService.Server` |
| `src/client` | Player scripts. `Controllers/` handle input, UI, effects | `StarterPlayerScripts.Client` |
| `src/shared/Config` | **All the numbers**: economy, targets, guards, loot, ranks, events, codes, sounds | `ReplicatedStorage.Shared.Config` |
| `src/shared/Layouts` | Map layouts for each target | `ReplicatedStorage.Shared.Layouts` |
| `src/shared/Logic`, `Util`, `Minigames` | Pure logic shared by server, client and tests | `ReplicatedStorage.Shared` |
| `tests` | Lune tests | — |

**Want to tweak the game?** Almost everything is in `src/shared/Config`. Change a number, save, press Play.

### Swapping in real art

Maps are built from colored placeholder blocks. To use a real model instead, put a Model in **ReplicatedStorage → Assets** in Studio, named exactly like the prop (for example `Counter`, `Shelf`, `Locker`, `GetawayVan`). The builder uses your model automatically. Rojo leaves the Assets folder's contents alone, so your models are safe — but **save your place file**, because Assets live only there.

### Adding sounds

Open `src/shared/Config/Sounds.luau` and paste an asset ID (e.g. `"rbxassetid://1234567890"`) into any entry. Empty entries are skipped. See `ASSETS_NEEDED.md` for the list.

---

## 5. Project documents

| File | Purpose |
|---|---|
| `PROGRESS.md` | What's done, the **Try it now** checklist, known issues |
| `DESIGN_NOTES.md` | Decisions, assumptions, open questions |
| `HUMAN_TODO.md` | Things only you can do (publishing, badges, sounds…) |
| `ASSETS_NEEDED.md` | Sounds, icons and models to find or make |
| `BALANCE.md` | Economy tables and pacing |
| `UPDATE_PLAN.md` | Post-launch roadmap |

---

## 6. Saving player progress

Progress (cash, rank, upgrades, gadgets, mastery) saves to a Roblox **DataStore** automatically: every minute, when a player leaves, and when a server shuts down. It is *session-locked*, so a player who hops servers quickly can never have their save overwritten by the old server.

In Studio, saving only works after you **publish the place once** and turn on **Home → Game Settings → Security → Enable Studio Access to API Services**. Without that, the game still runs but shows "Saving is off this session", and progress resets when you stop.

To wipe your own test save, change `STORE_NAME` in `src/server/Services/DataService.luau` (e.g. to `"PlayerData_dev2"`) while testing. Change it back before launch.

## 7. Analytics (after you publish)

The game reports an onboarding funnel, economy events and heist results through Roblox **AnalyticsService**. Once the game is published and has players:

- **Creator Dashboard → your experience → Analytics → Retention** shows D1 / D7 / D30 retention: the share of new players who come back 1, 7 and 30 days after their first visit.
- **Analytics → Funnels → Onboarding** shows how many players reach each step: Joined → HeistStarted → LootGrabbed → Escaped → FirstUpgrade → Day1RewardClaimed → CrewJobSent. A big drop between two steps shows exactly where new players get stuck.
- **Analytics → Economy** shows where cash comes from and goes. **Custom events** (`HeistResult`) show success rate by target and party size.

Data appears with a delay of up to a day, and only for published games (not Studio play tests).

## 8. LiveOps without republishing

Events, daily modifier overrides and codes are scheduled in `src/shared/Config/LiveOps.luau` and `Codes.luau` (times in UTC). That's the schedule that ships with each update.

To change things **without publishing**, write overrides into the DataStore `LiveOps_v1`, key `Overrides`. Every live server reads it at startup and again every 5 minutes.

1. Open the **published** place in Studio (Game Settings → Security → *Enable Studio Access to API Services* must be on).
2. View → **Command Bar**, paste something like this and press Enter:

```lua
game:GetService("DataStoreService"):GetDataStore("LiveOps_v1"):SetAsync("Overrides", {
	-- replaces the Events list: a holiday double-XP weekend
	Events = {
		{ id = "HolidayXP", name = "Holiday 2× XP", starts = "2026-12-24", ends = "2026-12-26T23:59:59Z", xpMultiplier = 2 },
	},
	-- changes only the fields you name (here: weekend cash instead of XP)
	Weekend = { name = "Weekend 2× Cash", xpMultiplier = 1, cashMultiplier = 2 },
	-- pick next week's Big Score (ISO week key, see TimeKeys.weekKey)
	WeeklyBigScores = {
		["2026W50"] = { name = "The Cheese Factory", baseTarget = "CornerShop", modifier = "DoubleTrouble", cashMultiplier = 3 },
	},
	-- force a daily modifier on a date
	ModifierOverrides = { ["2026-12-25"] = "TinyThieves" },
})
```

3. Within 5 minutes every server uses it (the Output shows `[LiveOps] overrides applied: ...`).

To go back to the shipped schedule: `game:GetService("DataStoreService"):GetDataStore("LiveOps_v1"):RemoveAsync("Overrides")`.

Sections you can override: `Events`, `Weekend`, `ModifierOverrides`, `WeeklyBigScores`, `LiveEvents` (truck/train timing), `UpdateBoard`. Lists (like `Events`) are replaced; keyed sections (like `Weekend`) only change the keys you give. Unknown sections or wrong types are ignored, so a typo can't break the game.

**Testing live events in Studio:** with `StudioDemo = true` in `Config/LiveOps.luau`, the Armored Truck arrives 20 s after Play and every 3 minutes after that, and the Golden Train is always open. Live servers always use the real clock.
