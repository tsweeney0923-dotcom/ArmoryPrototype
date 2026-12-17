# Enhanced QoL Audit

## Scope and evidence

Audited `Core/EnhancedQoL.lua`, `Core/EnhancedQoLPlus.lua`, the QoL controls in
`UI/SettingsPanel.lua`, the account-wide settings defaults in `Core/Settings.lua`,
the add-on load order in `ArmoryPrototype.toc`, and the module registry in
`Core/ModuleManager.lua`. The declared client target is Retail interface
`120001` (`ArmoryPrototype.toc:1`).

Retail 12.0.1 Blizzard UI source could not be inspected because external-source
access was denied. Existing Blizzard API call signatures and combat behavior
are therefore **UNVERIFIED** against that source. This work adds no API calls.

## Existing behavior

| Area | Finding |
| --- | --- |
| Merchant conveniences | **VERIFIED:** Opt-in grey-item selling and personal/guild repair are implemented in `Core/EnhancedQoL.lua:8-92`. Preferences are stored account-wide under `ArmoryPrototypeDB.enhancedQoL`; both options default off. |
| Status panel | **VERIFIED:** `Core/EnhancedQoL.lua:100-184` reports equipped-item durability, bag capacity, grey-item count/value estimate, and merchant repair cost. The durability and capacity controls use the existing settings keys in `Core/Settings.lua:8` and `UI/SettingsPanel.lua:600-613`. |
| Dungeon HUD | **VERIFIED:** `Core/EnhancedQoLPlus.lua:84-187` reports configured spell cooldowns, a configured interrupt cooldown, challenge-mode status/key/deaths/elapsed time, bag free space, equipment sets, scenario name, recent loot, and group membership. |
| Utility bar | **VERIFIED:** Configured item IDs populate secure item-action buttons. Attribute changes and preset repositioning are deferred while `InCombatLockdown()` is true and retried at `Core/EnhancedQoLPlus.lua:188-227,234-248`. |
| Presets | **VERIFIED:** Dungeon, Raid, Solo, and Minimal presets position the QoL HUD and utility bar; Custom leaves the current positions alone (`Core/EnhancedQoLPlus.lua:204-212`). These are QoL-owned frames, not profile layouts. |
| Persistence | **VERIFIED:** QoL preferences are in account-wide `ArmoryPrototypeDB.enhancedQoL` (`Core/EnhancedQoL.lua:8-16`) and `ArmoryPrototypeDB.enhancedQoLPlus` (`Core/EnhancedQoLPlus.lua:20-26`), outside profile snapshots. Recent-loot entries are held in a Lua-local table (`Core/EnhancedQoLPlus.lua:65,229-232`) and do not persist across reloads. |
| Settings | **VERIFIED:** Existing identifiers and controls are in `UI/SettingsPanel.lua:600-703`. QoL is absent from the module registry in `Core/ModuleManager.lua:3-19`; individual feature preferences control behavior, but there is no global QoL module toggle. |
| Events and performance | **VERIFIED:** Each QoL file creates one local event frame and registers its events once when loaded (`Core/EnhancedQoL.lua:200-206`, `Core/EnhancedQoLPlus.lua:234-252`). No QoL `OnUpdate` loop exists. The Plus HUD always schedules one two-second ticker; its callback refreshes only while the HUD option is enabled (`Core/EnhancedQoLPlus.lua:251-252`). The base panel scans bags on inventory events to produce its capacity/junk summary. |

## Incomplete or placeholder behavior

- **VERIFIED:** `newItemHighlight` is initialized in `Core/EnhancedQoLPlus.lua:15` and exposed as a Settings toggle in `UI/SettingsPanel.lua:650-651`, but no item-highlighting behavior reads it.
- **VERIFIED:** `itemLevel` and `battleRes` are initialized in `Core/EnhancedQoLPlus.lua:15-16` but have no behavior or Settings controls.
- **VERIFIED:** The group summary explicitly labels party cooldowns “unverified” (`Core/EnhancedQoLPlus.lua:169-174`); it does not observe other players' cooldowns.
- **VERIFIED:** Recent loot is session-only. The handler records loot chat text in `Core/EnhancedQoLPlus.lua:248-249`, not a separately verified acquisition event or bank-transfer classification.
- **INFERRED:** A preference's existence or a Settings control does not make the feature implemented; the three unused preferences above are incomplete, not complete roadmap features.

## Verified defects addressed

- **VERIFIED:** `autoRepair()` (`Core/EnhancedQoL.lua:46-76`) only checked available funds when `GetMoney` existed, so the repair could proceed without a funds check if that API were absent; the call was also outside `pcall`. A failing or unavailable money query must not authorize spending.
- **VERIFIED:** `GetRecentLoot()` (`Core/EnhancedQoLPlus.lua:229-232`) returned the live internal history table. A caller could mutate it, bypass the history limit, or change displayed history.
- **VERIFIED:** `SetOption()` (`Core/EnhancedQoLPlus.lua:29-55`) accepted any value matching the existing Lua type, including out-of-range numeric values, invalid layout names, and arbitrary tables for ID lists. Such values could be persisted and consumed by runtime behavior.

## Combat and integration boundaries

- **VERIFIED:** The utility button attributes and preset anchors are not updated by their QoL functions during combat; work is queued for `PLAYER_REGEN_ENABLED`.
- **UNVERIFIED:** Blizzard's Retail 12.0.1 protected-frame classification and exact combat restrictions for the existing secure-button/parent-frame arrangement require in-game and Blizzard-source verification.
- **UNVERIFIED:** Repair, merchant, container, cooldown, equipment-set, scenario, and challenge-mode API signatures/return values require Blizzard Retail 12.0.1 source verification.
- No shared infrastructure, Bags, QuestTracker, Settings panel, theme files, or TOC changes are required or included. There is no identified shared-infrastructure dependency for the corrections in this audit.

## Validation and in-game regression checklist

`tests/enhanced_qol.lua` contains mocked checks for option validation,
recent-history isolation/bounds, and repair-funds/error handling. **UNTESTED:**
the checks could not be executed because no Lua interpreter/parser is installed.
System package installation was denied. Static TOC reference and whitespace
checks passed.

In game, verify:

1. Toggle each existing QoL control in Settings; reload and confirm account-wide choices persist.
2. At a merchant, verify default-off behavior, personal repair funds checks, guild repair selection, and opt-in grey-item selling with representative locked/no-value items.
3. Confirm durability, inventory capacity, junk estimate, and repair cost update after equipment, bag, and merchant changes.
4. Configure tracked spell/item IDs and each HUD option; confirm the HUD and utility buttons display as expected.
5. In combat, change utility/preset settings and confirm secure attributes/anchors update only after combat ends; test existing buttons remain functional during combat.
6. Confirm recent loot is bounded, cannot be altered through `GetRecentLoot()`, and resets on reload.
7. Check unavailable challenge, scenario, equipment-set, or group data does not produce Lua errors.

## Known limitations

- No claim is made that any feature passed in-game testing.
- Retail 12.0.1 API/source verification was blocked; existing API usage remains unverified.
- New-item highlighting, item-level overlays, and battle-resurrection availability remain unimplemented.
- Recent-loot history is not persisted; the QoL module has no global ModuleManager toggle.
- The Plus ticker remains scheduled while the HUD is disabled, although its callback skips refresh work.
- The ticker lifecycle was left unchanged because cancellation behavior is not verified against the Retail 12.0.1 API source.
- The main settings integration is preserved without changes.
