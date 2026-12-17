# Enhanced QoL Audit

## Scope and evidence

Audited `Core/EnhancedQoL.lua`, `Core/EnhancedQoLPlus.lua`, the QoL controls in
`UI/SettingsPanel.lua`, the account-wide settings defaults in `Core/Settings.lua`,
the add-on load order in `ArmoryPrototype.toc`, and the module registry in
`Core/ModuleManager.lua`. The declared client target is Retail interface
`120001` (`ArmoryPrototype.toc:1`).

Merchant repair behavior was checked against the Retail 12.0.1 Blizzard UI
source snapshot mirrored in `Gethe/wow-ui-source`, tag `12.0.1`, commit
`078d0cf7512bfc9c83c576ae83d14ef6a173ea3b`. The UI source verifies the merchant
repair call patterns and guild-funds calculation below. It does not document
whether an add-on may invoke these calls from a non-hardware event or whether
they are protected APIs; those details remain **UNVERIFIED**. No new Blizzard
API calls were added beyond the verified guild-funds queries described below.

## Verified Retail 12.0.1 repair references

- [`MerchantFrame.lua:900-926`](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L900-L926) reads `(repairAllCost, canRepair)` from `GetRepairAllCost()`, gates repair controls on `CanMerchantRepair()`, and displays guild repair when `CanGuildBankRepair()` allows it.
- [`MerchantFrame.xml:242-260`](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.xml#L242-L260) uses `RepairAllItems()` for personal repair and the `canRepair` result to enable/disable repair.
- [`MerchantFrame.xml:340-382`](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.xml#L340-L382) calculates available guild repair funds as the lesser of `GetGuildBankWithdrawMoney()` and `GetGuildBankMoney()`, except a `-1` withdrawal limit means the full bank balance. It explicitly notes that a guild repair may require personal funds for a shortfall, then invokes `RepairAllItems(true)` after checking `CanGuildBankRepair()`.
- The source calls the personal repair action with no arguments and the guild action with `true`; the implementation now follows those call forms. The UI source does not inspect a return value from `RepairAllItems()`, so local `pcall` handling can surface thrown errors but cannot prove success if the API silently fails.

The other APIs in Enhanced QoL Plus and the exact secure/protected restrictions
for event-driven repair remain **UNVERIFIED** against this source.

## Existing behavior

| Area | Finding |
| --- | --- |
| Merchant conveniences | **VERIFIED:** Opt-in grey-item selling and personal/guild repair are implemented in `Core/EnhancedQoL.lua:8-113`. Preferences are stored account-wide under `ArmoryPrototypeDB.enhancedQoL`; both options default off. Retail source verifies that `GetRepairAllCost()` returns cost and a `canRepair` flag, and that guild repair may use personal funds for any shortfall. |
| Status panel | **VERIFIED:** `Core/EnhancedQoL.lua:117-201` reports equipped-item durability, bag capacity, grey-item count/value estimate, and merchant repair cost. The durability and capacity controls use the existing settings keys in `Core/Settings.lua:8` and `UI/SettingsPanel.lua:600-613`. |
| Dungeon HUD | **VERIFIED:** `Core/EnhancedQoLPlus.lua:84-187` reports configured spell cooldowns, a configured interrupt cooldown, challenge-mode status/key/deaths/elapsed time, bag free space, equipment sets, scenario name, recent loot, and group membership. |
| Utility bar | **VERIFIED:** Configured item IDs populate secure item-action buttons. Attribute changes and preset repositioning are deferred while `InCombatLockdown()` is true and retried at `Core/EnhancedQoLPlus.lua:188-227,234-248`. |
| Presets | **VERIFIED:** Dungeon, Raid, Solo, and Minimal presets position the QoL HUD and utility bar; Custom leaves the current positions alone (`Core/EnhancedQoLPlus.lua:204-212`). These are QoL-owned frames, not profile layouts. |
| Persistence | **VERIFIED:** QoL preferences are in account-wide `ArmoryPrototypeDB.enhancedQoL` (`Core/EnhancedQoL.lua:8-16`) and `ArmoryPrototypeDB.enhancedQoLPlus` (`Core/EnhancedQoLPlus.lua:20-26`), outside profile snapshots. Recent-loot entries are held in a Lua-local table (`Core/EnhancedQoLPlus.lua:65,229-232`) and do not persist across reloads. |
| Settings | **VERIFIED:** Existing identifiers and controls are in `UI/SettingsPanel.lua:600-703`. QoL is absent from the module registry in `Core/ModuleManager.lua:3-19`; individual feature preferences control behavior, but there is no global QoL module toggle. |
| Events and performance | **VERIFIED:** Each QoL file creates one local event frame and registers its events once when loaded (`Core/EnhancedQoL.lua:217-229`, `Core/EnhancedQoLPlus.lua:234-252`). No QoL `OnUpdate` loop exists. The Plus HUD always schedules one two-second ticker; its callback refreshes only while the HUD option is enabled (`Core/EnhancedQoLPlus.lua:251-252`). The base panel scans bags on inventory events to produce its capacity/junk summary. |

## Incomplete or placeholder behavior

- **VERIFIED:** `newItemHighlight` is initialized in `Core/EnhancedQoLPlus.lua:15` and exposed as a Settings toggle in `UI/SettingsPanel.lua:650-651`, but no item-highlighting behavior reads it.
- **VERIFIED:** `itemLevel` and `battleRes` are initialized in `Core/EnhancedQoLPlus.lua:15-16` but have no behavior or Settings controls.
- **VERIFIED:** The group summary explicitly labels party cooldowns “unverified” (`Core/EnhancedQoLPlus.lua:169-174`); it does not observe other players' cooldowns.
- **VERIFIED:** Recent loot is session-only. The handler records loot chat text in `Core/EnhancedQoLPlus.lua:244-247`, ignores nil/non-string/secret messages, and does not provide a separately verified acquisition event or bank-transfer classification.
- **INFERRED:** A preference's existence or a Settings control does not make the feature implemented; the three unused preferences above are incomplete, not complete roadmap features.

## Verified defects addressed

- **VERIFIED:** `autoRepair()` (`Core/EnhancedQoL.lua:50-102`) only checked personal funds when `GetMoney` existed, and guild mode checked permission but not available guild funds. The Retail UI source confirms guild repair can spend personal funds when guild funds are short. Missing or failed money checks must not authorize repair.
- **IMPLEMENTED:** Personal repair now fails closed if `GetMoney()` is unavailable, errors, or returns unusable data. Guild repair checks permission and available funds using the same withdrawal-limit/balance formula as Retail UI before calling `RepairAllItems(true)`; insufficient or unknown funds skip the repair. Personal repair mirrors the Retail UI's no-argument call.
- **UNVERIFIED:** Guild funds can change between the pre-check and `RepairAllItems(true)`, potentially allowing Blizzard to charge personal funds despite the pre-check. The UI source itself calls out a remaining limitation in accurately determining the amount left to withdraw; no atomic reserve/check-and-repair API was found in the inspected UI source. The pre-check therefore cannot guarantee that guild mode never spends personal funds.
- **VERIFIED:** `GetRecentLoot()` (`Core/EnhancedQoLPlus.lua:229-232`) returned the live internal history table. A caller could mutate it, bypass the history limit, or change displayed history.
- **VERIFIED:** `SetOption()` (`Core/EnhancedQoLPlus.lua:29-46`) accepted any value matching the existing Lua type, including out-of-range numeric values, invalid layout names, and arbitrary tables for ID lists. Such values could be persisted and consumed by runtime behavior.

## Combat and integration boundaries

- **VERIFIED:** The utility button attributes and preset anchors are not updated by their QoL functions during combat; work is queued for `PLAYER_REGEN_ENABLED`.
- **VERIFIED:** The Retail merchant XML wires repair calls to button `OnClick` handlers, while this add-on attempts them on `MERCHANT_SHOW` only after a combat-lockdown check. **UNVERIFIED:** API protected/hardware-event rules for that add-on invocation are not specified in the inspected UI source; live client validation is still required.
- **UNVERIFIED:** Repair-funds and merchant method usages are checked against the Retail 12.0.1 UI snapshot above. Other container, durability/item-info, cooldown, equipment-set, scenario, and challenge-mode APIs still require source verification.
- No shared infrastructure, Bags, QuestTracker, Settings panel, theme files, or TOC changes are required or included. There is no identified shared-infrastructure dependency for the corrections in this audit.

## Validation and in-game regression checklist

`tests/enhanced_qol.lua` contains mocked checks for account-wide SavedVariables
preservation, option validation, recent-history isolation/bounds and nil/secret
messages, personal/guild repair funds, and repair errors. **UNTESTED:** execution
was attempted with `lua tests/enhanced_qol.lua` but failed because `lua` is not
installed. No system packages were installed. Static TOC reference and
whitespace checks passed.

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
- Exact protected/hardware restrictions for event-driven repair, guild-bank balance races, and success detection when repair APIs do not throw remain unverified.
- QoL APIs outside merchant repair remain unverified against Retail 12.0.1.
- New-item highlighting, item-level overlays, and battle-resurrection availability remain unimplemented.
- Recent-loot history is not persisted; the QoL module has no global ModuleManager toggle.
- The Plus ticker remains scheduled while the HUD is disabled, although its callback skips refresh work.
- The ticker lifecycle was left unchanged because cancellation behavior is not verified against the Retail 12.0.1 API source.
- The main settings integration is preserved without changes.
