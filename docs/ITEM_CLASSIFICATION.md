# Shared item classification

## Contract

`ns.ItemClassification:GetItemFacts(itemReference, forceRefresh)` accepts a
positive item ID, an item hyperlink (`item:` or `|Hitem:`), or an item record
containing `id`/`itemID` and optionally `link`/`itemLink`/`hyperlink`.

It returns a fresh table copy, or `nil, reason` for an invalid reference or an
item ID that cannot be resolved. Unavailable metadata remains `nil`; the
returned facts include:

- `itemID`, `itemLink`, `itemName`, `quality`, `itemLevel`
- `classID`, `subclassID`, `itemType`, `itemSubType`, `equipSlot`
- `bindType`, `expansionID`, `isCraftingReagent`
- Derived `isConsumable` and `isEquipment` (`nil` until the class is known)
- `metadataComplete`, true only when name, quality, and class ID are available

Facts contain no category, value, protection, keep/toss, or transaction
decision. Item links are retained as distinct lookup keys so item-instance
metadata is not collapsed into item-ID-only results. The in-memory cache is
capped at 2,048 facts; the corresponding load-request set is also capped.
Missing metadata is requested at most once per item ID until an item-data
event invalidates that request. `Invalidate` and `Refresh` are available for
consumers that need explicit cache control. No facts are persisted.

The service uses `ns.ItemAPI` when that adapter is present, supplements the
current adapter's missing crafting-reagent flag from `C_Item.GetItemInfo`, and
otherwise uses the Retail `C_Item` APIs directly. Incomplete facts can be
returned before the asynchronous metadata load completes; consumers must not
interpret missing fields as negative classifications.

## Existing-source audit and boundaries

| Area | Existing owner and behavior | Kept in consumer |
|---|---|---|
| Category identity | `Modules/Bags/InventoryCategories.lua`, `InventoryCategories:Classify`, previously read instant class/subclass IDs and applied the built-in recipe/material/collection mapping. | The order, mapping tables, legacy aliases, and manual category assignment remain there. |
| Search metadata | `Modules/Bags/CategoryEngine.lua`, local `itemFields` previously read full `GetItemInfo` tuples and cached search fields for type, subtype, slot, quality, level, binding, crafting, class IDs, and expansion. | Query parsing, predicates, manual assignments, custom categories, and category grouping remain in CategoryEngine. Search facts now come from this service. |
| Expansion grouping | `InventoryCategories:GroupKey` previously read expansion ID from `GetItemInfo` and converted it to the localized or fallback expansion label. | Label selection and grouping remain presentation behavior in InventoryCategories. |
| Triage identity | `Modules/Bags/Triage.lua`, local `isQuestItem` and `isEquipment`, read item type/class IDs to identify quest and equippable items. | Protection, equipment-set, quest, collection, and crafting-reservation precedence remain in `Triage:Evaluate`. |
| Manual decisions | `Triage:SetManual`, `Triage:GetManual`, and `Triage:Evaluate` retain manual `KEEP`, `AUCTION CANDIDATES`, `VENDOR CANDIDATES`, `POSSIBLE DISENCHANT`, and `REVIEW` behavior. Protected items still take precedence. | No shared facts authorize an action or override a manual decision. |
| Valuation | Triage and InventoryWindow currently retrieve vendor data independently. `Triage:GetVendorPrice`, `InventoryWindow.getVendorPrice`, and Auctionator integration are not classification. | Pricing remains outside this module; no value cache or transaction behavior was moved. |
| Profession use | `InventoryData` captures known recipes and `Triage:GetKnownProfessions` matches those cached reagents. | Character-specific profession knowledge and Triage's reservation policy remain consumer/account data, not intrinsic item facts. |
| Inventory and bank snapshots | `InventoryData` reads live bag records; `BankData` validates and captures bank records, including name/link/quality/icon and a quest-class check. | Snapshot safety, locations, counts, and persistence remain unchanged. BankData is a future metadata consumer, not modified here. |

No Inventory, Bank, category preference, Triage, profile, or layout SavedVariables
schema changed. Existing public namespaces and methods remain intact, including
`ns.InventoryCategories`, `ns.Triage`, and
`InventoryCategories:InvalidateSearchMetadata`. `ns.CategoryEngine` is NOT
FOUND on `origin/main`; `Modules/Bags/CategoryEngine.lua` extends
`ns.InventoryCategories` directly and that actual namespace is preserved.

## Retail API evidence

The addon's current TOC declares `Interface: 120001` (Retail 12.0.1). Blizzard's
public `live` UI source confirms the API contracts used here:

- `Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua`,
  `Item.GetItemInfo`: item-info input; the tuple includes name, link, quality,
  item level, type/subtype, equip location, class/subclass IDs, binding type,
  expansion ID, and crafting-reagent flag. It may return nothing while data is
  unavailable.
- The same file, `Item.GetItemInfoInstant`: item-info input; returns item ID,
  type/subtype, equip location, icon, class ID, and subclass ID; it may return
  nothing.
- The same file, `Item.RequestLoadItemDataByID`: accepts an item-info argument.
- The same file's `GetItemInfoReceived` and `ItemDataLoadResult` event
  definitions declare `itemID, success` payloads for
  `GET_ITEM_INFO_RECEIVED` and `ITEM_DATA_LOAD_RESULT`.

Source:
https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua

This verifies the current Retail source contract, but the upstream mirror does
not expose a separate 12.0.1 branch. Exact behavior on a 12.0.1 client remains
UNVERIFIED pending in-game testing. Synthetic tests in this repository are not
Retail evidence. No protected APIs, combat-time mutations, or item transactions
are used.

## PR #17 compatibility matrix

Reference only: `refactor/modular-architecture-v3` at
`e57940bf2d0d25a740915e667a6e10dbe7ecd1f2` (PR #17). Its files were inspected
without modifying, merging, or cherry-picking that branch.

| PR #17 module | Relationship | Integration consideration |
|---|---|---|
| `Core/Compatibility/ItemAPI.lua` | Direct metadata-adapter overlap. The new service delegates to `ItemAPI:GetItemInfo` and `GetItemInfoInstant` when available, with direct API fallback. | The inspected adapter omits `isCraftingReagent` from `GetItemInfo`; this service supplements that field through Blizzard's full-info API. Consider adding the field to ItemAPI and then removing the supplement. |
| `Core/Values/ItemValue.lua` | Separate responsibility: vendor price and stack valuation. | Keep pricing there; do not move value fields into classification. TriageValuation and InventoryWindow vendor displays are future forwarding candidates. |
| `Modules/Bags/Categories/CategoryPacking.lua` | No overlap; pure geometry. | Keep packing independent of item facts. |
| `Modules/Bags/Triage/TriageValuation.lua` | No classification overlap; it forwards vendor price and Auctionator estimates. | Keep valuation and Auctionator-provider behavior there. Triage rule integration remains in `Triage.lua`. |
| `Modules/Bags/Inventory/ItemIdentity.lua` | Adjacent but distinct: live identity, GUIDs, and binding metadata. | Do not merge identity or persistence keys into classification; preserve its item-instance semantics. |
| `Modules/Bags/Triage/TriagePersistence.lua` | No overlap; initializes persisted Triage state and item keys. | No schema or persistence changes are needed. |
| `Core/Profiles/ProfileSchema.lua` | No overlap; profile copy/sanitization boundary. | Item facts remain transient and are not profile data. |

PR #17 changes `ArmoryPrototype.toc`, `Modules/Bags/CategoryEngine.lua`, and
`Modules/Bags/Triage.lua`, which are also changed by this branch. Its current
`ItemAPI.lua` and `ItemValue.lua` additions should be preserved and used as
described above during integration; reconcile the shared call sites rather than
overwriting either branch's versions. PR #17 also extracts InventoryData and
Triage functionality without registering/forwarding all modules in its current
TOC, so this branch leaves those extractions untouched.
