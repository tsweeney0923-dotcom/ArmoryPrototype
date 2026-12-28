# 05 - Conflict Resolution

Resolved CastBar conflicts by retaining the feature branch's alpha-only, combat-safe Blizzard ownership implementation.

Resolved modular-architecture conflicts by retaining the candidate core and newer Utility/CastBar code, then adding modular inventory, classification, profile-schema, category-packing, Triage, tooltip presenter, bank-snapshot, and test improvements.

TOC load order was retained and repaired for modular dependencies.

Additional candidate fixes:
- Inventory hotkey toggle now resets its internal interaction guard if `W:Toggle()` throws.
- Junk selling now fails closed toward Triage filtering instead of indiscriminately using the native sell-all API.

One stale-interaction callback test remains failing and requires a focused follow-up.
