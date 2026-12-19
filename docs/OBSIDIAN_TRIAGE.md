# Obsidian Triage (historical)

**RETIRED on the shared-UI feature branch.** The material below describes the
former implementation, not active functionality. Triage modules, Settings,
tooltip sections and integrations are removed; historical SavedVariables are
preserved without a destructive migration. Automatic grey selling is blocked
pending verified replacement safety checks. See `SHARED_UI_INTEGRATION_REPORT.md`.

Obsidian Triage remains presentation-only by default. It does not move, sell,
destroy, disenchant, or transfer items unless an existing user-enabled action
such as Enhanced QoL merchant selling explicitly calls the shared safety check.

## SavedVariables

Existing keys remain unchanged:

- `ArmoryPrototypeDB.triage.manual`
- `ArmoryPrototypeDB.triage.protected`

The non-destructive schema uses:

- `notes`
- `preferences`
- `decisions`
- `questCache`
- `professionCache`
- `collectionCache`
- `economyCache`
- `reservations`

Decision history is capped at 100 entries. Notes are account-wide and are not
part of profile snapshots.

## Quest intelligence

Retail quest title, active status, completion status, repeatability, and objective
text are read through `C_QuestLog` APIs. An item-to-quest mapping uses a
versioned, local `questCache.associations` interface. Live objective text is
used as a low-confidence hint only.

Armory does not claim a comprehensive item-to-quest database. Quest associations
must be registered by a verified mapping source or discovered in active objective
text. A completed quest is never treated as disposable evidence.

## Profession intelligence

Character captures store each profession name and skill level, when available,
plus recipes and reagents exposed by `C_TradeSkillUI` while its data is available.
Incomplete scans preserve the previous known-recipe cache rather than replacing it
with an empty result.

## Collections

Live transmog, mount, toy, and pet APIs are queried conservatively. Cached
collection status is never presented as a live account-wide answer.

## Economy

Auctionator remains optional. Armory calls only the public
`Auctionator.API.v1.GetAuctionPriceByItemID` or
`Auctionator.API.v1.GetAuctionPriceByItemLink` functions. Missing prices,
unknown eligibility, and missing providers remain REVIEW or non-AUCTION results.
No fees or deposits are invented.

## Retail validation limits

The in-game UI, API availability, and all live item metadata require Retail
validation. This repository's Lua tests establish mocked source behavior only.

## Audit corrections

- Equipment-set membership is resolved from `C_EquipmentSet.GetItemLocations`
  and location unpacking. Unavailable set location data does not mark
  unrelated equipment as protected.
- Pet status uses `C_PetJournal.GetNumCollectedInfo` after resolving the species
  with `C_PetJournal.GetPetInfoByItemID`. Missing ownership data remains UNKNOWN.
- Account counts and profession reagent matches use revision/indexed caches.
  Inventory and bank revisions invalidate account counts; profession updates
  invalidate the profession item index.
- Inventory slot tooltip Triage hooks are installed once by `makeSlot`. Refreshes
  update `b.item` and reuse the current item state.
- Optional item-location lines in inventory and bank tooltips use a separate,
  revision-invalidated index. Bank snapshots are labeled cached; incomplete
  counts are labeled as lower bounds or unknown.
- Auction eligibility reads the named 14th `GetItemInfo` bindType return rather
  than a packed pcall index. Unknown, Soulbound, Warbound, account-bound, and
  restricted bindings remain ineligible or REVIEW.
