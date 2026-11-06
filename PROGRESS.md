# Progress

## Status

| Milestone | State |
|---|---|
| M0 — Setup | ✅ Done |
| M1 — The fun core (Corner Shop, solo) | ✅ Done — ⏸ **waiting for your playtest notes** |
| M2 — Variety | Next |

## M1 — What's in

- **Corner Shop** built from layout data: shop floor, two aisles, fridge, counter with till, back room with a safe, street, alley, getaway van, jail cell. Placeholder blocks; real models are used automatically if you add them to `ReplicatedStorage.Assets`.
- **Auto-start:** you join, and 3 seconds later you're on the street outside the shop. A "Play Again" button on the recap starts a fresh run.
- **Officer Snooze** with the full state machine: Patrol → Suspicious "?" → Search "??" → Chase "!" → Return. He also dozes ("Zzz") at three spots and gets Distracted by a donut. He talks in speech bubbles, and his vision cone on the floor changes colour (yellow, orange, red) and is blocked by walls.
- **Loot:** 9 spots roll items by rarity (Common → Mythic). You grab with E. Bags have weight: heavy bags slow you down and make noise. **Throw** (Q), **drop** (G), and pick up bags. Walking into the van, or *throwing your bag into it*, secures the loot.
- **Noise rings:** sprinting (Shift) and landing bags make noise that guards come to investigate.
- **Hiding:** lockers, cardboard boxes and a big plant. Hiding during a chase breaks it, and if he was right behind you it counts as a **CLOSE CALL!**
- **Donuts:** pick them up in the shop, then throw one (F) near Snooze. He'll walk over and eat it for 6 seconds.
- **Alarm:** when Snooze starts chasing, the alarm goes off. You get a 60-second escape timer, guards speed up, and the screen pulses red.
- **Jail:** when caught, your bag is confiscated and you're put in a cell. A 10-second **Jailbreak** lock-pick (tap when the pick hits the gold zone) gets you out once. Getting caught again fails the heist. Loot already in the van always pays.
- **Recap card:** ESCAPED/BUSTED, three stars popping in (Ghost, Speedy, Greedy), tags (Untouchable, Close Call, NEW BEST), time vs. best, a funny stat, the loot list, and the payout counting up. A **Next Up** panel shows what to try next.
- **Juice:** floating "+$120 Golden Gum", sparkle bursts, rarity call-outs (RARE! … MYTHIC!!!!), "SECURED!", camera shake, big call-outs. Sounds are wired up but silent until you add IDs (ASSETS_NEEDED.md).
- **Mobile:** big RUN / THROW / 🍩 / DROP buttons on touch screens. Prompts work by tapping.
- **Security:** every client request is rate-limited and validated. The server owns bags, loot values, timers and payouts. The Jailbreak result is re-checked on the server from the seed and the tap times.
- **Cash** is shown on the player list (session only — saving arrives in M3).

## M1 — Try it now

Press **Play** in Studio (or `rojo serve` + Connect, then Play).

- [ ] Within ~3 s you're on the street facing the shop. The title card shows, and the HUD shows the timer, IN THE VAN, the star chips and your bag.
- [ ] Sneak in and watch Snooze's yellow cone. Step into it: does "?" give you enough time to duck out before "!"?
- [ ] Grab loot (E). Does the floating text and sparkle feel good? Can you find something Rare or better?
- [ ] Fill the bag. Do you feel slower? Throw it (Q) toward the van from the doorway. Does it secure when it lands near the van?
- [ ] Sprint (Shift) near Snooze: do the noise rings and him turning to look make sense?
- [ ] Grab a donut (break-room table or counter) and throw it (F) near Snooze. Does he go eat it?
- [ ] Let him chase you, then jump into a locker or box at the last second. Do you get **CLOSE CALL!**?
- [ ] Get caught. Does the Jailbreak lock-pick feel fair at 10 seconds? (Click, tap, Space or gamepad A)
- [ ] Escape at the van (E). Do the recap stars, payout count-up and Next Up make you want to hit **Play Again**?
- [ ] **Multi-client:** Test → Clients and Servers → 2 Players. Each player gets their own shop (co-op comes in M5).

**Please tell me:** what was fun, what was boring or confusing, whether Snooze feels too easy or too hard, and whether runs feel too long or too short.

## Known issues / limits (by design for M1)

- One layout, the same loot spots every run, and no daily modifier yet: that's M2 (variety).
- Cash resets when you leave: saving is M3.
- No sounds until IDs are added to `Config/Sounds.luau`.
- Players each get their own heist; parties and teammate rescue are M5.
- Guards have no walk animation (placeholder rig).
- Workspace streaming is turned off for now (see DESIGN_NOTES D12).

## Next steps

- After your playtest notes: tune M1, then **M2 — Variety** (layout variants, random placements and events, daily modifier, lockpick/hack/safe mini-games, disguises, the Jewelry Store with cameras and Sergeant Sharp).
