# Retail integration repair V3: incomplete

## Release status

**Not ready for deployment or Retail testing.** Automated mock and static
checks pass, but two requested categories remain incomplete and live Retail
bank, merchant and UI behavior is unverified. This is partial source work,
not a release candidate. No V3 deployment has been made.

Branch: `integration/master-reconciliation`

Starting HEAD: `345ec0c0597bdb3f4d5baa6dd9fd92c3b302ca87`

V3 commit: the commit containing this report; obtain its SHA with
`git log -1 --format=%H -- RETAIL-INTEGRATION-REPAIR-V3.md`.

The installed addon is
`C:\Program Files\World of Warcraft\_retail_\Interface\AddOns\ArmoryPrototype`.
The separate `ArmoryPrototype_ArtPack`, SavedVariables, account settings, main
branch and development branches were not modified. The installed client reports
version `12.1.7.71586`; the addon TOC targets interface `120107`. WoW was
running at the last check (PID 13784). Deployment was withheld because WoW is
running and the V3 acceptance criteria are incomplete.

The pre-change recovery point is
`C:\Dev\ArmoryBackups\retail-v3-recovery-20261228-082907`. All 230 listed
working-tree files passed SHA-256 verification; `git bundle verify` passed.
Previous deployment backups were preserved.

## Triage retirement and item architecture

Triage modules and the Triage tooltip presenter are removed from the TOC and
source, along with their obsolete tests. A case-insensitive search of active
`Core`, `Modules`, and `UI` Lua files found only a historical-data migration
reference in `JunkManager.lua` and a descriptive comment in `ItemValue.lua`;
there is no active `ns.Triage`, `CanAutoVendor`, or `SellAllJunkItems` call.
Historical `ArmoryPrototypeDB.triage` data is retained. Recognizable protection
and manual-junk records are migrated without deleting the original; unknown
protection records block automatic selling. Unresolved instance protections
require a verified GUID.

The existing shared `ItemClassification` metadata cache and category engine
provide deterministic built-in assignment, ordered custom rules, custom
categories, assignments, search, sorting, item quality/level, binding and
expansion facts. Unknown items go to a visible Unclassified category. Delayed
metadata completion refreshes a relevant visible category without requesting a
new bag capture.

Current built-in category labels, in initial order:

- Equipment, Equipment Sets, Upgrade Candidates, Bind on Equip, Soulbound,
  Warbound, Weapons, Armor, Accessories, Profession Tools, Profession
  Equipment, Consumables, Food and Drink, Potions, Flasks and Containers.
- Crafting, Crafting Reagents, Enchantments, Gems, Optional Reagents;
  Crafting / Herbs, Ore and Stone, Cloth, Leather and Scales, Gems,
  Enchanting Materials, Engineering
  Materials, Inscription Materials, Cooking Ingredients, and Other Reagents.
- Recipes and Recipes / Alchemy, Blacksmithing, Enchanting, Engineering,
  Inscription, Jewelcrafting, Leatherworking, Tailoring, Cooking, Fishing and
  Other Professions.
- Profession / Alchemy, Blacksmithing, Enchanting, Engineering, Herbalism,
  Inscription, Jewelcrafting, Leatherworking, Mining, Skinning, Tailoring,
  Cooking, Fishing and Other; Quest Items, Toys, Mount-related Items,
  Collections, Junk, Miscellaneous and Unclassified.

Quest, equipment-set, upgrade-eligible, toy and binding groupings use
positively verified metadata. Upgrade Candidates means eligible for the
item-upgrade system, not an asserted improvement over equipped gear.
Profession subcategories use the item profession subclass, not a claim that
all reagents are mapped to every profession that uses them. **Profession
Knowledge** and a distinct **Equipped Gear** view remain unimplemented:
no reliable general knowledge-item signal was established, and equipped
items are not bag slots and require a separately designed read-only or
equipment-aware view. Unknown information stays visible rather than being
classified by guesswork. Complete classification and actual client API
behavior remain unverified in Retail.

## Junk, inventory status and merchant handling

`JunkManager` evaluates individual player bag slots 0 through 5, including the
reagent bag. It checks slot identity, count, quality, lock/value flags,
protection, quest information, equipment-set membership and positive vendor
price, and revalidates the slot immediately before sale. Enhanced QoL remains the seller and verifies the
merchant session, visibility, combat state and enabled preference. Manual
non-grey selling requires a separate opt-in that defaults off. Unavailable
information fails closed; an invalid historical protection can block all
sales until resolved. Protection and manual junk controls are available through
inventory and settings.

The status derives from the inventory snapshot rather than a second live bag
scan. Failed or stale asynchronous captures retain the previous snapshot and
mark it stale. Stack counts and item quantities are separate; items with known
zero vendor value are excluded, and unresolved vendor eligibility makes counts
and value incomplete rather than exact. This status is an estimate, not proof
that every counted item can currently be sold: it can include protected or
locked items. Protected stacks and quantities, unresolved stacks, unknown
protection state, zero totals, and asynchronous metadata completion now have
focused mock regressions. Real client events and values remain unverified.

Merchant close now emits at most one confirmed personal-repair summary. It
does not fabricate junk proceeds or unavailable repair values. Guild/personal
repair settings remain. Mocked tests do not establish that actual sales,
repair accounting or server response timing behave correctly in Retail.

## Profiles, bank, minimap and tooltips

- Shared user-created profiles can be edited directly without the prior shared
  confirmation or duplicate workflow. Default-profile and combat protections
  remain. Mock tests cover profile and Layout Editor persistence.
- Bank metadata fallback reads the tenth `GetItemInfo` return for the icon.
  Live-only mode no longer includes cached tab IDs, and category and unified
  views expose only successfully verified empty slots on the active live tab.
  Mock regressions cover live deposits and withdrawals, native tab changes,
  read-only nonselected/cached tabs, unreadable slots, closing, and Blizzard
  UI restoration. Actual personal/reagent/Warband behavior and secure
  interaction have not been validated in Retail.
- Minimap position scaling, shape and follow-theme profile restoration were
  corrected and mocked tests added. When available, Dark Obsidian falls back
  to the existing Modern Armory Art Pack circle/square borders; the pack does
  not provide dedicated Dark Obsidian minimap border registrations. Actual
  appearance, drag, Apply/Cancel and reload require in-game checks.
- The old global Triage presenter is no longer loaded. The original code
  unconditionally called `tooltip:HookScript('OnTooltipSetItem', callback)`
  even on Retail tooltip frames that do not support that script; the callback
  itself was a function. The earlier fix at `345ec0c` checked supported scripts
  and used the Retail tooltip processor. Inventory buttons retain
  ordinary item, vendor, protection and item-location tooltip handling. No
  replacement global tooltip hook was added. Mock regressions cover absent
  tooltip frames, repeated construction without duplicate hooks, protection,
  and delayed vendor refresh without a bag capture. Retail verification remains.
- Movable Layout Editor overlays are explicitly below the control bar.
  Mock tests exercise the Apply/Cancel buttons and persistence; actual Retail
  Settings overlap and hit-testing remain unverified.

## Research and API evidence

The requested `TheMouseNest/Baganator` URL and the older `plusmouse` URL returned
404. A public [Baganator repository](https://github.com/doneykoo/Baganator)
contains an MIT license, but its status as the current official source was not
established. [Baganator's Wago listing](https://addons.wago.io/addons/baganator)
describes custom categories, one-category priority, equipment-set categories,
bank views, sorting, search and offline inventories. The
[Bagnon repository](https://github.com/Jaliborc/Bagnon) describes unified bags,
search and cross-character cached bank browsing; its TOC states all rights
reserved. Baganator source reviewed includes category assignment with delayed
search and sort, cached multi-key ordering, a separate junk-plugin interface,
and character/Warband views that distinguish live state and selected tabs.
Its bag-transfer interface delegates vendor transfers and checks account-bank
item eligibility. Bagnon was reviewed at a higher level and its frame source
was inspected. No third-party code was copied or added as a dependency; this
is a bounded architectural comparison, not a comprehensive third-party audit.

The public [Blizzard generated container API documentation](https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua)
describes table-valued `GetContainerItemInfo` and `GetContainerItemQuestInfo`,
including the checked fields, and `UseContainerItem`. This public live branch
is supporting API evidence, not proof of the exact installed client behavior.

## Files changed

Modified:

- `ArmoryPrototype.toc`
- `Core/EnhancedQoL.lua`, `Core/Items/ItemClassification.lua`,
  `Core/ModuleManager.lua`, `Core/ProfileManager.lua`,
  `Core/ThemeManager.lua`
- `Modules/Bags/BankData.lua`, `Modules/Bags/BankWindow.lua`,
  `Modules/Bags/CategoryEngine.lua`, `Modules/Bags/InventoryCategories.lua`,
  `Modules/Bags/InventoryData.lua`, `Modules/Bags/InventoryWindow.lua`
- `Modules/Minimap/Minimap.lua`
- `UI/CategorySettings.lua`, `UI/LayoutEditor.lua`, `UI/SettingsPanel.lua`
- `tests/artpack_integration.lua`, `tests/bank_currency.lua`, `tests/bank_scroll.lua`,
  `tests/enhanced_qol.lua`, `tests/inventory_categories.lua`,
  `tests/inventory_data_capture.lua`, `tests/inventory_packing.lua`,
  `tests/layout_persistence.lua`, `tests/merchant_accounting.lua`,
  `tests/profile_management.lua`, `tests/public_api_contract.py`,
  `tests/settings_theme.lua`, `tests/theme_manager.lua`,
  `tests/toc_validation.py`

Added:

- `Modules/Bags/JunkManager.lua`
- `tests/junk_manager.lua`, `tests/junk_selling.lua`,
  `tests/minimap_profile.lua`
- `RETAIL-INTEGRATION-REPAIR-V3.md`

Deleted:

- `Core/UI/ItemTooltipPresenter.lua`, `Modules/Bags/Triage.lua`,
  `Modules/Bags/Triage/TriagePersistence.lua`,
  `Modules/Bags/Triage/TriageValuation.lua`,
  `Modules/Bags/Triage/TriageExplanation.lua`
- `tests/triage.lua`, `tests/triage_persistence.lua`,
  `tests/triage_retirement.lua`, `tests/triage_tooltips.lua`

## Validation results

- Full top-level Lua regression suite: **47 passed, 0 failed** with the
  installed Art Pack available to the integration test.
- Lua syntax: **183 files passed**.
- Python TOC check: **131 referenced Lua files passed**, including load order
  and rejection of retired Triage references.
- Python public API contract check: passed.
- Python Art Pack audit: **83 PNGs, 40 registrations, 26 duplicate pairs**;
  image rendering was not verified.
- `git diff --check`: passed. No active Git hooks were found.
- Recovery manifest: **230 SHA-256 checks passed**; Git bundle verified.
- Final automated failures: **none**. During development, the new inventory
  test initially failed due to a test-harness assertion placed inside its event
  loop; the test was corrected and subsequently passed.
- Not executed: real in-game Retail tests; live bank transfers and merchant
  sales; visual/hit-testing of Settings and Layout Editor; real minimap
  rendering/drag/reload; profession-knowledge and equipped-gear category
  acceptance tests, because those categories are not implemented.

The passing tests use mocks or static checks except for reading and loading
the real optional Art Pack registration. They do not prove Retail operation.

## Remaining work and Retail checklist

1. Establish a reliable profession-knowledge item signal and implement and
   test that category; design and test a safe equipped-gear view without
   treating equipped slots as live bag slots.
2. Verify all required live bank/tab/transfer and cached read-only behavior,
   Blizzard UI restoration, merchant sales, Settings/Layout Editor hit-testing,
   minimap behavior and tooltip display in Retail.
3. Rerun all automated checks after the missing functionality is completed
   and prepare a complete staged candidate.
4. Before any deployment, independently recheck that WoW is closed, verify a
   new installed-addon backup, preserve the Art Pack and SavedVariables, stage
   and hash-verify the candidate, replace with rollback protection, and verify
   installed hashes.
5. In Retail, manually test inventory, categories and search; protected, grey,
   non-grey and unresolved merchant items; merchant close and repair messages;
   personal/reagent/Warband bank tabs and transfers; cached offline browsing;
   shared profiles and Layout Editor; minimap shape/theme/drag/reload; and item
   tooltips. Do not treat this checklist as already passed.
