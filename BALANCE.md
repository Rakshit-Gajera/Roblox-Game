# Balance

All numbers come from `src/shared/Config`. This file explains them; if they disagree, the config wins and this file needs updating. The tables below were generated from the config and the pacing simulation.

**Check pacing yourself:** `lune run scripts/sim_progression` prints a new player's simulated timeline (add minutes and a seed: `lune run scripts/sim_progression 120 3`). The test `tests/pacing.spec.luau` fails if something stops unlocking every ~10 minutes in the first hour.

## Payout formula

```
payout = baseLoot × targetMultiplier × modifierMultiplier
         × (1 + 0.2 × (partySize − 1))     -- crew bonus
         × (1 + 0.15 × stars)              -- grade bonus
         × (1 + min(0.05 × infamy, 0.5))   -- infamy bonus
         × dailyBonus                      -- first win ×2, Hot Target ×2 (M6)
         × (1 + masteryBonus)              -- Bronze 2% · Silver 4% · Gold 7% · Platinum 10% on that target
```

## XP per heist

`XP = 40 + 20 × stars + 0.03 × cash earned`. A failed heist gives 40% of that. The **rest bonus** adds 5% per hour offline (max +50%) to your next 3 heists.

Typical: a 2-star Corner Shop run (~$600) gives ~98 XP; a 2-star Jewelry Store run (~$2,000) gives ~140 XP.

## Ranks

| Rank | Name | XP to next | Total XP to reach | Unlocks |
|---|---|---|---|---|
| 1 | Rookie I | 60 | 0 |  |
| 2 | Rookie II | 110 | 60 | Gadget:Donut, Upgrade:Shop |
| 3 | Rookie III | 170 | 170 | Gadget:RubberChicken |
| 4 | Rookie IV | 230 | 340 | Target:JewelryStore |
| 5 | Pickpocket I | 290 | 570 | Gadget:SmokeBomb, Specialty:Choose |
| 6 | Pickpocket II | 360 | 860 | LoadoutSlot:3 |
| 7 | Pickpocket III | 440 | 1220 |  |
| 8 | Pickpocket IV | 520 | 1660 | Gadget:CardboardBox |
| 9 | Burglar I | 610 | 2180 |  |
| 10 | Burglar II | 720 | 2790 | Target:Bank, Gadget:EMP |
| 11 | Burglar III | 840 | 3510 |  |
| 12 | Burglar IV | 970 | 4350 | Gadget:DisguiseKit |
| 13 | Safecracker I | 1130 | 5320 |  |
| 14 | Safecracker II | 1320 | 6450 | LoadoutSlot:4, Gadget:GrappleHook |
| 15 | Safecracker III | 1530 | 7770 |  |
| 16 | Safecracker IV | 1780 | 9300 | Target:Museum |
| 17 | Safecracker V | 2090 | 11080 |  |
| 18 | Vault Breaker I | 2440 | 13170 | Gadget:Drone |
| 19 | Vault Breaker II | 2870 | 15610 |  |
| 20 | Vault Breaker III | 3380 | 18480 |  |
| 21 | Vault Breaker IV | 4000 | 21860 |  |
| 22 | Vault Breaker V | 4750 | 25860 | Cosmetic:VaultBreakerTrail |
| 23 | Master Thief I | 5650 | 30610 |  |
| 24 | Master Thief II | 6730 | 36260 |  |
| 25 | Master Thief III | 8050 | 42990 |  |
| 26 | Master Thief IV | 9650 | 51040 |  |
| 27 | Master Thief V | 11600 | 60690 | Cosmetic:MasterThiefAura |
| 28 | Legend I | 13960 | 72290 |  |
| 29 | Legend II | 16830 | 86250 |  |
| 30 | Legend III | — | 103080 | Prestige:GoLegendary |

## Upgrades

| Upgrade | Unlock rank | Level costs | Effect per level |
|---|---|---|---|
| Quick Feet (Speed) | 2 | $150 → $400 → $1000 → $2400 → $5000 | Walk and run 4% faster per level. |
| Bigger Bag (Capacity) | 2 | $200 → $500 → $1200 → $2800 → $5500 | +2 bag space per level. |
| Soft Shoes (Quiet) | 3 | $250 → $700 → $1800 → $4000 | Running makes 12% less noise per level. |
| Steady Hands (Assist) | 4 | $300 → $1000 → $3000 | Mini-games get bigger sweet spots and more time. |

## Time to reach a rank (simulation)

Average of 20 simulated players: 3.5 minutes per heist, 85% success, ~1.6 stars, buying the cheapest thing they can afford. Later ranks will come faster once the Bank and Museum arrive (M8–M9), because they pay more.

| Reach rank | Average time (minutes) |
|---|---|
| 2 | 4 |
| 3 | 8 |
| 4 | 15 |
| 5 | 23 |
| 6 | 32 |
| 8 | 54 |
| 10 | 87 |
| 12 | 131 |
| 15 | 228 |

**Pacing goal check (first hour):** something new (rank-up, gadget or upgrade) about every 3–10 minutes, with rank 2 after the first heist. From rank 8 on, rank-ups come every ~15–25 minutes, matching the "20–30 minutes later" goal.

## Known gaps

- After ~60–70 minutes every M3 upgrade is bought and cash piles up. More cash sinks arrive with the hideout and Gadget Lab (M6) and cosmetics (M7), so this is expected for now.

## Corner Shop

Loot spots and typical values. A spot rolls a rarity first (weights below × the spot's boost^(order−1)), then an item.

| Rarity | Base weight | Example items (value / weight) |
|---|---|---|
| Common | 70 | Register Cash 60/1 · Tip Jar 25/1 · Fancy Cheese 40/2 · Gummy Tub 30/2 · Scratch Cards 45/1 |
| Rare | 22 | Golden Gum 120/1 · Mystery Soda Crate 140/3 |
| Epic | 6.5 | Lucky Cat Statue 320/3 · Ancient Coin 360/1 |
| Legendary | 1.3 | Diamond Donut 900/2 |
| Mythic | 0.05 | The Golden Toaster 2500/4 |

- Bag capacity: 10 weight units (+2 per Bigger Bag level). A full bag moves 35% slower.
- Greedy star: secure 60% of the loot value that spawned.
- Back-room safe: rarity boost 2 → about 70% Epic, 27% Legendary, 2% Mythic.

## Jewelry Store

- Target multiplier **×1.25** (lowered from 1.6 in M3: the simulation showed cash piling up far faster than anything to buy).
- Loot: 6 cases (Common–Legendary jewelry), 2 vault spots (Gold Bar 300 → Moonstone Egg 4000), register, windows, office. A typical run spawns ~$1,800–2,600 before the multiplier.
- Greedy star: 60% of spawned value.
- Mini-game difficulty (Config/Heist.Objectives): cases 2 pins / 9 s, back door 3 pins / 11 s, Corner Shop safe 2 numbers / 16 s, vault 3 numbers / 22 s, terminal 4 wires / 14 s. **Steady Hands** adds +15% time and sweet-spot size per level.

## Bank (M8)

- Rank **10**, target multiplier **×1.5** (see DESIGN_NOTES D53), 3 guards (Sergeant Sharp carries the keycard, Donut Dave, Snooze), par time 5:00, escape time 55 s.
- Loot: teller counters and carts (Stack of Cash 120, Bank Bag 160, Bearer Bonds 300), office (Petty Cash, Gold Pen), 3 deposit boxes (Bearer Bonds, Grandma's Jewels 750, the Upside-Down Stamp 1,900), vault ×4 (Gold Bar 300, Pouch of Diamonds 650, the Stamp, **the Founder's Diamond 6,500 Mythic**). 12–14 of 15 spots used.
- Deposit boxes: 2 pins / 8 s. Vault: keycard + 15 s drill, noise radius 24 every 3 s.

## Golden Train (M8 live event)

- Every 2 h at :30 past even UTC hours, open 10 min; rank 3+; multiplier **×2**; 2 guards (Sharp, Dave).
- Loot (tag `train`): Gold Bar 300, Golden Ingot 750, Gold Bullion Crate 1,800, the Golden Whistle 5,000 Mythic. 2 display cases, 5 crates, a gold vault (3-number safe crack), a mail cart. 8–10 of 10 spots used.
- Counts as a "live event" for weekly challenges.

## Weekly loop and live events (M8)

| System | Numbers |
|---|---|
| Weekly challenges | 5/week from 10 kinds (Bank and Big Score ones need the rank). Typical reward $1,000–2,000 + ~300–500 XP each |
| All 5 done | $2,500 + 600 XP + 2 safe keys |
| Big Score | Target ×(2–2.5) on top of the normal payout; first escape/week +$1,000 + 250 XP |
| Armored Truck | every 15 min, 60 s, 14 bags, 3 per player, $60 + $12 × rank per bag (rank 10: $180, so ≤ $540 per truck) |
| Weekend | 1.5× XP Sat–Sun UTC (stacks with scheduled events) |
| Crews | create $2,500 (rank 3), max 8 members; chest goals $10k / $30k / $75k / $150k pay $400 / $900 / $2,000 / $4,000 + XP to every member |

## Museum (M9)

- Rank **16**, multiplier **×1.6**, guards Sergeant Sharp, **Biscuit**, Donut Dave; par 6:00; escape 55 s.
- Loot: stands (Tiny Painting 140, Dino Tooth 170, Ancient Vase 380, Golden Scarab 420, Fossil Dino Egg 900), gem cases (Ruby Skull 1,000, Golden Mask 2,400, **Moon Diamond 8,000 Mythic** — boost ×3 in the centre case), statues (Marble Bust 1,200, Golden Pharaoh 3,500; carried, not bagged). 13–15 of 17 spots.
- Lasers: arch 2.4 s on every 4 s, wing doors 3 of 5 s, office door 1.5 of 3 s, a sweep with a 6 s period (always on). Trip cooldown 3 s.
- Heavy: cart ×0.65 speed, team lift ×0.75 (crewmate within 14 studs, 2 s grace).

## Getaway Chase and Hot Streak (M9)

| | |
|---|---|
| Chase | 20 s, 3 lanes, a row every 0.95–1.45 s; 30% cash, 15% ramp, else 1–2 blocked lanes (never all) |
| Chase payout | +3% per bag, −6% per crash, clamped ×0.8–×1.3 (Driver: first crash free) |
| Hot Streak | pot multiplier ×1 / 1.2 / 1.4 / 1.6 / 1.8 for 1–5 heists; busted keeps 50% (no multiplier); auto-bank after 90 s idle |

## Season 1 Heist Pass (M10)

| | |
|---|---|
| Tiers | 40 × 1,000 pass XP |
| Pass XP | escape 40 · daily contract 150 · weekly challenge 400 (+800 all five) · story contract 500–1,000 |
| Typical pace | an active player (3 contracts/day, 5 weekly, ~10 escapes/day) earns ~6,000 per week → tier 40 around week 7 of 8 |
| Free cash | $165 at tier 1 rising to $750 at tier 40 (≈ $18,000 total), plus 8 safe keys and 24 Donut charges |
| Story | 12 contracts ($200–600 each) + 6 chapter rewards ($500–2,000) |
| Golden Vault | rank 4, cash ×1.4 (Bank layout, Bank loot) |

## Hideout Raids (M11)

| | |
|---|---|
| Unlock | rank 8 (raid and be raided) |
| Take | 20% of uncollected Trophy Hall earnings, max $2,500, min $100 to be listed |
| Shield | 8 h after any raid on you |
| Defenses | Laser Grid $1,200 · Alarm Mat $600 · Sticky Floor $800 · Dave's Post $1,500 · Biscuit's Kennel $3,000 (rank 12) · Sharp's Post $5,000 (rank 16); max 3 posts |
| Defend reward | $200 + 60 XP when your defenses catch a thief |
| Copycats' vault | $150 + $25 × rank (max $2,500), every 30 min |
| Cooldown | 2 min between your raids; matchmaking within 10 ranks (revenge: any) |

## Pets, prestige, social (production pass)

| Pet | How | Base bonus (level 10) |
|---|---|---|
| Sneaky Rat | $2,000 | +2% cash (4.7%) |
| Lookout Pigeon | $3,500 | +3% XP (7.1%) |
| Alley Cat | $6,000, rank 4 | +3% cash (7.1%) |
| Night Owl | $9,000, rank 8 | +5% XP (11.8%) |
| Bandit Raccoon | $15,000, rank 12 | +5% cash (11.8%) |
| Mini Biscuit | rank 5 | +3% XP |
| Vault Turtle | rank 15 | +4% cash |
| Golden Fox Cub | Season 1 tier 25 (untradeable) | +4% cash, +4% XP |
| Legend Dragon | Go Legendary (untradeable) | +6% cash, +3% XP |

- Pet level: +1 every 5 escapes, max 10; bonus × (1 + 0.15 × (level − 1)).
- Go Legendary: Infamy +1 → +5% cash each (cap +50%, Economy.InfamyBonusCap).
- Friend Bonus: $150 + 50 XP to both, once per friend per day. Van paint: $3,000–5,000.
- Trading: 30 trades/day, 20 s cooldown, max 8 items per side.

## Daily modifiers (cash ×)

Lights Out 1.2 · Slippery Floors 1.15 · Butterfingers 1.15 · Double Trouble 1.0 (but every loot spot, each worth ×1.5) · Tiny Thieves 1.1 · Dog Day 1.25 · Speed Run 1.0 (+50% with the Speedy star).

## Daily loop (M6)

| System | Numbers |
|---|---|
| Calendar | $150 · $250 · 3 Donut charges · $400 · 1 safe key · $600 · $1,000 + 2 keys |
| Contracts | 3/day, ~$300–450 + ~100 XP each (reward scales with the amount asked); 1 free reroll |
| First win / Hot Target | ×2 payout each (they stack: ×4 on a first win at the Hot Target) |
| Mystery Safe | $150 40% · $400 25% · 3 Donuts 15% · 150 XP 12% · $1,500 6% · $5,000 2% |
| Comeback (3+ days away) | $750 + 1 safe key |
| Trophy Hall | Rare $25/h · Epic $60/h · Legendary $150/h · Mythic $400/h; 3/5/8/12 slots; storage = 8 h of income |
| Room upgrades | Trophy Hall $1,500 / $4,000 / $10,000 · Gadget Lab $2,500 / $7,000 · Crew Lounge $1,200 / $3,500 / $9,000 |
| Crew jobs | 30 min $80–160 · 2 h $300–550 · 8 h $1,200–2,000 (+charge/trophy chances); hires $1,500 / $3,500 / $6,000 |

These are new cash *sinks* (rooms, hires, crafting) as well as sources, which helps with the "cash piles up after an hour" gap noted in M3.

## Gadgets (M3)

| Gadget | Rank | Price | Uses per heist | Effect |
|---|---|---|---|---|
| 🍩 Donut | 2 | free | 3 | Thrown; the nearest donut-loving guard eats it (6 s for Snooze) |
| 🐔 Rubber Chicken | 3 | $300 | 2 | Squeaks every 1.5 s for 7 s; guards within 28 studs come to look |
| 💨 Smoke Bomb | 5 | $600 | 2 | 9-stud cloud for 6 s; nobody inside can be seen |
