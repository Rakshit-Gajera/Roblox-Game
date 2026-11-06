# Progress

## Status

| Milestone | State |
|---|---|
| M0 — Setup | ✅ Done |
| M1 — The fun core (Corner Shop, solo) | ✅ Done (playtested: "everything works", Jailbreak raised to 15 s) |
| M2 — Variety | ✅ Done (playtested: "all good") |
| M3 — Progression and saving | ✅ Done |
| M4 — Hub and first-time experience | ✅ Done |
| M5 — Co-op | Next (then ⏸ playtest with friends) |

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

- **Slippery Floors** makes the floors look icy, but Roblox characters may barely slide. If it doesn't feel slippery we'll make it a stronger effect.
- **Tiny Thieves** uses `Model:ScaleTo`, which works on standard avatars. Some custom bundles may look odd.
- The Golden Loot announcement only reaches the current server; cross-server announcements are M7.
- No planning/blueprint screen yet (the prompt calls it optional). It's in UPDATE_PLAN.md.
- After about an hour every M3 upgrade is bought and cash piles up; more things to spend on arrive with the hideout (M6) and cosmetics (M7).
- Specialties (unlocked at rank 5) arrive with co-op in M5.

## Next steps

- **M5 — Co-op:** parties (invite, join friends, quick-match pads), difficulty scaling, specialties, rescuing jailed teammates, bag passing, loot split, and co-op/friends bonuses. Then ⏸ a playtest with friends.
