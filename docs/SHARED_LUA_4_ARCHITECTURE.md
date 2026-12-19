# Shared Lua Architecture 4.0

Shared4 is an additive, lazy service layer under `ns.Shared4`; it does not
replace existing Armory managers or migrate existing features. The TOC registers
factories after the existing namespace bootstrap. Registration creates no
frames, timers, event subscriptions, profiles, or SavedVariables.

## Layers and dependencies

The arrows below point from a service to its required services. Unlisted
services have no Shared4 service dependency, although their methods may require
an existing Armory or Retail API at the time of use.

| Layer | Dependencies |
| --- | --- |
| Dispatch | Events -> Callbacks; State -> Callbacks |
| Scheduling | Async -> Scheduler |
| Combat | SecureActions, UIOwnership, Layout -> Combat |
| Data | DataProviders, Invalidation -> Cache; CharacterData -> DataProviders |
| UI | UI.Widgets, UI.Buttons, UI.Panels, UI.Scrolling, UI.Animations -> Combat; UI.Components -> Components |
| Gameplay | Gameplay.Collections -> Gameplay.Mounts, Gameplay.Toys |
| Mythic+ | MythicPlus.Data, MythicPlus.Keystone, MythicPlus.GroupFinder -> DataProviders; MythicPlus.Teleport -> MythicPlus.DungeonRegistry, SecureActions, Gameplay.Cooldowns |

`Engine`, `ServiceRegistry`, `Dependencies`, and `FeatureRegistry` provide
registration, dependency resolution, features, and shutdown. Service
dependencies are sorted, cycles and incompatible versions are rejected, and
services start on demand. A failed start cleans up and rolls back newly started
dependencies. If cleanup itself fails, the instance and its dependencies are
retained for an explicit stop retry rather than being reported as stopped.
Factories must avoid resource side effects before returning their instance;
resources acquired in `Start` must be released by `Stop`.

Consumers acquire explicit `(owner, service)` leases. Duplicate acquisition is
idempotent. Dependencies are retained transitively while leased or legacy
consumers require them. Releasing the last lease stops unused services in
reverse dependency order. A failed cleanup retains a `RELEASING` lease for
retry, including when part of the dependency chain has already stopped.
`StopService` rejects a leased service or one with an active or cleanup-pending
dependent, rather than stopping the dependent. Existing `GetService`
and `StartService` calls remain legacy pins until an explicit `StopService` or
`Shutdown`; use leases in new consumers. Shutdown disables features, releases
leases, then stops remaining legacy services; it can be retried after failure.

The optional feature lifecycle checks the existing ModuleManager before
activation. It can evaluate an optional Context predicate before acquiring
declared services. Context is evaluated on request, not polled or automatically
reconciled when the world changes. Features hold and release their own leases,
including on failed activation. ModuleLifecycle is an explicit state machine for future
consumers, not a second module manager.

## Authorities and isolation

Settings, ProfileManager, ModuleManager, LayoutManager, ThemeManager and
existing UI helpers remain authoritative. Settings contracts address existing
setting keys; they do not install new keys or a panel. Migration and
serialization are explicit in-memory operations. Nothing creates a second
database, changes SavedVariables, or automatically changes a profile.

Each service is versioned and has a status. Failed calls return an error or
report failures through the existing WoW error handler; a failed teardown does
not pretend resources were released. Callers must release owner subscriptions,
tasks and ownership contracts. Secure hooks cannot be removed by WoW: releasing
an owner removes its listener, not the underlying hook.

## Combat, data, and performance

Protected configuration checks the actual combat API and fails closed if it is
unavailable. UI ownership changes are coalesced; `NATIVE`, `ARMORY`, `PENDING`
and `FAILED` states expose desired, applied, and last-error information. A
failure requires explicit retry or restoration; unresolved ownership cannot be
released or stopped.

SecureActions creates buttons only on explicit request, using a fixed allowlist
of secure templates, and separately registers the caller's ownership and
allowed operations. Arbitrary protected frames are rejected. Attribute and
state-driver operations require the owner and are forbidden in combat. A
registered button is not ready until all managed attributes are configured.
Attribute failure marks it failed: mutations can be partial, and restoration
is attempted only for a previously known configuration, outside combat.
Even successful restoration leaves the request failed until explicit retry.
Failed driver registration or cleanup retains an uncertain ownership record
until explicit cleanup succeeds. Release unregisters drivers and clears the
managed action, retaining ownership on failure. Creation does not prove
Retail behavior or taint safety. The service never clicks, casts, targets or
claims ownership of Blizzard frames.

Providers explicitly label data `LIVE`, `CACHED`, `ESTIMATED`, or unavailable.
Shared4 does not infer a player's keystone, scores, spell ownership, or dungeon
data when no provider exists. Values are classified as `SAFE_SCALAR`,
`VALIDATED_RECORD`, `OPAQUE_RETAIL`, or `UNAVAILABLE`. Retail/provider tables
default to opaque; they are never recursively inspected or cached. Validated
records are copies of explicitly selected safe scalar fields and may contain
other validated records. State, serialization, and cache reject unclassified or
opaque tables. Imported tables are internally constructed and classified.
`ValidateRecord` accepts only a record and schema created by `NewRecord` (or
internally created validated records), never unclassified Retail or wrapper
tables. Populate the schema with caller-owned field names and types.
`NewRecord` creates an empty owned record; any fields added later are rechecked
before storage. ItemAPI currently returns a locally constructed, scalar-filtered
wrapper table, but its contract does not authenticate that origin. The Items
adapter therefore returns that table as opaque, without inspecting its fields.
Neither classification nor provenance removes Blizzard restrictions.

Providers have an owner; replacement and unregister invalidate cached data and
status. Replacement validates first, so an invalid descriptor leaves the
original provider intact. A request whose provider changes while it executes is
discarded rather than cached under the replacement.

Diagnostics and timing are disabled by default. When explicitly enabled,
Performance measures Shared4 event dispatch, scheduler callbacks, and service
factories, as well as manual measurements. Cache maintains simple counters;
there is no OnUpdate polling. Timing budgets are reporting thresholds, not
execution limits.

## Deliberate limitations

Retail gameplay, taint, secure templates and current API behavior have not been
verified in-client. Context provides an on-demand snapshot, not an encounter
tracker or automatic activation engine. Mythic+ score, party, listing and
character-keystone data require an explicitly registered provider; there is no
bundled season database or automatic chat. `Gameplay.ActionMapping` computes
slots and validates a button's action attribute; it does not prove complete
native ownership, displayed icon, or binding equivalence. Secure frame
protection alone cannot prove inheritance of a particular secure template.
These are capabilities for future integration, not evidence that existing
Action Bars or other modules have been migrated.
