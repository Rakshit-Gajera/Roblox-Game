# Human TODO

Things only you (the owner) can do. I'll add to this as milestones land. Tick them off as you go.

## Now (M0–M1)

- [ ] Install Rokit, run `rokit install`, run `rojo plugin install` (README §1).
- [ ] Connect Studio with `rojo serve` and press Play. Check the Output window shows "Server ready" and "Client ready".
- [ ] If you use your own place file (not one made with `rojo build`): select **Workspace** in Explorer and turn **StreamingEnabled** off in Properties (see DESIGN_NOTES D12).
- [x] **Playtest M1** — done (Jailbreak raised to 15 s).
- [ ] **Playtest M2** (PROGRESS.md → Try it now): play 5+ runs, try the Jewelry Store from the recap.
- [ ] (Optional) Pick sounds from the Creator Store and paste IDs into `src/shared/Config/Sounds.luau` (see ASSETS_NEEDED.md). The game works without them, but sounds add a lot of fun.

## Now — M5 playtest with friends

- [ ] Test with **2 and 4 players** in Studio (Test → Clients and Servers), and if you can, with real friends in a published private server. Note what was fun, confusing, too hard or too easy.

## Now — to test saving (M3)

- [ ] Publish the place to Roblox once (File → Publish to Roblox). Saving only works in published games.
- [ ] In Studio: **Home → Game Settings → Security → Enable Studio Access to API Services** → On. This lets play tests use DataStores.

## Before soft launch (M7) — see LAUNCH_CHECKLIST.md for the full list

- [ ] Create the Roblox **group** for the game (for the +10% group bonus) and send me the group ID.
- [ ] Create **badges** (Creator Dashboard → your experience → Associated Items → Badges). I'll list which ones and their names.
- [ ] Make a game icon and thumbnails.
- [ ] Fill in the experience questionnaire (maturity rating) on the Creator Dashboard.

## M8 — before publishing the update

- [ ] Playtest **PROGRESS.md → M8 Try it now** (truck, train, Weekly tab, Big Score van, a crew with 2 players, the Bank).
- [ ] Check the update board text and date in `Config/LiveOps.luau` (`UpdateBoard`) — it's what players see in the Hub.
- [ ] (Optional) Try a LiveOps override from the command bar (README §8) on your published place.

## M9 — playtest

- [ ] PROGRESS.md → **M9 Try it now** (chase, Hot Streak, Museum lasers and statues). Tell me if the chase feels too easy or hard, and whether 20 s is the right length.

## M10 — Season 1

- [ ] Create the **Premium Heist Pass** game pass (Creator Dashboard → your experience → Monetization → Passes). Suggested price ~199 Robux; describe it as **cosmetics only**. Paste its id into `premiumGamePassId` in `src/shared/Config/Season.luau`.
- [ ] Check the season dates in `Config/Season.luau` (`starts` / `ends`, UTC) fit your publishing plan.
- [ ] `StudioPreview = true` only affects Studio (season always on, all chapters open). Live servers always use the real dates.
- [ ] (Optional) Experience notifications: the opt-in button works once your experience is eligible; *sending* "new chapter" notifications needs an Open Cloud API key and a notification template on the Creator Dashboard. Tell me when it's set up and I'll add the sender.

## M11 — playtest

- [ ] PROGRESS.md → **M11 Try it now** (Copycats raid, a 2-player raid, revenge). Raids need **published** DataStores to work across servers; in Studio they work within one server.

## Later

- [ ] Set up Roblox experience notifications (M10), if available to your account.
