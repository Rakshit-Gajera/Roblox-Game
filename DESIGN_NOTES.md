# Design Notes — Loot Legends

The build prompt (kept by the owner) is the source of truth. This file records how I read it, what I assumed, and every decision or deviation.

## Plan in a few lines

1. **Core first.** M0 sets up the toolchain and shared foundations. M1 makes one solo Corner Shop heist that is short, readable and funny. Then we pause for a playtest.
2. **Data-driven everything.** Targets, layouts, guards, loot, ranks, modifiers, events and codes live in `src/shared/Config` and `src/shared/Layouts`. Systems read config and never hard-code numbers.
3. **Server authority.** The server owns cash, loot, timers, guards and mini-game results. Clients only send *requests* (sprint, throw, submit mini-game), and every request is validated and rate-limited.
4. **Pure logic is testable.** Anything that does not need Roblox (payout, grading, scaling, RNG, time keys, mini-game validation, rate limiting) lives in `src/shared/Logic` or `src/shared/Util` and is tested with Lune.
5. **Placeholders now, art later.** Maps are built from layout data with color-coded parts. The builder checks `ReplicatedStorage.Assets` for a real model first.

## Assumptions

- The owner uses Windows, Roblox Studio and the Rojo plugin. Tests run with Lune outside Studio.
- Players spawn into a small lobby pad. Until the Hub exists (M4), a solo heist starts automatically a few seconds after joining, so a new player is in a heist within 30 seconds.
- Each heist is its own copy of the map, placed far apart in the same server. This keeps solo players separate now and makes parties (M5) a small step.
- No sound IDs or model IDs are invented. Sounds are listed in `src/shared/Config/Sounds.luau` with empty IDs and the feedback system skips empty ones. The owner fills them in (see `ASSETS_NEEDED.md`).
- Progress does not save until M3 (DataService). In M1, cash is shown per run and as an in-memory session total.

## Decisions

| # | Decision | Why |
|---|---|---|
| D1 | **No UI library.** UI is built with a tiny `Util/Create` helper and plain instances. | Avoids Wally and package downloads for a beginner owner. Easy to read. Fusion can be added later if UI grows a lot. |
| D2 | **Custom seeded RNG** (Park–Miller) instead of Roblox `Random`. | The same code runs in Lune tests and in Roblox, and the same seed gives the same result on every server (needed for daily modifiers and mini-game validation). |
| D3 | **Guards are minimal Humanoid rigs** (a HumanoidRootPart plus welded, massless cosmetic parts) moved with `Humanoid:MoveTo` and `PathfindingService` when chasing. | Physics replication makes server-controlled NPCs look smooth on clients. Building rigs in code means no assets are needed. |
| D4 | **Vision cones are drawn on the client** from guard attributes (`VisionRange`, `VisionAngle`, `State`). | Purely cosmetic, so there's no reason to replicate extra parts. The server does the real vision check with raycasts. |
| D5 | **ProximityPrompts for all "Interact" actions** (grab loot, hide, pick up donut or bag, escape). | Works out of the box with touch, gamepad and keyboard, and shows the player what they can do. |
| D6 | **Jail rule in M1:** when caught, your carried bag is confiscated. Jailbreak (once) gets you out without it. Caught a second time means the heist fails. Loot already in the van always pays out. | Follows §4.8 directly. Teammate rescue (M5) will return the bag. |
| D7 | **Mini-game validation:** the server sends a seed and the time the challenge started. The client reports the times of its taps. The server rebuilds the ring from the seed, checks each tap really lands in a hit window, and checks against its own clock that the taps could have happened. | A cheater can't just send "success". Shared pure code means the client UI and server check agree. |
| D8 | **Lune test harness** builds a virtual `script`/`require` tree from `src/shared`, so shared modules use normal Roblox `require(script.Parent.X)` and still run in tests. | No need to write modules twice or use special require styles. |
| D9 | **No roof on targets** (walls only, 12 studs high). | Keeps the default camera readable on phones and makes sneaking easy to see. |
| D10 | **Days are keyed by UTC day number, weeks by ISO week** (`2026W45`). Weeks start Monday 00:00 UTC. | Matches §9 and §14.5. |
| D12 | **Workspace.StreamingEnabled = false** (set in `default.project.json`). | Teleporting a player into a heist map that hasn't streamed in can drop them through the floor. Our maps are small, so streaming isn't needed yet. Revisit for the Hub/Museum, using `Player:RequestStreamAroundAsync` before teleports. |
| D13 | **Daily modifier uses a shuffled cycle**, not an independent roll per day. | Guarantees no repeats on back-to-back days and that every modifier shows up once per cycle, without chained lookups. `weight` 0 removes a modifier from rotation. |
| D14 | **Tutorial tuning:** Officer Snooze's suspicion rate is 0.5 (≈1.4 s from first glimpse to "!" at mid range; "?" after ≈0.4 s). Mythic weight is 0.05, and the back-room safe has a 2× rarity boost (~2% Mythic). | The first guard must be readable and forgiving, and Mythic has to feel rare. |
| D15 | **Service modules are typed `any` at the table level** (`local X = {} :: any`); their function bodies are still strictly type-checked. | Luau's inference of `self` on large method tables produced false errors. |
| D16 | **Layout files use `--!nonstrict`.** | They are plain data tables with optional fields; strict inference rejects mixed tables. Correctness is covered by `tests/layouts.spec.luau` instead (routes vs. props, buried spawns, missing objectives). |
| D17 | **Variants are full descriptions; candidates > used.** `Logic/Placement` picks spots per run from the heist seed; `LayoutKit.mirror` makes a genuinely different variant for free. | Cheap variety that stays data-driven, and every pick is testable. |
| D18 | **Objectives freeze the player** (WalkSpeed 0) while the mini-game is open, but guards can still catch you, which cancels it. Failing makes a noise (radius 16). | Keeps the mini-game honest: you can't play it from across the room, and the tension stays. |
| D19 | **Cameras are server-side watchers** sharing the client cone renderer (tag `VisionCone`, attributes VisionRange/VisionAngle/State/ConeDrop). A camera sighting raises the alarm *and* sends every guard to search. A calm, disguised player is ignored. | One cone system for guards and cameras; cameras feel distinct (instant alarm, but they can be hacked off). |
| D20 | **Target choice lives on the recap** for now ("Try: Jewelry Store"), validated on the server. | The Hub arrives in M4; this lets the owner playtest both targets today. Rank gating is added in M3. |
| D21 | **Random events: at most one per heist, 50% chance**, rolled from the heist seed (`Logic/HeistRoll`). Copycats steal the nearest unlocked loot (max 3) and ignore players. | Keeps events special and readable, and the rival crew never feels unfair. |
| D22 | **Own session-locked DataService** (Data/SessionLock + UpdateAsync) instead of a Wally package such as ProfileStore. | Same guarantees (lock, expiry takeover, owner-only writes, release on leave, BindToClose), no package manager, and the lock rules are pure and unit-tested. Saves that fail to load safely are played **read-only**, so a bad moment never overwrites real data. |
| D23 | **Jewelry Store multiplier 1.6 → 1.25; XP per cash 0.08 → 0.03; faster early ranks** (60, 110, 170…). | The pacing simulation showed rank 2 took ~4 heists (FTUE wants 1) and Jewelry cash outpaced every sink. |
| D24 | **Mastery tiers give a small cash bonus on that target** (2/4/7/10%) in addition to future titles. | Gives mastery a felt reward today; titles and cosmetics display arrives in M7. |
| D25 | **Shop lives on the recap screen (and B)** until the Hub exists. Loadout changes are blocked mid-heist. | Players are between heists on the recap anyway; the Hub (M4) gets a physical shop too. |
| D26 | **The Donut is a free rank-2 gadget**, auto-equipped, and its charges add to the donut counter (shared with level pickups). | The FTUE wants "first gadget unlocked" in the first session, and one donut counter is easier to read. |
| D27 | **The Hub floats at y = 200** above any default Baseplate, with invisible edge walls; heists stay at x = 1000·slot. | Works in any place file (Baseplate or empty) without the owner deleting anything. |
| D28 | **First heist is special-cased server-side** (`heist.ftue`): classic layout, no modifier/event, sleeping Snooze, loot ×1.3, at least $200, +50 XP. | Guarantees the FTUE promise (rank 2 + upgrade + gadget in the first session) without making normal heists easier. |
| D29 | **The onboarding funnel is persisted in the profile** (`profile.funnel`) and "Joined" waits for the save to load. | AnalyticsService funnels should count each player once; otherwise every rejoin would look like a new player. |
| D30 | **No guaranteed scripted close call** in the first heist (the prompt asks for one). | Hard to script fairly with physics-driven guards. The sleeping guard + arrow make the first run delightful; a scripted "wake-up" moment is in UPDATE_PLAN if the playtest shows it's needed. |
| D31 | **Rescue frees everyone in the cell** at once (2.5 s hold at the cell lock) and returns their bags. Jailbreak only when no crewmate is free (solo, all caught, or the rest escaped/left). | Matches §4.8; rescuing feels heroic and saves the crew's loot. Running out to the van no longer strands a jailed friend without a way out. |
| D32 | **Only the party leader starts heists** (vans and Play Again); quick-match pads start whoever is standing on them. Under-ranked members are skipped with a message. | One clear decision-maker avoids double-starts; pads give strangers an easy way to team up. |
| D33 | **Thrown bags are caught by teammates within 4.5 studs** mid-flight (merged into their bag). | Makes "throw it to me!" a real co-op move without fiddly aiming. |
| D34 | **Objective bonus only in co-op** (+5% per objective you completed, max +25%). | "Equal shares plus a small bonus" (§5) without changing solo payouts. |
| D35 | **Hideout v1 is a menu, not a walkable place** (Hub portal → Hideout tab). | Income, crafting and crew are the retention core and ship now; the walkable, decoratable hideout with visits and likes is M7, built on the same saved data. |
| D36 | **Trophy Hall auto-displays your best trophies** (no manual placement yet). | Simplest fun version; manual placement comes with decorating (M7). |
| D37 | **Crew rewards are rolled when the job starts and saved.** | Rejoining or server-hopping can't reroll a reward (server authority). |
| D38 | **Everyone in a crew gets the trophies** from loot secured together, and contracts count per player. | Co-op should never feel like it costs you collection progress. |
| D39 | **Daily bonuses multiply the whole payout** (first win ×2, Hot Target ×2), using the formula's existing `dailyBonus`. | Matches §12 and stays visible on the recap's factor line. |
| D40 | **Hideout decorating (grid furniture) is deferred** to UPDATE_PLAN; visits and likes ship now on top of the Trophy Hall. | §16.7: decorating is a big feature on its own. Visits + likes + Hideout of the Week already deliver the "flex your hideout" loop. |
| D41 | **Likes travel through a per-player inbox DataStore** ("Inbox_v1"), drained by the owner's own session on join and every minute. One like per hideout per day. | §14.5: never write into another player's locked profile. The same inbox will carry crew-chest contributions (M8) and raid results (M11). |
| D42 | **Weekly tiers are thresholds, not ranks** (Bronze/Silver/Gold/Diamond by loot secured), plus a top-50 board and last week's top 3 as statues. | §9: everyone has something to reach, not just the top 100. |
| D43 | **Everyone in a crew records all secured items** in their Loot Catalog. | Same reasoning as trophies (D38): co-op never costs collection progress. |
| D44 | **Cross-server announcements only for Mythic loot and Platinum mastery**, throttled to one per 10 s per server and off in Studio. | MessagingService limits; the rarest moments only, so they stay special. |
| D45 | **Live events run on a pure UTC clock** (`Logic/LiveClock`): every N seconds + offset, for a duration. No messaging between servers. In Studio a demo clock runs instead (`LiveOps.StudioDemo`). | Every server agrees on countdowns for free, and it's fully testable. The demo clock means you don't wait 2 hours to test the train. |
| D46 | **Armored-truck grabs are saved per truck cycle** (`profile.truckGrabs`), max 3 per player. | Hopping servers can't farm bags; everyone in the Hub gets a share. |
| D47 | **The Golden Train is an `eventOnly` target**: no Hub van row, no Hot Target, no recap button. The window only controls *starting*; a train heist that's under way always finishes. | Keeps the event special without cutting anyone's run short. |
| D48 | **The Big Score reuses a target + forces a modifier + adds a cash multiplier**; it rotates by week unless LiveOps names one. Board = best haul when escaped. | A "new" heist every week from data only. Counting only escapes stops "grab and die" farming of the board. |
| D49 | **LiveOps overrides** live in DataStore `LiveOps_v1` / key `Overrides`, re-read every 5 minutes, merged per section with type checks (bad entries ignored). | Change events without republishing (§14.6), without a typo being able to break the game. |
| D50 | **Crews live in their own DataStore** (`Crews_v1`, UpdateAsync only); members keep just `crewId` + goals paid. Chest loot is batched every 60 s. Goals pay each member when they're next online; joining mid-week doesn't pay goals reached before you joined. | Never write another player's locked save (same as D41); batching keeps within DataStore limits; no double or back-dated rewards. |
| D51 | **Crew names and tags must pass TextService filtering unchanged**, letters/numbers only; invites only to players in the same server (v1). | Kid-safe (§13): a filtered (####) name is refused, not shown. Cross-server invites need MessagingService and can come later. |
| D52 | **The Bank's twist is stealth + timing**: pickpocket the keycard from behind (or while the guard dozes/eats), then a noisy 15 s drill instead of another mini-game. | A new verb (pickpocketing) and a "hold the fort" moment make the Bank feel different from the Jewelry Store. |
| D53 | **Bank cash ×1.5** (the prompt's plan said ×2.6) and rank 10. | The pacing sim already reaches rank 10 at ~88 min with plenty of cash; ×2.6 would flood the economy. Bank loot values are higher instead. |
| D54 | **The NPC crew tab is renamed "Jobs"**; "Crew" now means player crews. | Two different "crews" in one menu would confuse players. |
| D55 | **Rooftop Run is timed on the server** (touch START → touch FINISH, os.clock) with a 10 s minimum, and pays only once per UTC day. | Server authority (§14) without check-pointing every platform; the small daily reward makes it a fun extra, not a farm. |
| D56 | **Jump pads, dance tiles, pigeons and the ticker scroll run on each client**; the server only places tagged parts and publishes the ticker text. | Pure visuals/own-character physics: no network traffic, and nothing to cheat for. |
| D57 | **Hub NPCs reuse the guard rigs with no AI** (walk a small graph of safe spots, say a line now and then). Tourist chatter mixes hints with real headlines from this server. | Cheap "life" that also teaches (donuts, keycard) and makes other players' achievements visible. |
| D58 | **The Getaway Chase is a lane runner, not real driving**: a seeded course drawn on the client, lane changes replayed on the server (Logic/Chase), like the mini-games. | Works the same on phones, PC and console, can't be faked, and no vehicle physics or network-ownership trouble. Real driving can come later. |
| D59 | **Chase result is a ×0.8–×1.3 multiplier per player**; Driver forgives one crash; no chase on the FTUE heist. | "Loot spills on crashes" without ever wiping a run; the first heist stays short. |
| D60 | **Hot Streak holds the cash in a saved pot** (`profile.streak`); any action other than KEEP GOING banks it; busted keeps 50%. Solo only. | Real risk and reward with no way to lose money to a disconnect; co-op streaks need a party-wide vote (UPDATE_PLAN). |
| D61 | **Lasers are checked on the server every frame** against each player's root (Logic/Security), blinking or sweeping on the clock; the terminal hack turns them off. | Server authority (§14); jumping over low beams is a skill moment. |
| D62 | **Heavy statues move with a cart or a nearby crewmate** (not two players physically holding it); the server moves the statue/cart in front of the player. | Matches "needs two players or a cart" (§4.2) with simple, reliable rules instead of joint physics. |
| D63 | **Museum cash ×1.6** (the old placeholder said ×4.0) with high item values (Moon Diamond $8,000, Pharaoh $3,500). | Same reasoning as D53: rank 16 already brings plenty of cash. |
| D64 | **Season state lives in the profile and resets when the season id changes**; earned titles and cosmetics are kept forever (they live in `titles`/`cosmetics`). | Clean seasons without ever taking away something a player earned. |
| D65 | **Heist Pass rewards pay automatically** on reaching a tier (no claim buttons); premium pays retroactively on purchase. | Fewer screens for kids, nothing to forget; buying late never feels like a loss. |
| D66 | **Premium track is cosmetic-only and tested** (a test fails if a premium tier gives cash, XP, keys or charges). | Prompt §13: Robux buys cosmetics only, never power or randomness. |
| D67 | **The Golden Vault is the Bank layout recoloured** (`target.reskin`) and gated by `target.season`, rank 4. | "Limited target reskin" with zero new map work; a lower rank so most players can join the finale. |
| D68 | **Story Copycats reuse the Copycat thief** from random events, spawned while that chapter's contract is open. | The rival crew feels present in play, not just in dialogue. |
| D69 | **Chapters unlock by date (one per week)**; Studio preview opens all of them. | "Always a reason to come back next week" (§9) and still fully testable today. |
| D70 | **Raids use a public vault snapshot per player** (`RaidVaults_v1`, written by the owner, and by raiders only via UpdateAsync claim/finish) plus a pool OrderedDataStore for matchmaking. | Async PvP without ever touching another player's session-locked profile (§14.5); the lease makes raids exclusive. |
| D71 | **The defender's loss arrives as an inbox message** applied by their own session, and is capped at what's actually uncollected; the raider's take is paid from what they secured. | The ledger rule from §14.5; a stale snapshot can at worst mint a little cash, never take a player's wallet. |
| D72 | **One shared Vault map; only the defense differs** (7 typed slots). | Data-driven (§16.3): new defenses are a config entry; no player-built geometry to validate or moderate. |
| D73 | **Kid-friendly limits**: overflow ≤ 20% of uncollected (max $2,500), 8 h shield after *any* raid, rank 8+ only on both sides, no raiding crewmates, defenders paid when they catch a thief, a bot vault (the Copycats) always available. | PvP that never feels like losing your progress, and is fun from both sides. |
| D74 | **Raid payout is exactly the loot secured** (no target/daily/streak multipliers, no Getaway Chase). | Amounts stay readable and match what the defender lost. |
| D75 | **Pets are bought outright with cash or earned — never random, never Robux.** Small bonuses (≤10% base, ×2.35 at level 10). | §13: no paid randomness; pets give a bonus, so Robux can't buy them (the premium pass stays cosmetic-only). |
| D76 | **Trading is in-server only**, trophies (Rare+) and tradeable pets, with ready → countdown → confirm, any change un-readies both, value warning, daily cap and cooldown. | Both saves are session-locked in this server, so the swap is atomic: no duplication and no half-trades. Kid-safe: no chat, no Robux, nothing outside the game. |
| D77 | **Go Legendary keeps every unlock** (GetRank counts Legendary players as max rank for unlocks) and keeps cash/upgrades/pets. | A rebirth that feels like a reward, not a punishment; rank-ups and their rewards come again, plus +5% cash per Infamy. |
| D78 | **Friend Bonus uses `Player.FollowUserId`** (you joined through a friend), paid once per friend per UTC day to both. | Rewards the #1 way players arrive (following a friend) without any invite tracking. |
| D79 | **Default sounds are Roblox's built-in client sounds** (`rbxasset://sounds/...`). | They ship with every Roblox client, so the game isn't silent at launch; custom sounds replace them in config. |
| D11 | **Bag merging.** Each player carries at most one bag. Picking up a dropped or thrown bag merges it into yours if it fits within your carry capacity. | Simple and readable. Throwing is how teammates pass loot. |

## Open questions for the owner

1. Should a heist that runs out of escape time pay out the van loot in full (current plan) or only part of it?
2. Night setting (dark, moody) or sunset (bright, readable)? I'm starting with a bright evening so phones stay readable.
3. Do you already have a Roblox group, or should the README explain how to make one (needed for the M7 group bonus)?

## Deviations from the prompt

- None yet.
