# Balance

All numbers come from `src/shared/Config`. This file explains them; if they disagree, the config wins and this file needs updating.

## Payout formula

```
payout = baseLoot × targetMultiplier × modifierMultiplier
         × (1 + 0.2 × (partySize − 1))     -- crew bonus
         × (1 + 0.15 × stars)              -- grade bonus
         × (1 + min(0.05 × infamy, 0.5))   -- infamy bonus
         × dailyBonus                      -- first win ×2, Hot Target ×2
```

## Corner Shop (M1)

Loot spots and typical values. A spot rolls a rarity first (weights below × the spot's boost^(order−1)), then an item.

| Rarity | Base weight | Example items (value / weight) |
|---|---|---|
| Common | 70 | Register Cash 60/1 · Tip Jar 25/1 · Fancy Cheese 40/2 · Gummy Tub 30/2 · Scratch Cards 45/1 |
| Rare | 22 | Golden Gum 120/1 · Mystery Soda Crate 140/3 |
| Epic | 6.5 | Lucky Cat Statue 320/3 · Ancient Coin 360/1 |
| Legendary | 1.3 | Diamond Donut 900/2 |
| Mythic | 0.2 | The Golden Toaster 2500/4 |

- Bag capacity: 10 weight units. A full bag moves 35% slower.
- Greedy star: secure 60% of the loot value that spawned.
- 9 loot spots; a typical spawn totals ~$500–800 (safe and storage spots carry most of the upside). Greedy = 60% of that, so it usually takes 2 van trips or a throw.
- Back-room safe: rarity boost 2 → about 70% Epic, 27% Legendary, 2% Mythic.
- Typical solo payout: ~$300–600 before stars; 3 stars ×1.45.

## Ranks

XP to the next rank = `round(120 × 1.16^(rank−1), tens)`: 120, 140, 160, 190, 220 … rank 29 → ~7,660. Full table and time-to-unlock will be added with M3, together with a Lune progression simulation.

## Pacing goals

- Early game: something unlocks every **5–10 minutes**.
- Later: every **20–30 minutes**.
