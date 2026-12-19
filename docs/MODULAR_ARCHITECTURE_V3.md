# Modular Architecture 3.0

This branch introduces narrow reusable boundaries without changing existing SavedVariables
schemas or public module namespaces.

## Shared modules

- `Core/Compatibility/ItemAPI.lua` normalizes repeated item metadata and link lookups.
- `Core/Values/ItemValue.lua` provides vendor unit price and stack valuation; it does not make
  selling or Triage decisions.
- `Core/UI/WindowBounds.lua` provides screen-aware clamping.
- `Core/UI/WindowDrag.lua` provides combat-aware drag lifecycle.
- `Core/UI/WindowResize.lua` provides shared resize handling.
- `Modules/Bags/Categories/CategoryPacking.lua` contains pure category block geometry.
- `Modules/Bags/Bank/BankSnapshotSafety.lua` provides an explicit live/cached transaction guard.

## Compatibility

Existing `ns.Triage`, `ns.InventoryWindow`, `ns.EnhancedQoL`, and `ns.CategoryEngine` public
interfaces remain in place. Forwarding consumers should be added incrementally while retaining
existing fallbacks.

## Deferred extraction

The Settings, Profile, Triage, Inventory, and Bank presentation extractions remain limited to
small, verifiable boundaries because broad moves would create unnecessary Retail regression risk.

## PR 17 integration validation

`CategoryEngine:PackCategoryBlocks` delegates to `ns.CategoryPacking.Pack` when the extracted
module is loaded and retains its existing local implementation as a compatibility fallback.
`BankWindow` validates live/cached state through `ns.BankSnapshotSafety` for click, drag, and
receive-drag transaction paths and retains the original inline guard as a fallback.

## Phase 3 extraction boundaries

- `Modules/Bags/Inventory/ItemIdentity.lua` centralizes secret-safe item signatures,
  fallback identities, GUID lookup and binding metadata without changing cache ownership.
- `Modules/Bags/Triage/TriagePersistence.lua` centralizes Triage SavedVariables initialization
  and item-key construction without changing Triage rules or decisions.
- `Core/Profiles/ProfileSchema.lua` centralizes deep-copy, name validation and snapshot
  sanitization while profile migration and application remain in `ProfileManager`.
- `UI/SettingsPanel.lua` remains intact because extraction would require a large shared
  registration/control refactor without a demonstrated behavior benefit.

## Phase 3 status
The standalone inventory identity, Triage persistence and profile schema modules are registered
in the TOC and directly consumed by their existing owners:

- `InventoryData:GetLiveItemIdentity` forwards signatures, GUIDs and fallback identities to
  `ns.InventoryIdentity`.
- `Triage.lua` forwards database initialization and item-key construction to
  `ns.TriagePersistence`; Triage remains the public decision authority.
- `ProfileManager` forwards deep copy, profile-name validation and profile snapshot sanitization
  to `ns.ProfileSchema`; migration and profile application remain in `ProfileManager`.

Compatibility fallbacks remain in place for older or standalone-load environments. No
SavedVariables schema or public namespace API changes are introduced.
