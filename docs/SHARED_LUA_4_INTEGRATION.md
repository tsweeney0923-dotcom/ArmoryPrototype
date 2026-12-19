# Shared4 integration

Shared4 is registered by the addon TOC. Nothing should request a service merely
to make it eager at login. Acquire only needed services when an already
authorized feature activates, release owner resources on disable, and consult
the returned failure instead of assuming Retail APIs or optional data exist.

## Example: future Utility Bar contract

This is an illustrative consumer only. It does not create a Utility Bar, add a
module setting, or change action bindings.

```lua
local _, ns = ...
local S = ns.Shared4
local owner = {}
local events

local registered, why = S:RegisterFeature('FutureUtilityBar', {
  module = 'UtilityBar', -- must be an existing enabled ModuleManager module
  services = {'Events'},
  condition = function(context)
    return context.inEncounter == false
  end,
  enable = function(dependencies)
    events = dependencies.Events
    local ok, reason = events:Subscribe(owner, 'PLAYER_ENTERING_WORLD', function()
      -- A future feature may request data and update its own UI here.
    end)
    if not ok then return false, reason end
    return true
  end,
  disable = function()
    if events then events:UnsubscribeOwner(owner); events = nil end
    return true
  end,
})
if not registered then S:ReportError('FutureUtilityBar', why) end
-- A future authorized lifecycle calls S:EnableFeature and S:DisableFeature.
```

The example condition is false if encounter state is unavailable. A real
feature must explicitly reconcile context changes and disable itself when its
context ceases to apply; Shared4 does not monitor that condition. Register only
normal, non-secret identifiers and pass secret-bearing game data only through
APIs designed for it.

## Data providers and teleports

Register a provider with an owner, honest source, schema and request callback.
Distinguish unavailable from zero, and retain `status` and timestamps in any
presentation. Unknown tables are opaque and are not cached, serialized or
stored in State. Only safe scalar values and copied validated records can be
cached. Callers should explicitly invalidate stale keys, and use
`ReplaceProvider` for schema or source changes. The service never invents
character or party data. Build records with `S:NewRecord`, populate them only
with individually checked safe fields, and pass that record and a schema also
created with `S:NewRecord` to `ValidateRecord`. Never pass a Retail or wrapper table
as the record or schema. Item metadata from the current wrapper is opaque to
Shared4 because the adapter cannot authenticate its construction path.

For a future teleport button, register dungeon metadata and supply a
secret-safe spell-availability callback with `LIVE` provenance. Out of combat,
call `SecureActions:CreateSecureButton(owner, parent, descriptor)` with a
supported spell descriptor, then `RegisterSecureButton` with that same owner
and descriptor. Call `MythicPlus.Teleport:ConfigureButton(button, dungeonID,
knownProvider, owner)`. Check both the result and `GetSecureButtonStatus`;
registration alone does not mean ready. On failure, do not expose the button as
safe: retry initialization out of combat or safely rebuild if its attributes
cannot be recovered. An uncertain driver must be explicitly unregistered before
retrying registration or releasing the button. Execution remains a user
hardware action; no spell is cast by configuration. Secure template behavior,
partial failures, taint, and combat transitions require in-client testing before
production.

## Existing managers

Use the Settings and Profiles adapters only with existing registered keys and
ProfileManager operations. Use Layout and Themes adapters for existing layout
and theme authorities. They do not register a new settings page or profile
store. ArtPack remains a separate provider using its existing API version 1.
Consumers own their subscriptions, pending operations, UI objects and feature
shutdown; secure hooks remain installed but inert after listener release.
Independent consumers should acquire/release their own service leases. Restore
UI ownership and retry failed cleanup before releasing a lease or shutting down.
