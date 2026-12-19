# Modular Architecture 3.0

The consolidated shared-UI branch retains narrow reusable boundaries and existing
SavedVariables schemas. Triage-only namespaces and `BankData:GetTriageCandidates`
are intentionally retired; the remaining public API contract is validated.

## Shared modules

- `Core/Compatibility/ItemAPI.lua` normalizes repeated item metadata and link lookups.
- `Core/Values/ItemValue.lua` provides vendor unit price and stack valuation; it does not make
  selling decisions.
- `Core/UI/WindowBounds.lua` provides screen-aware clamping.
- `Core/UI/WindowDrag.lua` provides combat-aware drag lifecycle.
- `Core/UI/WindowResize.lua` provides shared resize handling.
- `Modules/Bags/Categories/CategoryPacking.lua` contains pure category block geometry.
- `Modules/Bags/Bank/BankSnapshotSafety.lua` provides an explicit live/cached transaction guard.
- `Core/UI/SettingsControls.lua` owns pooled toggles, segmented selectors, dropdowns,
  sliders, action styling and shared theme refresh. It owns no preferences.
- `Core/UI/Pagination.lua` wraps existing wheel handlers and page callbacks, giving
  normal and nested scrolling priority without adding persisted page state.
  Detach restores captured handler/enabled state only while owning the script;
  reattachment retains debounce identity and captures newer external ownership.

## Compatibility

`ns.InventoryWindow`, `ns.EnhancedQoL`, `ns.InventoryCategories`, ItemAPI,
ItemClassification, ItemValue, InventoryIdentity and BankSnapshotSafety remain.
CategoryEngine extends `ns.InventoryCategories`; it is not a separate namespace.
Historical Triage saved records are neither migrated nor deleted.

The user explicitly retired historical Triage protection requirements from
automatic junk selling. The existing account-wide `enhancedQoL.sellGrey` toggle
alone opts into `C_MerchantFrame.SellAllJunkItems()` on `MERCHANT_SHOW`; a missing
preference defaults OFF and explicit saved choices are retained across profiles.
Native selling runs at most once per merchant session, outside combat, after
rechecking the current preference and visible merchant. Closure invalidates
pending callbacks. Blizzard owns junk classification; historical records are
preserved but not consulted. No ItemSafety service or manual selling loop exists.
Auto Repair remains independent. See
[PR20_NATIVE_JUNK_SELLING.md](PR20_NATIVE_JUNK_SELLING.md) for pinned API evidence
and pending Retail acceptance. PR #20 remains draft; no merge or deployment.

## Deferred extraction

SettingsPanel owns navigation, page composition and Apply; SettingsControls owns
widgets; modules and ProfileManager retain preference and profile ownership.
Settings measures visible nested descendants and scroll chrome while excluding
nested scroll children. Resource Monitor validates finite non-secret measurements;
unavailable data displays N/A and cannot authorize automatic GC.
Inventory and Bank presentation remain in their existing owners. See
`SHARED_UI_INTEGRATION_REPORT.md` for contracts, evidence and Retail acceptance.

## PR 17 integration validation

`CategoryEngine:PackCategoryBlocks` delegates to `ns.CategoryPacking.Pack` when the extracted
module is loaded and retains its existing local implementation as a compatibility fallback.
`BankWindow` validates live/cached state through `ns.BankSnapshotSafety` for click, drag, and
receive-drag transaction paths and retains the original inline guard as a fallback.

## Historical Phase 3 extraction boundaries

The following records the earlier extraction, not the current active Triage feature.

- `Modules/Bags/Inventory/ItemIdentity.lua` centralizes secret-safe item signatures,
  fallback identities, GUID lookup and binding metadata without changing cache ownership.
- `Modules/Bags/Triage/TriagePersistence.lua` centralizes Triage SavedVariables initialization
  and item-key construction without changing Triage rules or decisions.
- `Core/Profiles/ProfileSchema.lua` centralizes deep-copy, name validation and snapshot
  sanitization while profile migration and application remain in `ProfileManager`.
- Settings extraction was deferred at that time; the shared control extraction above
  now replaces its duplicated widget implementation.

## Historical Phase 3 status
The standalone inventory identity, Triage persistence and profile schema modules are registered
in the TOC and directly consumed by their existing owners:

- `InventoryData:GetLiveItemIdentity` forwards signatures, GUIDs and fallback identities to
  `ns.InventoryIdentity`.
- `Triage.lua` forwards database initialization and item-key construction to
  `ns.TriagePersistence`; Triage remains the public decision authority.
- `ProfileManager` forwards deep copy, profile-name validation and profile snapshot sanitization
  to `ns.ProfileSchema`; migration and profile application remain in `ProfileManager`.

Compatibility fallbacks remain in place for older or standalone-load environments. No
SavedVariables schema changes were introduced in that phase. Current intentional
Triage API retirement is described above; the original saved data remains.
