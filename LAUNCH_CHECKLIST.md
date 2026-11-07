# Soft Launch Checklist (after M7)

Work through this before inviting real players. Items marked 👤 only you can do; the rest are already done in code but should be checked once in a published game.

## 0. Already handled in code (production pass)

- [x] Studio-only test helpers (`StudioStartInHub`, `StudioDemo`, `StudioPreview`) only work in Studio — live servers use the real FTUE, live clocks and season dates.
- [x] Saves: session-locked, autosave every 60 s, saved on leave and server shutdown, versioned with migrations.
- [x] Every client request is rate-limited and validated on the server; mini-games and the chase are replayed on the server.
- [x] Cross-player money (likes, raids, crew chests) goes through inboxes/ledgers, never another player's save. Trades are atomic in one server.
- [x] Default sounds (Roblox built-ins), touch + gamepad controls, gamepad Y opens the menu.
- [x] Robux only buys cosmetics (premium Heist Pass); no paid randomness anywhere.

## 1. Publish and settings 👤

- [ ] File → **Publish to Roblox** (or update the existing experience).
- [ ] Game Settings → Security → **Enable Studio Access to API Services** (for testing saves).
- [ ] Game Settings → Permissions: start **private** or friends-only for the soft launch.
- [ ] Experience Questionnaire filled in (maturity rating — cartoon, no violence).
- [ ] Max players per server: **12** (4-player crews, lively Hub).
- [ ] Streaming: the place file has `StreamingEnabled = false` (DESIGN_NOTES D12). Keep it for launch.

## 2. Things to create on the Creator Dashboard 👤

- [ ] **Game icon** (512×512) and 2–3 **thumbnails** (Hub, a chase, the recap card).
- [ ] **Badges** for the achievements you want as badges → paste each badge id into `src/shared/Config/Achievements.luau` (`badgeId = 0` → your id).
- [ ] A **Roblox group** → paste its id into `src/shared/Config/Community.luau` (`GroupId`) to turn on the +10% group cash bonus.
- [ ] **Codes** for your launch posts → `src/shared/Config/Codes.luau` (set expiry dates).
- [ ] Sounds from ASSETS_NEEDED.md → `src/shared/Config/Sounds.luau` (the game is silent without them).

## 3. Play-check in the published game

- [ ] A brand-new account: in the Corner Shop within ~5 s, the arrow guides, rank 2 + Donut after the first run, the SHOP pulses.
- [ ] Two accounts: trade a trophy, then rejoin both — the trade is still there (saved).
- [ ] Join a friend from their profile → Friend Bonus for both.
- [ ] Rejoin: cash, rank, upgrades, trophies, contracts and crew jobs are still there (saving works).
- [ ] Join from two devices quickly (server hop): no lost progress (session locking).
- [ ] Phone: touch buttons, mini-games, menus readable (Studio → Test → Device emulator too).
- [ ] 4 players: a crew heist, a rescue, a bag catch, a quick-match pad.
- [ ] Mythic or Platinum moment → the 🌍 announcement shows in a second server.
- [ ] Weekly board shows names; Hall of Fame statues appear the Monday after launch.
- [ ] A code redeems once and then says "already used".

## 4. Watch the numbers (Creator Dashboard → Analytics)

- [ ] **Onboarding funnel**: Joined → HeistStarted → LootGrabbed → Escaped → FirstUpgrade → Day1RewardClaimed → CrewJobSent. Look for the biggest drop.
- [ ] **Retention** D1 / D7 (needs a few days of players).
- [ ] **Economy**: where cash comes from (Gameplay, Daily, Contract, Hideout, CrewJob) vs. where it goes (Shop, Hideout, Crew).
- [ ] **Custom events**: `HeistResult` by target, party size and fail reason — is one target too hard?

## 5. Safety

- [ ] Only use Toolbox models you've checked (see the "Yuji" backdoor found during testing): no hidden scripts inside clothing or accessories.
- [ ] Nothing in the game uses `require(<number>)` or `HttpService` (search the place before publishing).
- [ ] Player-written text: crew names and tags (M8) go through `TextService` filtering and are refused if the filter changes them. Codes are never shown to others.

## 6. After launch

- Ship an update roughly every week (M8 → M11 in UPDATE_PLAN.md); the update board countdown lives in `Config/LiveOps.luau`.
- Keep the daily modifier, Hot Target and contracts fresh — they're already automatic.
