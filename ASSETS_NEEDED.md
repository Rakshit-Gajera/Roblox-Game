# Assets Needed

Everything works with placeholders. These make it look and sound great.

- **Models:** put a Model in **ReplicatedStorage → Assets** with the exact name below. It replaces the placeholder at the same spot (size it to roughly match). Save your place file afterwards.
- **Sounds:** find them in the Creator Store (Toolbox → Audio), copy the asset ID, and paste it into `src/shared/Config/Sounds.luau` as `"rbxassetid://123..."`.

All art must be original or free to use, with no real brands or logos. Keep the style bright and cartoony.

## Sounds (`Config/Sounds.luau`)

| Key | What it should sound like |
|---|---|
| MusicSneak | Light, plucky "sneaky caper" loop (pizzicato strings, soft bass) |
| MusicChase | Fast, silly chase loop (brass, drums) |
| LootGrab | Small "bloop" or coin pickup |
| LootGrabRare | Shinier sparkle + chime |
| BagThrow | Whoosh |
| BagLand | Soft thud with a jingle of coins |
| CashSecured | Cash register "ka-ching!" |
| DonutThrow | Light whoosh / boing |
| HideIn / HideOut | Locker door clunk / cardboard rustle |
| GuardHuh | Short cartoon "Huh?" sting |
| GuardAlert | "!" alert sting |
| GuardSnore | Soft snore loop |
| GuardMunch | Munching / nom nom |
| Caught | Cartoon whistle + "bonk" |
| Alarm | Cartoon alarm bell (not too harsh) |
| CloseCall | Heartbeat thump + whoosh |
| StarPop | Bright pop or chime |
| CashCount | Rapid coin-counting ticks |
| LockpickTick / Hit / Miss | Click / satisfying clunk / buzzer |
| JailDoor | Cell door creak + slam |
| UiClick | Soft button click |

## Models (`ReplicatedStorage.Assets`)

| Name | Description | Placeholder size (studs) |
|---|---|---|
| GetawayVan | Cartoon van, side door open toward the shop | ~9 × 7 × 20 |
| Shelf | Store shelf full of colourful snacks | 3 × 6 × 18 |
| Fridge | Glass-door drinks fridge | 2 × 8 × 14 |
| Counter | Shop counter | 14 × 3.5 × 3 |
| Register | Cash register | 2 × 1.4 × 1.6 |
| Safe | Small back-room safe | 3 × 3.5 × 3 |
| Crate, Table, Chair, Dumpster | Back-room and alley props | see layout |
| Locker / Box / Plant | Hiding spots (Model with one main part) | 3×7×3 / 4×3.5×4 / 5-wide plant |
| Loot_<ItemId> | A single **Part** per loot item, e.g. `Loot_GoldenToaster` | ~1–2 |

## Icons (later)

- Game icon (512×512) and thumbnails (1920×1080) — see HUMAN_TODO.md.
- Rarity gem icons and gadget icons (M3).
