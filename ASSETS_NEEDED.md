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

## Added in M2

| Name (ReplicatedStorage.Assets) | Description | Placeholder size (studs) |
|---|---|---|
| Safe | Small safe with a dial on its **−X** side. A part named **Door** disappears when cracked | 3 × 3.5 × 3 |
| Vault | Big walk-in-style vault front, dial on **−X**; part named **Door** opens | 5 × 5 × 4 |
| DisplayCase | Jewelry case; a part named **Lid** (glass) disappears when picked | 4 × 3.5 × 2.6 (+ lid) |
| Terminal | Security computer, screen facing **−Z** | 2 × 3 × 1.2 |
| LockedDoor | Back door; the whole model disappears when unlocked | 5 × 10 × 0.8 |
| DisguiseRack | Coat stand with janitor overalls | ~2 × 6 × 1 |
| JewelCounter, Pedestal, Desk | Jewelry Store furniture | see layout |
| ShelfLong, FridgeLong | Late Night variant's sideways shelves/fridge | 28 × 6 × 3 / 18 × 8 × 2 |
| Scaffold, PaintCans | Renovation variant clutter | see layout |

## Added in M4 (Hub)

| Name | Description |
|---|---|
| GetawayVan | (already listed) — also used for the Hub vans |
| HubFountain, ShopKiosk | Optional nicer models for the plaza (placeholders are built in code) |
| Game logo | A "LOOT LEGENDS" logo decal for the big Hub sign |

## Added in M8 (Bank, Golden Train, live events)

| Name (ReplicatedStorage.Assets) | Description | Placeholder size (studs) |
|---|---|---|
| TellerCounter | Bank teller counter (green marble/wood) | 17 × 3.5 × 3 |
| CashCart | Small metal cart with cash bundles | 3 × 2 × 2 |
| Bench | Lobby / platform bench | 6 × 2 × 2 |
| DepositBox | Wall of safe-deposit boxes; a part named **Door** opens, front faces **+Z** | 3 × 3 × 1 |
| TimedVault | Round bank-vault door; the whole model disappears when the drill finishes | 6 × 10 × 1 |
| Crate | Wooden cargo crate (Golden Train) | 3 × 3 × 2.6 |
| Train carriage art | Optional: nicer walls/roof for the train (the layout uses plain red walls) | — |

Sounds worth adding for M8: a **drill** loop, a **train whistle**, a **truck horn**, a **cash-bag grab** (CashSecured is reused).

## Added in M10 (Season 1)

| What | Notes |
|---|---|
| The Fox portrait | A fox in a mask (decal). The story panel uses 🦊 for now |
| Copycat portrait | A cat burglar (decal). Uses 🐱 for now |
| Season key art | For the thumbnail and the Season tab header |
| Golden Vault sign | Optional nicer sign; the gold recolour is automatic |

## Added in M9 (Museum, Getaway Chase)

| Name (ReplicatedStorage.Assets) | Description | Placeholder size (studs) |
|---|---|---|
| GoldenPharaoh | Gold pharaoh statue (one **Part/MeshPart**; it's moved as one piece) | 3 × 6 × 3 |
| MarbleBust | White marble bust (one Part/MeshPart) | 2.5 × 4 × 2.5 |
| ExhibitStand | Museum display stand | 2 × 3 × 2 |
| TicketDesk, DinoSkeleton, Obelisk | Museum props | see layout |

Sounds worth adding for M9: a **laser zap**, a **police siren** (chase), **engine/skid**, a **statue thud**.

## Added in the Hub update

| Name | Description |
|---|---|
| Pigeon (optional) | Small pigeon model; the client uses grey balls for now |
| A "boing" sound | For jump pads (UiClick is reused). Add it as `Boing` in Config/Sounds and tell me |
| Dance music | A looping track for the dance floor (optional) |

More sounds worth adding: a safe-dial **click** (LockpickTick), a **vault opening** (JailDoor is reused for now), a **dog bark** (GuardAlert is reused), a **pizza box** thump.
