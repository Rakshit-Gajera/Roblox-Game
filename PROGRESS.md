# Progress

## Status

| Milestone | State |
|---|---|
| M0 — Setup | ✅ Done |
| M1 — The fun core (Corner Shop, solo) | ✅ Done (playtested: "everything works", Jailbreak raised to 15 s) |
| M2 — Variety | ✅ Done (playtested: "all good") |
| M3 — Progression and saving | ✅ Done |
| M4 — Hub and first-time experience | ✅ Done |
| M5 — Co-op | ✅ Done |
| M6 — Daily loop and hideout | ✅ Done |
| M7 — Flex and collections | ✅ Done |
| 🚀 Soft launch | Ready — see **LAUNCH_CHECKLIST.md** |
| M8 — Weekly loop and live events | ✅ Done (first post-launch update) |
| Hub update (fun in the plaza) | ✅ Done |
| M9 — Getaway Chase, Hot Streak, Museum | ✅ Done |
| M10 — Season 1: The Golden Vault | ✅ Done |
| M11 — Hideout Raids (async PvP) | ✅ Done — all milestones M0–M11 complete |
| Production pass (pets, trading, prestige, social, sounds) | ✅ Done |

## Production pass — What's new

Checked against the six things that make Roblox games work, and filled the gaps:

| Pillar | What the game has |
|---|---|
| Friends & social | Co-op heists, parties, quick-match pads, player Crews, hideout visits + likes, the lively Hub (Rooftop Run, dance floor), **NEW: Friend Bonus** when you join a friend (both get $150 + 50 XP, once a day per friend), **NEW: "your friend is here" toasts** |
| Progression | 30 ranks, upgrades, gadgets, 6 targets, loot + catalog, mastery, Heist Pass, **NEW: Go Legendary prestige** (rank 30 → rank 1, keep all unlocks, +5% cash per Infamy, ★ on your name, the Legend Dragon pet), **NEW: pets that level up** |
| Customization | Titles, auras, trails, Trophy Hall, crew tags, **NEW: 9 pets** that follow you with their name and level, **NEW: van paint jobs** (your getaway van in heists and the chase) |
| Instant access | Phone (touch buttons), PC, console (gamepad: **NEW Y = main menu**); a new player is in the Corner Shop within seconds; short heists (2–6 min) |
| Events & updates | Armored Truck / Golden Train on a fixed clock, weekend boosts, Weekly Big Score, Season 1 + story, codes, LiveOps without republishing, an update board |
| Status & competition | 6 leaderboards (weekly, Big Score, season, crews, Rooftop Run, Hall of Fame statues), Mythic loot announcements, raids, **NEW: safe trading** of trophies and pets |

- **Pets** (H → **Pets**): buy the one you want with cash (no random eggs) — Sneaky Rat, Lookout Pigeon, Alley Cat, Night Owl, Bandit Raccoon — or earn one (Mini Biscuit at rank 5, Vault Turtle at rank 15, Golden Fox Cub on Heist Pass tier 25, Legend Dragon for going Legendary). It floats beside you everywhere with its name and level. Every escape gives it XP; its bonus (cash and/or XP) grows up to level 10.
- **Trading** (rank 5+, in the Hub): H → Leaders → **🤝 Trade** next to a player. Trade Rare+ trophies and pets. Both see both sides; any change un-readies both; READY → 4-second countdown → CONFIRM; a red warning if you'd give far more than you get; 30 trades a day; a trade log in the Pets tab. The server swaps everything in one go (no duplication, no half-trades).
- **Go Legendary** (H → Profile at rank 30).
- **Van paint** (H → Profile): Midnight, Candy, Zesty Lime (cash), Flame (rank 20), Golden Getaway (Season 1 tier 35).
- **Sounds**: the game now uses Roblox's built-in sounds (clicks, pings, swooshes, the classic "oof" when you're caught) instead of silence. Replace them with your own any time (Config/Sounds).
- The H menu has 13 tabs now, in two rows.
- 7 new tests (pet levels/bonus/buying, trade rules, all-or-nothing swaps, value warnings, limits): **163 total**.

## Production pass — Try it now

- [ ] H → **Pets**: buy the Sneaky Rat → it follows you. Escape 5 heists → "level 2!".
- [ ] H → **Profile**: buy a van paint job → your getaway van (and the chase van) changes colour.
- [ ] With 2 players (both rank 5+): H → Leaders → **🤝 Trade**. Add a trophy, press READY on both, wait for the countdown, CONFIRM.
- [ ] Rank 30 (set your rank in Studio, or play a lot): Profile → **★ GO LEGENDARY**.
- [ ] Join a published game by clicking **Join** on a friend's profile → both get the Friend Bonus.

## M11 — What's new

- **Hideout Raids** (rank 8+): H → **Raids**, or the red **🛡 HIDEOUT RAIDS** kiosk in the Hub (south-west, by the bench).
- **Your vault** has 7 defense slots: 2 doors, 2 floors and 3 guard-post corners. Buy defenses once with cash, then place and swap them for free:
  - 🔴 **Laser Grid** (doors) — blinking beams; touching one sets off the alarm.
  - 🚨 **Alarm Mat** — every guard comes running.
  - 🟢 **Sticky Floor** — thieves move at half speed.
  - 🍩 **Donut Dave's Post**, 🐶 **Biscuit's Kennel** (rank 12), 🔦 **Sergeant Sharp's Post** (rank 16) — extra guards (max 3).
- **Raiding**: "Find a vault" picks a random player's vault near your rank. You see their name, rank, how much is in the safe and how many defenses they have, then press **RAID!** You break into a copy of their vault with *their* defenses, crack the safe and get the **Vault Overflow** to the van.
- **Fair limits**: a raid can only take the **vault overflow** — at most **20% of the defender's uncollected Trophy Hall earnings**, max $2,500 — never wallet cash. Collecting your earnings keeps them safe. After any raid on you: an **8-hour shield**. Crewmates can't raid each other; raids are solo; 2-minute cooldown.
- **Defending pays**: if your defenses catch the thief, you get **$200 + 60 XP**.
- **Raid log** with **⚔ Get Revenge** (raid them back, any rank gap; their shield still counts).
- **The Copycats' hideout**: a bot vault you can raid every 30 minutes — always available, also in Studio.
- Safe by design: the defender's loss travels through their **inbox** (the ledger, §14.5) and is applied by their own session; a raid locks the vault with an UpdateAsync lease so two raids can't happen at once.
- 8 new tests (defense rules, overflow cap, matchmaking checks, lease and shield, losses never exceed storage, log): **156 total**.

## M11 — Try it now

- [ ] Raids need rank 8: to try now, temporarily set `UnlockRank = 1` in `src/shared/Config/Raids.luau` and give yourself cash with a code (put it back after!).
- [ ] H → **Raids** → buy an Alarm Mat and a Sticky Floor → **Change ▶** on a slot to place them.
- [ ] **🐱 Raid the Copycats**: their vault has an alarm mat, goo and Donut Dave. Crack the safe, take the Vault Overflow to the van.
- [ ] With 2 players (Test → Clients and Servers, both rank 8+ with some Trophy Hall earnings uncollected): player 1 places defenses, player 2 presses **Find a vault** → **RAID!** Afterwards player 1 sees a 🛡 toast, the raid log entry and **Get Revenge**.

## M10 — What's new

- **Season 1: The Golden Vault** (20 Nov 2026 → 15 Jan 2027, UTC). In Studio it's always on with every chapter open (`StudioPreview` in `Config/Season.luau`).
- **Heist Pass** (H → **Season**): 40 tiers, 1,000 pass XP each. Pass XP from **daily contracts** (150), **weekly challenges** (400, +800 for all five), **story contracts** (500–1,000) and **every escape** (40).
  - **Free track**: cash every tier, safe keys + Donut charges every 5th, and limited extras — titles *Fox's Apprentice*, *Vault Runner*, *Golden Vault Breaker*, *Season 1 Legend*, plus the Vault Sparks trail, Golden Vault Glow aura and Fox Tail trail.
  - **Premium track** (a Roblox game pass you create): **cosmetics only** — 5 auras/trails and 5 titles. No cash, no power, no randomness. Buying late pays every premium tier you've already reached.
  - Rewards pay automatically when you reach a tier.
- **Story chapters**: **The Fox**, a mysterious mastermind, sends you contracts; **The Copycats** keep trying to beat you to the loot. 6 chapters, a new one every week, each with 2 contracts, an intro scene and an outro scene (dialogue with portraits; tap to skip the typing). While a "Copycats" contract is open, a Copycat thief shows up in that heist and steals loot unless you're faster.
- **The Golden Vault**: a limited, gold-reskinned Bank (rank 4+, season only), with its own van in the Hub. The finale chapter happens here.
- **Season board**: loot secured this season, in the Season tab. The Hub ticker counts down to the season's start or end.
- **Notifications opt-in**: a "🔔 Tell me when a new chapter opens" button (Roblox experience notifications; sending them needs setup — see HUMAN_TODO).
- The menu has a new **Season** tab (11 tabs now).
- 8 new tests (dates, chapter unlocks, tiers, free/premium payouts, premium is cosmetic-only, story progress, Copycats, season reset): **148 total**.

## M10 — Try it now

- [ ] Join in Studio: after a few seconds **The Fox** introduces himself (the newest unseen chapter's scene).
- [ ] H → **Season**: see your tier, the next rewards (free and ⭐ premium) and all 6 chapters. Press **▶ Watch scene** to replay one.
- [ ] Finish a daily contract or a story contract → "HEIST PASS tier N!" toasts with the reward.
- [ ] Chapter 2: play the Corner Shop → a Copycat shows up. Escape → chapter progress.
- [ ] Walk to the **Golden Vault** van in the Hub (rank 4+): gold walls, "THE GOLDEN VAULT" sign.
- [ ] Equip a season title in H → Profile once you have one.

## M9 — What's new

- **Getaway Chase** after every escape (not the very first heist): a 20-second drive in the van. Three lanes: steer with **A/D** or **←/→** (big ◀ ▶ buttons on phones). Dodge **police cars** and **barriers**, hit **ramps** to fly over trouble, grab **$ bags**. Each bag +3% cash, each crash −6% ("loot spills out the back"), between ×0.8 and ×1.3. It shows on the recap as *Getaway*. Like the mini-games, the server replays your steering, so it can't be faked.
  - **Driver** specialty: your first crash spills nothing.
  - In co-op, everyone who escaped drives at the same time (each gets their own multiplier).
- **Hot Streak** (solo): after an escape your cash goes into a **pot** instead of your wallet. On the recap: **BANK** it, or **KEEP GOING** straight into another (random, unlocked) target. The pot's multiplier grows: ×1.2, ×1.4, ×1.6, ×1.8 (max 5 heists). Busted mid-streak = you keep only **half** the pot. Play Again, a Hub van, a pad, the Shop or Hub buttons all bank it; so does leaving the game (it's banked next time you join).
- **The Museum** (rank 16, layouts *Opening Night* and the mirrored *After Dark*), with **Biscuit the dog** on patrol:
  - **Laser grids**: blinking beams at the main arch, the wing doors and the security office; a **sweeping low beam** around the Moon Diamond (jump it!). Touching a lit beam sets off the alarm. Hacking the security terminal switches the lasers off with the cameras.
  - **Heavy statues** (the Golden Pharaoh $3,500, a Marble Bust $1,200): too heavy for a bag. **Load one onto a cart** and push it to the van, or **lift it with a crewmate** standing close. You're slow either way.
  - Gem cases (Golden Mask, Ruby Skull, the Mythic **Moon Diamond** $8,000) and exhibits on stands. Two new collection sets.
- 12 new tests (chase course, replay and anti-cheat, Hot Streak pot, lasers, statues): **140 total**.

## M9 — Try it now

- [ ] Escape from any heist (not your very first) → the **GETAWAY!** drive starts. Steer with A/D. Hit a ramp before a police car. The recap shows *Getaway (bags, crashes)* in the payout line.
- [ ] Solo: on the recap press **KEEP GOING** → you go straight to another target with "🔥 HOT STREAK ×1.2". Escape again → the pot is bigger. Then **BANK** it. Try getting caught mid-streak to see the half-pot rule.
- [ ] **Museum** needs rank 16: to try it now, set `requiredRank = 1` for Museum in `Config/Targets.luau` (put it back after!). Walk through a blinking laser on purpose (alarm), then time it. Hack the terminal → lasers off.
- [ ] Solo: push a **cart** to the Pharaoh, press Lift (it loads), Push cart to the van. With 2 players: lift a statue together and walk it out.

## Hub update — a livelier plaza

- **Rooftop Run** (west side, green START pad): a timed parkour climb up 12 platforms (one is a bouncy pad) to a gold finish with a trophy. A timer shows on screen; your **best time** is saved; the first finish each UTC day pays **$150 + 40 XP**; your first finish ever gives the title **Rooftop Runner**. A board at the top shows the fastest runs in the server.
- **Jump pads** (pink, "BOING!"): launch you ~28 studs into the air. Just for fun.
- **Practice Range** (south-east corner): play Lockpick, Hack and Safe Crack with no guards and no pressure. Best times are saved.
- **Dance floor** (west, flashing tiles): type `/e dance`.
- **News ticker** under the big LOOT LEGENDS sign: real things that just happened in the server ("Ava escaped the Bank with $4,200!", "Ben got BUSTED...", new Rooftop Run records) plus today's modifier, Hot Target, the Big Score and the Golden Train countdown.
- **Officer Snooze** naps on a bench (south-west). **Poke** him.
- **Biscuit the dog** wanders the plaza. **Pet** him.
- Two **tourists** stroll about chatting rumours — some are hints, some are about real events in your server.
- **Pigeons** around the fountain flap away when you run at them.
- The plaza's invisible edge walls are now much taller, so bouncing can't fling you out.
- 5 new tests (Rooftop Run rewards and bests, practice records, the fastest board): **128 total**.

## Hub update — Try it now

- [ ] Walk onto the green **ROOFTOP RUN** pad and climb. Watch the timer; at the gold platform you get your time (and $150 the first time today).
- [ ] Bounce on a pink **jump pad** near the spawn.
- [ ] Run at the **pigeons** by the fountain.
- [ ] **Poke** Officer Snooze on his bench and **pet** Biscuit.
- [ ] Try a station at the **Practice Range**; do it again to beat your time.
- [ ] Finish a heist and come back: your escape (or bust) scrolls by on the **news ticker**.

## M8 — What's new

- **The Bank** (rank 10, 2 layouts: *Main Street* and the mirrored *Uptown Branch*):
  - teller counters and cash carts up front, the manager's office (security terminal) and a back hall with **3 deposit boxes** (quick 2-pin lockpicks);
  - the **vault** needs the **keycard** carried by the first guard. Sneak up **behind** him (or catch him dozing or eating a donut) and hold E to pickpocket it. From the front he feels it and turns round;
  - with the keycard, press E on the vault door: a **15-second drill** starts. It's loud — guards come to check every 3 seconds — then the vault opens (gold bars, diamonds, the Mythic *Founder's Diamond*).
- **Weekly challenges** (H → **Weekly**): 5 per week, bigger than daily contracts. Finish all 5 for **$2,500 + 600 XP + 2 safe keys**. New ones every Monday 00:00 UTC.
- **Weekly Big Score**: a remixed heist — a known target with a forced twist (e.g. *The Midnight Snack*: Corner Shop + Lights Out, cash ×2.5). Start it from the **purple van** in the Hub. First escape each week pays $1,000 + 250 XP, and your best haul goes on its own board. It rotates by itself; you can also pick next week's from LiveOps.
- **Live events on a fixed UTC clock** (every server shows the same countdowns, on the new **LIVE EVENTS** board in the Hub):
  - 🚚 **Armored Truck** every 15 minutes: parks by the fountain and spills **14 cash bags** for 60 seconds. Grab up to 3 each (bags pay more at higher ranks; saved, so server-hopping can't farm it).
  - 🚂 **Golden Train** every 2 hours for 10 minutes: the **gold van** in the Hub opens a co-op event heist on a 3-car train (display cases, cargo crates, a gold vault). Rank 3+.
- **Weekend boost**: every Saturday and Sunday (UTC), 1.5× XP. Scheduled events (like *Launch Weekend 2× XP*) stack with it. Boosts show on the recap's factor line.
- **LiveOps overrides**: change events, the weekend boost, the update board, daily modifiers and next week's Big Score **without publishing** — see README §8.
- **Crews v1** (H → **Crew**): create a crew (rank 3+, $2,500) with a name and a **[TAG]** that shows on your nametag. Invite people in your server (up to 8). Everyone's secured loot fills a weekly **Crew Chest** with 4 goals that pay every member. **Top Crews** board for the week. Names and tags go through Roblox text filtering.
- The old NPC crew tab is now called **Jobs** (so "Crew" means your real friends).
- 14 new tests (live clocks, boosts, LiveOps override merging, weekly challenges, Big Score rotation, crew rules, loot tags for every map): **123 total**.

## M8 — Try it now

In Studio the live events run on a **demo clock** (`StudioDemo = true` in `Config/LiveOps.luau`): the truck arrives 20 seconds after you press Play and then every 3 minutes, and the Golden Train is always open.

- [ ] Press Play, wait 20 s: the 🚚 banner shows, bags appear around the truck by the fountain. Grab 3 — the 4th says your hands are full.
- [ ] Walk to the **gold van** (west side of the plaza, needs rank 3) → play the Golden Train.
- [ ] H → **Weekly**: see your 5 challenges, this week's Big Score and the live clocks. Start the Big Score from the **purple van** (east side).
- [ ] **The Bank** needs rank 10. To try it quickly, temporarily set `requiredRank = 1` for Bank in `Config/Targets.luau` (put it back after!). Try pickpocketing the keycard from the front (he notices) and from behind (you get it), then drill the vault and hide while the guards come.
- [ ] H → **Crew** (rank 3+): create a crew; your [TAG] appears over your head. With 2 players (Test → Clients and Servers), invite the other player, accept, finish a heist and watch the chest fill (it syncs every minute).
- [ ] Saturday or Sunday (UTC)? The recap shows the XP boost; the Live Events board lists it.

## M7 — What's new

- **Nametags** over every player:
  - display name with a 🥉🥈🥇💎 weekly-tier badge;
  - "Rank 12 · *your title*" underneath;
  - Infamy players glow pink, rank 10+ blue, rank 20+ gold.
- **Titles** from mastery tiers ("Corner Shop Gold"), collection sets, achievements and this week's tier ("Gold Thief"). Pick one in **H → Profile**.
- **Auras and trails** (8): earned only, from achievements, sets and ranks 22 and 27. Equip one of each in Profile.
- **Loot Catalog** (H → Catalog): every item you've ever got out, in **5 collection sets**. Completing a set gives a title, sometimes a cosmetic, and a **permanent +2% cash** (max +10%).
- **Achievements** (14) with cash, titles and cosmetics. Each has a **Roblox badge hook**: paste badge ids in `Config/Achievements.luau`.
- **Pity system:** after 4 heists in a row without Rare-or-better loot, the next heist guarantees one.
- **Announcements:** 📣 Legendary loot and completed sets go to the whole server; 🌍 **Mythic loot** and **Platinum mastery** go to *every* server (MessagingService).
- **Weekly leaderboard** "Most Wanted" (loot secured this week, resets Monday 00:00 UTC):
  - shown on a board in the Hub and in H → Leaders;
  - **threshold tiers** Bronze $3k / Silver $12k / Gold $40k / Diamond $120k, each with cash and a weekly title, so everyone has something to reach;
  - **Hall of Fame:** statues of *last* week's top 3, built from their avatars, on gold, silver and bronze pedestals in the Hub.
- **Visit hideouts** (H → Leaders → Visit): see another player's Trophy Hall and **❤️ Like** it (once per day). Likes travel through a safe **inbox**, so nobody's save is written by another server. **Hideout of the Week** = last week's most-liked, shown in the Hub.
- **Codes terminal** in the Hub (or H → Codes): `LOOTLAUNCH`, `SNOOZE` are set up (`Config/Codes.luau`).
- **Group bonus:** +10% cash for members of your group once you set `GroupId` in `Config/Community.luau`.
- **LAUNCH_CHECKLIST.md** — the soft-launch steps.
- 7 new tests (collections, achievements, pity, weekly tiers across a Monday reset, codes): **109 total**.

## M7 — Try it now

- [ ] Look at your nametag (and a friend's in a 2-player test).
- [ ] H → Profile: choose a title; it changes on your nametag. Earn the *First Getaway* achievement by escaping → equip the Rookie Sparks trail.
- [ ] H → Catalog: watch items fill in as you play. Finish *Snack Attack* (Corner Shop commons) for a title and +2% cash.
- [ ] H → Codes: type `lootlaunch` → $500. Type it again → "already used".
- [ ] H → Leaders: see the weekly board. With 2 players, Visit and ❤️ Like each other's hideout.
- [ ] Get a Legendary item out → a 📣 banner for the whole server.
- [ ] Four heists without Rare loot → the fifth has a guaranteed Rare-or-better.

## M6 — What's new

Open the **Hideout & Daily** menu with **H**, the purple portal in the Hub, or the button on your profile card (it turns gold when something is waiting).

- **Daily tab**
  - **7-day reward calendar**: day 7 is the big one ($1,000 + 2 safe keys). It advances one step each day you claim, and **missing days never resets it**.
  - **Login streak** with **one free shield per week** (it covers one missed day).
  - **Comeback gift** after 3+ days away.
  - **Mystery Safe**: one free crack every day, plus keys, with the **odds shown** (no Robux, ever).
- **Contracts tab:** 3 new contracts every day (e.g. "Get the Ghost star 2 times", "Secure $1,200 of loot") with **one free reroll**. They pay out the moment you finish.
- **First win of the day pays ×2**, and the **Hot Target of the Day pays ×2** (shown on the Hub's daily board and in Next Up).
- **Hideout tab**
  - **Trophy Hall**: every Rare-or-better item you get out becomes a trophy. Your best ones are displayed and visitors pay to see them (Rare $25/h up to Mythic $400/h). Storage fills in **~8 hours** and then just stops — never lost.
  - **Gadget Lab**: craft bonus gadget charges on a timer (15–30 min).
  - **Upgrades**: Trophy Hall, Gadget Lab and Crew Lounge.
- **Crew tab:** start with **Fingers Flynn** and hire **Grandma Grit**, **Pixel** and **Big Lou**. Send them on **30 min / 2 h / 8 h** side jobs; they return with cash, gadget charges and sometimes a trophy. The reward is decided when they leave, so rejoining can't reroll it.
- **Bonus gadget charges** from the calendar, safe, lab and crew are added to your loadout gadgets at the start of your next heist.
- **Next Up** now also shows tomorrow's reward, your closest contract, crew return time, Trophy Hall storage, the Hot Target and the first-win bonus.
- **Profile card** in the Hub: rank, XP to the next unlock, cash, specialty, plus "🎁 Reward ready!" and "👥 Crew is back!" reminders.
- New players' first recap now points to the daily reward and the first crew job (onboarding funnel: Day1RewardClaimed, CrewJobSent).
- 13 new tests use **simulated dates**: streaks, shields across weeks, calendar never resetting, the comeback after 3 days, contract rerolls, Trophy Hall filling and capping, crafting, crew jobs, and "come back after 8 hours".

## M6 — Try it now

- [ ] Press **H** in the Hub → Daily → claim Day 1. Crack the Mystery Safe.
- [ ] Contracts tab: try a reroll; finish a contract in a heist and watch the "CONTRACT DONE" toast.
- [ ] Win your first heist of the day: the recap shows "Daily bonus ×2".
- [ ] Get a Rare+ item out → Hideout tab shows it on display and the storage starts filling.
- [ ] Crew tab: send Fingers Flynn on a Quick Snatch (30 min). Come back later and collect.
- [ ] Gadget Lab: craft Donut charges (15 min) → collect → start a heist with extra donuts.
- [ ] (With saving on) leave for a few hours and come back: storage is fuller, the crew is back, and maybe a new day's reward is waiting.

## M5 — What's new

- **Crews (parties, up to 4).** The crew panel on the right of the Hub has:
  - **+ Invite:** anyone in this server; they get a Join / No thanks pop-up;
  - **Invite friends:** Roblox's own invite, so friends can join this server;
  - **Leave crew.**

  The **leader** starts a heist at any van and everyone in the Hub comes along; Play Again keeps the crew together.
- **Quick-match pads:** stand on the glowing pad in front of a van. An 8-second countdown starts, anyone who steps on joins (max 4), then you all go.
- **Difficulty scales with crew size** (more guards, sharper eyes, faster alarm, more loot).
- **Specialties** (shop → Specialty tab, from rank 5; free to switch between heists). Each one makes tasks faster but never exclusive:
  - 💻 **Hacker:** more time on hacks; cameras stay off longer.
  - 🔓 **Lockpicker:** easier locks, safes and Jailbreak.
  - 🚐 **Driver:** +15 s escape time, and the van grabs loot from further away.
  - 💪 **Muscle:** heavy bags barely slow you; you throw 35% farther.
  - 🥷 **Sneak:** 40% quieter, and guards notice you a bit slower.
- **Rescue:** when you're caught and a teammate is still free, you wait in the cell. A teammate **holds E at the gold cell lock** to break everyone out, and you get your bag back. The Jailbreak mini-game only happens when you're solo or the whole crew is caught.
- **In jail:** **👀 Watch crew** spectates your teammates; **📍 Ping (P)** marks a spot everyone sees.
- **Bag passing:** throw your bag near a teammate and they **catch it** in mid-air ("NICE CATCH!").
- **Loot split:** equal shares, +20% crew bonus per extra teammate, plus up to +25% for objectives *you* completed (cases, safes, hacks), shown on the recap. **+10% XP** when playing with Roblox friends.

## M5 — Try it now (with friends!)

**Several players in Studio:** Test tab → Clients and Servers → choose **2 Players** (or 4) → Start. Studio opens one window per player.

- [ ] **Solo still works:** one player — everything from M1–M4 is unchanged.
- [ ] **🚪 Leave heist** (top left, tap twice): solo ends the run (van loot still pays) and shows the recap; in co-op you drop out and the crew carries on.
- [ ] **2 players:** invite from the crew panel → accept → the leader starts the Corner Shop at the van → both appear outside the shop. There should be more guards than solo.
- [ ] One player gets caught → they wait in the cell → the other holds E at the gold lock → both are out, and the caught player has their bag back.
- [ ] Throw a bag at your teammate → "NICE CATCH!".
- [ ] Both players stand on a **quick-match pad** → countdown → heist together.
- [ ] Pick a specialty (rank 5+; for testing, play a few heists or temporarily lower `Specialties.UnlockRank` in `Config/Specialties.luau`).
- [ ] **4 players:** does it feel chaotic in a fun way, or just crowded?
- [ ] Recap: each player sees their share and an "Objectives" bonus if they opened something.

**Please tell me:** what was most fun together, what felt confusing, and whether guards scale too hard or too soft for 2–4 players.

## M4 — What's new

- **The Hub.** Returning players spawn in a bright plaza instead of the old floating platform. It has:
  - a **getaway van for every target**: walk up and press E to start. Locked ones say the rank they need; Bank, Museum and Casino say "COMING SOON" to build anticipation;
  - an **update board** with a live countdown to the next update (Config/LiveOps.UpdateBoard);
  - a **daily board** with today's modifier and a countdown to the next one;
  - a **shop kiosk**.

  The recap now has **PLAY AGAIN**, **SHOP** and **HUB** buttons, and **B** opens the shop anywhere outside a heist.
- **First-time experience** (prompt §11). A brand-new player skips the Hub and is in the Corner Shop **within ~5 seconds**. That first run is tuned to be delightful:
  - the classic layout, no daily modifier and no random event;
  - Officer Snooze **starts fast asleep**, and the loot is worth 30% more;
  - a glowing **golden arrow** plus one-line tips walk them through grab → van → escape, with "HIDE!" if spotted;
  - the first heist always pays **at least $200** and gives **+50 XP**, so the player is guaranteed **rank 2**, gets the free **Donut** gadget, and can buy a **first upgrade**;
  - on the first recap the **SHOP button pulses** ("Spend your cash! ↓").
- **Onboarding funnel** (Joined → HeistStarted → LootGrabbed → Escaped → FirstUpgrade) is now logged **once per player ever** (flags saved in the profile), so the Creator Dashboard funnel shows real new-player drop-off.

## M4 — Try it now

To be treated as a **brand-new player** in Studio, use a fresh save: change `STORE_NAME` in DataService (README §6), or test with saving off (unpublished place).

- [ ] Press Play as a new player: you're in the Corner Shop in a few seconds, Snooze is snoring, and a golden arrow points at loot.
- [ ] Follow the arrow: grab → van → escape. The tips change as you go.
- [ ] On the recap: rank 2, Donut unlocked, the SHOP button is pulsing. Buy Quick Feet.
- [ ] Press HUB: walk around the plaza. Read the update board and today's modifier, and check the Jewelry Store van shows "Rank 4+".
- [ ] Use the Corner Shop van to start a heist. Use the shop kiosk.
- [ ] Rejoin with saving on: you spawn in the Hub, not straight into a heist.

## M3 — What's new

- **Your progress saves.** Cash, XP, rank, upgrades, gadgets, loadout, mastery and lifetime stats are stored in a DataStore with *session locking*: two servers can never overwrite each other. It saves every 60 s, when you leave, and when the server shuts down; failed calls are retried. Old saves are upgraded automatically (versioned migrations).
- **30 ranks** from Rookie I to Legend III. XP comes from finishing heists, stars and cash. Rank-ups pop a big "RANK UP!" and show what unlocked. Cash and Rank appear on the player list.
- **Shop** (the SHOP button on the recap, or **B**):
  - Upgrades: **Quick Feet** (speed), **Bigger Bag** (+2 space), **Soft Shoes** (quieter running), **Steady Hands** (easier mini-games).
  - Gadgets: **🍩 Donut** (free at rank 2), **🐔 Rubber Chicken** (rank 3), **💨 Smoke Bomb** (rank 5).
  - Loadout: 2 slots, a 3rd at rank 6.
- **Gadget bar** in the HUD. Keys **1–4** (or tap) use your loadout. The chicken squeaks and lures guards; smoke makes you invisible inside the cloud.
- **Target Mastery:** stars earned on a target count towards Bronze, Silver, Gold and Platinum. Each tier adds a small cash bonus on that target (titles show on nametags in M7).
- **Rank-locked targets:** the Jewelry Store needs rank 4, and the recap shows 🔒 until then.
- **Next Up panel** now shows XP to the next rank and its unlock, the next upgrade you can afford (or how much more you need), mastery progress, your rest bonus, and missing stars.
- **Rest bonus:** time away gives +5% XP per hour (up to +50%) for your next 3 heists. Never a penalty.
- **Pacing simulation:** `lune run scripts/sim_progression` prints a new player's timeline. A test guarantees something new about every 10 minutes in the first hour; BALANCE.md has the tables. The simulation caught two problems, which are now fixed: rank 2 took 4 heists, and Jewelry Store cash flooded the economy.

## M3 — Try it now

To test **saving** in Studio, first do the two steps in HUMAN_TODO.md (publish once, then enable *Studio Access to API Services*). Without them the game still works, but progress resets and you'll see a "Saving is off" toast.

- [ ] Finish your first heist: you should hit **rank 2**, get the free **Donut** gadget, and be able to afford **Quick Feet I**.
- [ ] Open the **SHOP** from the recap (or press B). Buy an upgrade and check the cash goes down.
- [ ] In the next heist, check the gadget bar shows 🍩, and that a bigger bag / faster legs feel different.
- [ ] Reach rank 3 → buy the **Rubber Chicken** → equip it in Loadout → throw it with **2** and watch guards wander over.
- [ ] Leave and rejoin: cash, rank and upgrades are still there.
- [ ] The Jewelry Store shows 🔒 until rank 4.
- [ ] Rejoin after a while: the Next Up panel shows "Rested: +X% XP".

## M2 — What's new

**Every run is different**
- **Layout variants.** The Corner Shop has three: *Classic*, *Renovation* (the mirror image, with scaffolding and paint) and *Late Night* (sideways aisles, the safe in a corner office). The Jewelry Store has two: *Classic* and *Grand Reopening* (mirrored, plus a showpiece case).
- **Random placements.** Each run picks which loot spots, hiding spots, donuts, disguises and cameras are used, and spreads the guards over different patrol routes (some routes are the same loop walked backwards).
- **Daily modifier**, the same for everyone that UTC day. It shows on the title card, the HUD and the payout:
  - *Lights Out:* dark, and every guard carries a flashlight.
  - *Slippery Floors:* icy floors.
  - *Butterfingers:* dropped bags bounce away.
  - *Double Trouble:* twice the guards and every loot spot.
  - *Tiny Thieves:* everyone shrinks.
  - *Dog Day:* Biscuit the guard dog joins.
  - *Speed Run:* +50% cash if you get the Speedy star.
- **Random events** (about half of runs, at most one):
  - *Shift Change:* a fresh guard walks in.
  - *Power Flicker:* cameras off and the lights stutter.
  - *Pizza Delivery:* every guard goes to eat.
  - *Golden Loot:* announced to the whole server.
  - *The Copycats:* a rival thief steals loot before you do.

**Mini-games** (the server checks every result)
- **Lockpick** for display cases and the locked back door.
- **Safe Crack:** hold ◀ ▶ or A/D to turn the dial; it glows on the right number, then you lock it in. Used for the Corner Shop safe (2 numbers) and the vault (3).
- **Hack:** tap a wire, then its match. Hacking the terminal turns the cameras off for 40 s.
- Failing makes a noise that guards come to check, and you can try again. Everything except Jailbreak has a Give up button. A guard can still catch you while you're working.
- Loot behind a lock stays hidden until it opens, with a "SAFE CRACKED!" / "VAULT OPEN!" moment.

**Disguises.** A janitor outfit (vest, cap and mop) lasts 45 s. Guards and cameras barely notice you while you walk; carrying loot makes them more suspicious, and running blows your cover.

**Jewelry Store** (pick it from the recap)
- 6 glass cases (lockpick), a vault (safe crack), a security terminal (hack), a locked back door (lockpick), and 2–3 sweeping security cameras that set off the alarm.
- Guards: **Sergeant Sharp** (flashlight, sharp eyes, *checks the nearest hiding spot* after searching) and **Donut Dave** (loves donuts from far away).

**Recap.** "Play Again" repeats the same target, and "Try: Jewelry Store" / "Try: Corner Shop" switches. Rank locks arrive in M3.

**Under the hood**
- 67 tests (up from 50), including a new **layout check**. For every variant it checks that guards never walk through walls or props, loot and exits aren't buried in solid parts, and every locked loot spot has a real objective. It caught four routing bugs before you'd ever see them.
- New shared modules: `Logic/Placement`, `Logic/HeistRoll`, `Minigames/Hack`, `Minigames/SafeCrack`, `Util/LayoutKit`.
- New server services: `CameraService`, `EventService`.

## M2 — Try it now

Press **Play** several times in a row. You'll start in the Corner Shop, and the recap lets you switch to the Jewelry Store.

- [ ] **Five runs in a row feel different:** a different layout, different loot spots, different guard routes. The Output window prints the variant and modifier for each heist.
- [ ] The title card shows **today's modifier**. Does it change how you play?
- [ ] Crack the **Corner Shop safe**. Is the dial easy to understand? Is 16 s enough?
- [ ] Put on the **janitor disguise** and walk past a guard, then try running. Does "COVER BLOWN!" feel fair?
- [ ] **Jewelry Store:** watch the cameras' cones sweep. Hack the terminal and enjoy "CAMERAS OFFLINE". Lockpick a case and crack the vault (3 numbers, 22 s).
- [ ] Hide from **Sergeant Sharp**. He opens the nearest hiding spot after searching. Does that feel smart or unfair?
- [ ] Get a **random event** (about every other run). Do Pizza Delivery and the Copycats make you laugh?
- [ ] Is the Jewelry Store too hard compared with the Corner Shop?

**Please tell me:** what felt fun or boring, which mini-game you liked most, and anything that felt unfair.

## Known issues / limits

- Crew invites only reach players **in the same server** (v1). Crew chest numbers sync every 60 seconds, so a goal may pay out a minute after the heist.
- The Armored Truck appears and disappears instantly (no driving animation yet).
- Hot Streak is solo-only for now; co-op heists pay out straight away.
- Raid snapshots refresh every 3 minutes (and when you collect or change defenses), so a raider can occasionally see a slightly old overflow. The defender never loses more than they really have uncollected.
- In a raid, which guard walks which patrol (hall loop or a guard post) is shuffled.
- Statues and carts are moved by the server, so on a laggy connection they can trail slightly behind your character.

- **Slippery Floors** makes the floors look icy, but Roblox characters may barely slide. If it doesn't feel slippery we'll make it a stronger effect.
- **Tiny Thieves** uses `Model:ScaleTo`, which works on standard avatars. Some custom bundles may look odd.
- The Golden Loot announcement only reaches the current server; cross-server announcements are M7.
- No planning/blueprint screen yet (the prompt calls it optional). It's in UPDATE_PLAN.md.
- After about an hour every M3 upgrade is bought and cash piles up; more things to spend on arrive with the hideout (M6) and cosmetics (M7).

## Next steps

- Publish the update (M8 + Hub + M9 + M10 + M11). Create the Premium Heist Pass game pass first (HUMAN_TODO).
- All milestones in the build prompt are done. Next ideas are in UPDATE_PLAN.md → Later (Casino finale, Cops & Robbers, new targets, holiday events, trading).
