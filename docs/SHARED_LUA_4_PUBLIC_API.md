# Shared4 public API

All service methods use colon calls unless a returned factory documents
otherwise. `S` below means `ns.Shared4`; new consumers acquire services with
`S:AcquireService(owner, name, minimumVersion)`. Current service version is 1 and
`S.API_VERSION` is 4. A missing capability generally returns `nil, reason` or
`false, reason`; consult the result, not a fabricated default. Names and keys
are ordinary, non-secret caller-owned identifiers.

## Engine and lifecycle

- `RegisterService(name, version, factory, dependencies)`, `HasService`,
  `GetService`, `StartService`, `StopService`, `GetServiceStatus`,
  `GetCapability`, `AcquireService`, `ReleaseService(owner, name)`,
  `ReleaseOwner(owner)`, `GetServiceConsumers(name)`, `Shutdown`.
  Consumers are returned as `{owner, state}` for direct leases, where state
  is `ACTIVE` or `RELEASING`. Duplicate acquire is idempotent; unknown release
  fails. `GetCapability.available` means active, not
  that every optional Retail API or future operation is available.
- Factories receive `(S, dependenciesByName)` and return an instance. An
  optional `Start()` may reject activation; optional `Stop()` may reject
  cleanup. `StopService` refuses to stop a leased service or one with an active
  or cleanup-pending dependent; stop dependents explicitly first.
  `GetService` and `StartService` are
  legacy pins until explicitly stopped or shut down. Features acquire leases.
- `RegisterFeature(id, {module, services, enable, disable, condition?})`,
  `EnableFeature`, `DisableFeature`, `GetFeatureStatus`, `DisableAllFeatures`.
  The authority module must already be enabled. `condition(snapshot)` is
  evaluated on explicit enable; no automatic event subscriptions are installed.
- `ModuleLifecycle`: `Register`, `Transition`, `GetStatus`; stages are
  `REGISTERED`, `INITIALIZING`, `READY`, `ACTIVE`, `SUSPENDED`, `STOPPING`,
  `STOPPED`, `FAILED`. Only explicit allowed transitions succeed.

## Infrastructure

| Service | Methods / contract |
| --- | --- |
| Callbacks | `Register(owner, topic, fn)`, `Unregister`, `UnregisterOwner`, `Publish`, `Count`; bounded, ordered, mutation-safe delivery. |
| Events | `Subscribe(owner, event, fn)`, `Unsubscribe`, `UnsubscribeOwner`, `EmitInternal`, `GetSubscriptionCount`; internal event names require `internal:`. |
| Hooks | `RegisterSecureHook(owner, target, method, fn)`, `GetHookStatus`, `ReleaseOwner`; physical hooks remain installed and inert. |
| Scheduler | `Schedule(owner, delay, fn)`, `ScheduleRepeating`, `Cancel`, `CancelOwner`, `GetPendingTaskCount`. |
| Async | `RunBatch(owner, items, batchSize, fn)`, `CancelBatch`, `GetBatchStatus`, `ReleaseBatch`; release finished batches explicitly. |
| Combat | `IsLockedDown`, `RunWhenSafe(owner, key, fn)`, `CancelPending`, `CancelOwner`, `GetPendingCount`; unknown lockdown state fails closed. |
| SecureActions | `CanConfigure`, `GetCapabilities`, `CreateSecureButton(owner, parent, descriptor)`, `RegisterSecureButton(owner, button, descriptor)`, `GetSecureButtonStatus(button)`, `InitializeButton(owner, button, 'action', slot)`, `InitializeSpellButton(owner, button, spellID)`, `RegisterDriver(owner, button, state, conditions)`, `UnregisterDriver(owner, button, state)`, `ReleaseSecureButton(owner, button)`. All mutation requires an out-of-combat owner-registered button created through this service. |
| UIOwnership | `Register(id, owner, apply, restore, protected)`, `SetDesired(id, owner, desired)`, `GetStatus`, `Retry(id, owner)`, `Restore(id, owner)`, `Release`. Status exposes `state`, `desired`, `applied`, `pending`, and `lastError`. Failed or active ownership must be restored before release or stop. |
| Profiles | `GetActive`, `GetSnapshot(name)`, `Apply(name)` delegate to ProfileManager. |
| Settings | `Register(id, existingKey)`, `Get(id)`, `Set(id, value)` delegate to existing settings; registration does not define a new key. |
| Defaults | `Register(id, value)`, `Resolve(id, value)`; no automatic persistence. |
| Migrations | `Register(id, version, migrate)`, `Apply(id, version, data)`; explicit call only. |
| Serialization | `Export(value)`, `Import(text)`; bounded data-only format, no Lua execution. Table inputs must be validated records; decoded tables are internally classified. |
| State | `CreateStore(name, initial, owner)`, `GetState`, `UpdateState(name, changes, owner)`, `SubscribeState`, `UnsubscribeState`; input tables must be validated records, snapshots are defensive, and updates reject reentrancy. |
| Cache | `Set(namespace, key, value, ttl)`, `Get`, `Invalidate`, `InvalidateNamespace`, `ClearExpired`, `Count`, `GetStatistics`; accepts safe scalars and copied validated records, never opaque/unclassified tables. |
| Invalidation | `Invalidate`, `InvalidateNamespace`, backed by Cache. |
| DataProviders | `RegisterProvider(owner, id, descriptor)`, `UnregisterProvider(owner, id)`, `ReplaceProvider(owner, id, descriptor)`, `InvalidateProvider(id)`, `GetProviderStatus(id)`, `GetProvider`, `RequestData(id, key)`, `GetDataStatus`. Descriptor: `{schemaVersion, source, request, ttl?, refreshPolicy?}`. `request(key)` returns `(value, {status, timestamp?, reason?})`; status is `LIVE`, `CACHED`, `ESTIMATED`, or `UNAVAILABLE`. Successful metadata includes classification, status, source, timestamp and schemaVersion. Opaque values are returned but never cached. Legacy two-argument registration uses a private owner and may be removed by one-argument `UnregisterProvider(id)`. |
| CharacterData | `GetCurrent()` returns available player GUID metadata; `RequestCached(provider, key)` delegates to a provider. |
| Context | `GetSnapshot`, `Matches(predicate)` provide available zone, instance, encounter, group and specialization fields on demand. |
| Components | `Register(id, version, factory)`, `Create(id, minimumVersion, ...)`. |
| Plugins | `Register(id, version, minimumAPI, activate, deactivate)`, `Enable`, `Disable`; stop disables active plugins. |
| Compatibility | `HasFunction(namespace, name)`, `HasGlobalFunction(name)`. |
| FeatureFlags | `Register(name, enabled)`, `IsEnabled`; in-memory experimental flags, not module authority. |
| Diagnostics | `SetEnabled`, `Log(level, message)`, `GetEntries`; disabled by default, maximum 300 entries. |
| Performance | `SetEnabled`, `IsEnabled`, `SetBudget(name, milliseconds)`, `Begin`, `Finish`, `Get`; opt-in timing and over-budget counts. |

## UI and visual adapters

`Layout:Register(id, frame, defaultPosition)` and `GetGridSettings` delegate to
LayoutManager; `Themes:GetTokens(selection)`, `GetTexture(role, selection)` and
`GetActive` delegate to ThemeManager. `Media:Register(kind, id, value)` and
`Get(kind, id)` are in-memory media contracts.

- `UI.Widgets:CreateFactory(parent, register)` wraps existing settings
  controls. Its returned functions use dot calls and check combat on each
  invocation. `CreateLabel`, `CreateSearchField`, `CreateProgressBar`, and
  `CreateStatusIndicator` create on demand.
- `UI.Buttons:Create`, `UI.Panels:ApplyBackdrop`, `UI.Scrolling:Layout`,
  `UI.Animations:Play` / `StopAnimation` use existing helpers and combat checks.
- `UI.Layouts:GridOffset`, `UI.Tabs:CreateController`,
  `UI.Tooltips:ShowText` / `Hide`, `UI.Pooling:Create` / `Acquire` / `Release`,
  and `UI.Components:Register` / `Create` are opt-in utilities.

Creation/configuration guards do not make returned frames safe to mutate
during combat. The caller owns later frame operations, sizing, styling and
cleanup.

## Gameplay and Mythic+

| Service | Methods |
| --- | --- |
| Gameplay.Items | `GetInfo(key)` returns an opaque Armory ItemAPI wrapper table, `RequestMetadata(id)` requests item data. `LIVE` means the wrapper returned a table, not that any field is available. |
| Gameplay.Inventory | `GetCachedItems(characterKey)` using existing InventoryData. |
| Gameplay.Equipment | `GetEnchant(slot)` using the existing equipment scanner. |
| Gameplay.Spells | `Exists(spellID)` checks existence, **not** known/usable status. |
| Gameplay.Cooldowns | `GetSpell(spellID)` returns the Retail cooldown record. |
| Gameplay.Mounts | `GetInfo(mountID)`; Gameplay.Toys: `HasAny()`. |
| Gameplay.Currencies | `GetInfo(currencyID)`; Gameplay.Professions: `GetSkillLines()`. |
| Gameplay.Collections | `GetMount(id)`, `HasAnyToy()` delegate to the services above. |
| Gameplay.ActionMapping | `GetSlot(bar, button, mainPage)`, `ValidateButton(button, expectedSlot)`. Main page must be supplied. |
| Gameplay.Keybindings | `Get(command)` performs a read-only binding lookup. |
| MythicPlus.DungeonRegistry | `Register(id, {name, abbreviation?, teleportSpell?, season?})`, `Get(id)`. |
| MythicPlus.Data | `Request(provider, key)`, `GetScore(provider, characterKey)`, `GetBestKey(provider, characterKey, dungeonID)`, `GetSeason(provider)`. Provider keys are `score:<character>`, `best:<character>:<dungeonID>`, and `season`. |
| MythicPlus.Keystone | `GetActiveRun()`, `RequestCharacter(provider, characterKey)`, `RequestParty(provider, memberKey)`; latter keys use `character:` and `party:`. Active run level is not an owned key. |
| MythicPlus.GroupFinder | `RequestContext(provider, key)`, `GetSelected`, `GetListing`, `GetParty` request provider keys `selected`, `listing`, `party`. |
| MythicPlus.Teleport | `GetDescriptor(dungeonID, knownProvider)`, `ConfigureButton(button, dungeonID, knownProvider, owner)`, `GetCooldown(spellID)`. Provider returns `(knownBoolean, {status, source, timestamp?})`; button configuration requires `LIVE` known status and an owner-registered secure spell button. No automatic cast occurs. |
| MythicPlus.Notifications | `Notify(key, message, callback)`, `Reset`; a caller-supplied callback determines presentation and duplicate keys are suppressed. |

## Data classification and secure creation

`S:ClassifyData(value)` returns `SAFE_SCALAR`, `VALIDATED_RECORD`,
`OPAQUE_RETAIL`, or `UNAVAILABLE`. `S:MarkOpaque(table)` marks a known opaque
table without examining fields. Unknown tables classify as opaque. For a
record created by `S:NewRecord()` or another internally constructed validated
record, `S:ValidateRecord(record, fields)` copies
explicitly named fields whose types are `string`, `number`, `boolean`, or
`record` (already validated); absent fields are omitted. The `fields` schema
must also be created with `NewRecord`, populated with caller-owned field names
and types, and never an API-returned table.
`CopyValidatedRecord`
rechecks and copies validated records. `NewRecord()` creates an empty owned
record whose added fields are checked on use. Opaque tables and unclassified nested
tables are never traversed by cache, State or Serialization. Safe fields are
exactly the validated schema fields; subsequent mutations are not guaranteed
safe and are rechecked before storage. Methods that fail return their existing
`nil`/`false, reason`; `ClassifyData(nil)` is `UNAVAILABLE`.

The secure descriptor is `{actionType = 'action'|'spell', template = name,
operations = {initialize = true, driver = boolean?}}`. Supported names are
`SecureActionButtonTemplate` and
`SecureActionButtonTemplate,SecureHandlerStateTemplate`; driver permission
requires the latter. Create with `CreateSecureButton`, then register the same
owner and descriptor. A previously accepted arbitrary protected button and
ownerless mutation calls now fail closed; this is an intentional safety change.
`GetSecureButtonStatus` reports `REGISTERED`, `READY`, or `FAILED` as `state`,
plus `configured`, `failed`, `error`, `restored`, `driverCount`, and
`driverUncertain`. Only `READY` is configured. An attribute error can occur
after a mutation: the service attempts to restore only the last known
configuration, and only while out of combat. It remains `FAILED` even if
restored; explicitly retry initialization when safe. If restoration fails or
there was no known configuration, actual attributes are uncertain; callers
must not rely on or expose that button as safe and may need a safe rebuild.
There is no atomic rollback or automatic action. Driver registration errors
can also occur after a mutation: the driver is retained as uncertain, blocks
duplicates, makes the reported button state `FAILED`, and must be explicitly
unregistered; initialization is refused until cleanup succeeds. Failed cleanup
remains tracked for retry. Once uncertainty is cleared, the reported state again
reflects attribute configuration. Release or
stop fails until cleanup succeeds. Failed `CreateFrame`
calls do not consume the lifetime creation quota; a returned frame counts even
when later inspection fails, and its ownership is retained. A restricted
returned handle cannot safely be indexed or retained. If the API allocates a
frame but throws without returning it, Shared4 has no handle to track or clean.

Retail API availability, data freshness and secret restrictions remain the
caller's responsibility; opaque tables have no promised safe nested fields.
