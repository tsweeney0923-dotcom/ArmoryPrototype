# Dungeon Release Follow-up

Base: `integration/dungeon-release` at `8305bb3e9cd73447b975576bfc3ebb6bd3db7308`

## P0-01: Bar 1 paging

**VERIFIED:** The existing page condition put `overridebar` and `shapeshift` before `vehicleui`. Blizzard's Retail 12.0.0 controller ([source, commit `e97025bc56d48bac9341aae1cc5f4ec07d17ef6e`, lines 143-165](https://github.com/Gethe/wow-ui-source/blob/e97025bc56d48bac9341aae1cc5f4ec07d17ef6e/Interface/AddOns/Blizzard_ActionBarController/ActionBarController.lua#L143-L165)) chooses the main action page in this order: vehicle, override, temporary shapeshift, then bonus bar/current page. Current Retail 12.1.7 source ([commit `24eddc041c9e1a3786a55c0e7609965af6f71be8`, lines 145-170](https://github.com/Gethe/wow-ui-source/blob/24eddc041c9e1a3786a55c0e7609965af6f71be8/Interface/AddOns/Blizzard_ActionBarController/ActionBarController.lua#L145-L170)) retains that order.

**VERIFIED:** The 12.0.0 [`Blizzard_DeprecatedActionBar.toc`](https://github.com/Gethe/wow-ui-source/blob/e97025bc56d48bac9341aae1cc5f4ec07d17ef6e/Interface/AddOns/Blizzard_DeprecatedActionBar/Blizzard_DeprecatedActionBar.toc) declares `LoadOnDemand: 0`. Its [`Deprecated_ActionBar.lua`, lines 86-115](https://github.com/Gethe/wow-ui-source/blob/e97025bc56d48bac9341aae1cc5f4ec07d17ef6e/Interface/AddOns/Blizzard_DeprecatedActionBar/Deprecated_ActionBar.lua#L86-L115) defines the legacy `GetVehicleBarIndex`, `GetOverrideBarIndex`, and `GetTempShapeshiftBarIndex` globals as wrappers to `C_ActionBar` methods. Its [`ActionBarFrameDocumentation.lua`](https://github.com/Gethe/wow-ui-source/blob/e97025bc56d48bac9341aae1cc5f4ec07d17ef6e/Interface/AddOns/Blizzard_APIDocumentationGenerated/ActionBarFrameDocumentation.lua#L359-L452) documents the corresponding namespaced getters as returning non-nil Lua indices.

**FIXED:** Bar 1 conditions now prioritize vehicle over override and temporary shapeshift, matching Blizzard's controller. Existing possess mapping, secure page handler, dynamic getters, numeric fallback values, normal pages, button action attributes, keybindings, and Blizzard-bar restoration are unchanged.

**UNVERIFIED:** The exact 12.0.1 UI source snapshot was not available in the authoritative source mirror; inspected snapshots are 12.0.0 and 12.1.7. Blizzard's controller does not establish whether the addon's fallback constants 12/14/13 are valid when the getters are absent, so they remain unchanged. Possess/vehicle/stance overlap and actual secure state-driver behavior require Retail testing. `tests/dungeon_combat.lua` uses a mocked state-condition evaluator and executes the captured secure snippet under Lua; it is not in-game validation.

## P0-02: Module reload consistency

**VERIFIED:** `ModuleManager:IsEnabled()` previously read the mutable saved module table. `ApplyPending()` wrote staged values to that table and then refreshed CastBars, ActionBars, bank presentation, and inventory bindings immediately, before the Settings panel's required reload.

**FIXED:** ModuleManager snapshots implemented module states when initialized for the current UI session, and `IsEnabled()` reads that loaded snapshot. `ApplyPending()` now persists selections and custom-profile module settings without refreshing enabled modules; the existing reload prompt, direct reload, and combat-deferred reload remain responsible for activating changes. This leaves `loadedModuleState` and Settings navigation stable until reload while saved and pending indicators can differ. The existing profile save path remains, and account-wide QoL preferences are not modified.

**VERIFIED (mocked):** `tests/module_reload.lua` covers enable and disable persistence, multiple pending selections, loaded versus saved behavior, profile persistence, combat-deferred reload, post-reload state, and account-wide QoL preservation. `tests/settings_theme.lua` covers Settings availability before and after reload, pending/saved indicators, and unavailable-page fallback. No live UI reload was tested.

## P1: Bank cached-view filtering

**VERIFIED:** In cached mode, `BankWindow:Refresh()` first cleared tab IDs for `liveOnly`, then repopulated them unconditionally from the snapshot. The management-tab panel independently repopulated cached IDs without consulting the preference. In live mode, empty/unavailable non-selected tabs could also be filled from cached slots.

**FIXED:** A shared tab-selection helper applies `cacheView` consistently to content and management tabs. `liveOnly` keeps eligible live tab IDs but excludes cached tabs and cached item fallback; cached-only browsing shows no snapshot tabs. `cachedAndLive` continues to show read-only snapshots and to supplement supported live tabs. Cached-item tooltips identify the data as cached; cached buttons still have no click or drag transaction handlers. Character and Warband bank layout preferences remain separately selected by bank type. No cache deletion or transaction logic changed.

**VERIFIED (mocked):** `tests/bank_view_filtering.lua` covers live and cached views for Character and Warband banks, live-only tab filtering, mixed cached/live data, preference switching, missing/failing data, snapshot preservation, and cached-item read-only scripts. Closing/reopening and native bank restoration still require Retail validation.

## Validation

- `for test in tests/*.lua; do lua5.1 "$test"; done`: 10 suites passed, 0 failed.
- `find . -type f -name '*.lua' -print0 | xargs -0 luac5.1 -p`: all repository Lua files parsed.
- TOC validation: every reference exists; all 52 TOC-loaded Lua files parsed with Lua 5.1.
- `git diff --check`: passed.
- No TOC load-order change, SavedVariables migration, item transaction change, or new slash command was introduced.

Mocked regression results do not establish Retail vehicle/possess/stance paging, protected-action taint, module activation in the client, bank native restoration, or live bank interaction behavior.
