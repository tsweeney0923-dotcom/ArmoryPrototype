# PR #20 focused stabilization

This is the historical report for `38131c3ed7868f06c0166023953efb66de015793`.
The later user-authorized native selling correction supersedes its selling
blocker and protection requirements; see
[PR20_NATIVE_JUNK_SELLING.md](PR20_NATIVE_JUNK_SELLING.md).
The original evidence below is retained, not presented as the current seller state.

**BLOCKED / DRAFT ONLY.** The independent Resource Monitor, pagination and
Settings corrections are locally validated. Automatic grey selling is **not
restored**: the required complete collection-safety evidence was not established.
The assignment's safety stop condition applies. Do not merge or deploy.

**VERIFIED** denotes inspected source or completed local tests. **INFERRED**
denotes conclusions drawn from that evidence. **UNVERIFIED** includes all Retail
runtime, taint, rendering and persistence behavior. **PROPOSED** denotes future
work, not implemented functionality.

## A. Starting branch and commit

- Repository: `C:\Dev\ArmoryPrototype`, independent of the installed addon.
- Branch: `feature/shared-ui-artpack-cleanup`.
- Starting local/remote HEAD: `6d2facbc596d70c9cec5ec2204c28d84bb9b4655`.
- Starting working tree: clean.
- Existing PR: [#20](https://github.com/tsweeney0923-dotcom/ArmoryPrototype/pull/20),
  open, draft and unmerged, targeting `main`.
- Declared target: Retail 12.0.1, TOC Interface `120001`.

## B. Files changed

Only three runtime files, their focused tests/mock, and related documentation:

| File | Change |
| --- | --- |
| [Core/UI/Pagination.lua](../Core/UI/Pagination.lua) | Restore prior wheel ownership and enabled state on detach; retain wrapper/debounce identity. |
| [UI/Performance.lua](../UI/Performance.lua) | Validate measurements and display N/A without invalid arithmetic or GC authorization. |
| [UI/SettingsPanel.lua](../UI/SettingsPanel.lua) | Include visible nested descendants/regions and scroll chrome in content bounds, excluding nested scroll children. |
| [tests/helpers/ui_mock.lua](../tests/helpers/ui_mock.lua) | Model wheel-enabled state and the scroll-child getter. |
| [tests/pagination.lua](../tests/pagination.lua) | Original/newer ownership, enabled/disabled restoration and reattachment coverage. |
| [tests/resource_monitor.lua](../tests/resource_monitor.lua) | Zero, invalid, secret and unavailable measurements; unchanged GC/actions. |
| [tests/settings_theme.lua](../tests/settings_theme.lua) | Nested controls/regions, scroll chrome and excluded inner scrolling content. |
| [SHARED_UI_INTEGRATION_REPORT.md](SHARED_UI_INTEGRATION_REPORT.md) | Link this follow-up and update current lifecycle/measurement/bounds evidence. |
| [MODULAR_ARCHITECTURE_V3.md](MODULAR_ARCHITECTURE_V3.md) | Clarify lifecycle boundaries and the unresolved safety authority. |
| [DARK_OBSIDIAN_ASSET_INVENTORY.md](DARK_OBSIDIAN_ASSET_INVENTORY.md) | Correct the Settings source line shifted by the bounds fix; no asset changes. |
| [PR20_STABILIZATION_REPORT.md](PR20_STABILIZATION_REPORT.md) | This A-N report, API evidence and acceptance checklist. |

No Action Bar, Inventory, Bank, theme implementation, ArtPack, TOC, profile
schema or Enhanced QoL implementation changes are included in this correction.
No installed addon or live SavedVariables files were modified.

## C. ItemSafety implementation

**NOT IMPLEMENTED / BLOCKED.** Existing ItemAPI, ItemClassification, ItemValue,
InventoryIdentity, BankSnapshotSafety and historical Triage identity/protection
definitions were inspected. ItemClassification's `metadataComplete` does not
prove complete collection eligibility: it checks basic item facts, not all
collection classifications.

No always-denied placeholder authority, speculative approval service, new
SavedVariables, hidden enablement flag or transaction code was introduced.
No ItemSafety regression suite exists or is claimed to have passed.

## D. Grey-selling restoration status

**NOT RESTORED.** The existing fail-closed seller state and absent selling toggle
remain. The historical `enhancedQoL.sellGrey` preference/setter is retained, even
when an existing preference is true; it does not authorize transactions.
Auto Repair and junk-value presentation remain unchanged.

The specific blocker is lack of verified complete collectible/non-collectible
classification. The pinned ToyBox UI returns early when item ID/name information
is missing even for a toy it already selected. A nil lookup therefore cannot be
treated as proof that an arbitrary item is not a toy. Mount/transmog queries also
permit missing information, and cosmetic/decor booleans are nullable.

**PROPOSED:** investigate a narrower poor-quality equipment subset with a
positively identified, collected appearance and live equipment/quest checks.
This is not yet a verified safe subset: all other collection/protection
exclusions still need affirmative evidence. Do not enable it based on item
class, missing lookup results or mocked positive cases alone.

## E. Historical protection compatibility

**VERIFIED source observations; no new compatibility implementation.**
Historical Triage used an explicit `item.identity` first, then `guid:`, `link:`
or `id:` keys. Current InventoryIdentity uses `g:` GUID identities and `f:`
signature/bag/slot fallbacks. These representations cannot be assumed equivalent.

The inspected historical records include protected keys, manual decisions,
item-ID reservations, equipment-set completeness, quest associations and
collection statuses. A future service must reconcile these without initializing,
migrating or rewriting the records, and deny when compatibility is uncertain.
Unknown identity representations must not silently bypass protections.

All stored historical fields remain untouched by this patch. Existing historical
preservation, profile and inventory-identity regressions passed; they do not
validate a nonexistent new selling authority.

## F. Resource Monitor corrections

**Root cause:** memory/CPU values entered arithmetic and numeric formatting
without validation. A nil memory result reached `CheckAutoGC` and raised a
comparison error.

The local measurement guard rejects secrets before comparisons, then rejects
nil, non-numbers, NaN, infinities and negative values. Legitimate numeric zero
is preserved. Memory/CPU updater and query functions must be available before
calling them. Unavailable metrics display N/A; invalid memory never reaches GC
arithmetic. Refresh/max/count and FPS formatting are guarded too.

The 1024 KB automatic threshold, 60-second cooldown, combat check, explicit
CPU profiling/reload action and Run GC action are unchanged.

## G. Pagination lifecycle corrections

**Root cause:** detach cleared callbacks but left the wrapper installed and the
wheel enabled, losing the previous owner's lifecycle state.

Attach captures the current handler and `IsMouseWheelEnabled()` state whenever
it installs its reusable wrapper. Detach clears page callbacks and restores the
captured handler/state only if that wrapper still owns `OnMouseWheel`. A newer
external handler and its enabled state are not overwritten. Reattachment
captures/delegates to that newer owner.

The wrapper/debounce state stays with the frame through synchronous Settings
detach/attach rerenders. Existing ordinary scrolling, nested focus priority,
Shift behavior, one-page navigation, boundaries and 150 ms debounce are retained.

## H. Settings boundary findings

**Root cause:** bounds inspected direct children/regions only, so a visible
nested label/control extending beyond its parent's nominal bounds could be
omitted from the scrolling canvas.

Measurement now walks visible descendants and regions. For nested ScrollFrames,
it excludes the designated scroll child, whose offscreen content belongs to the
inner viewport, but still measures other children/regions such as scroll chrome.
The existing coordinate offsets, scrolling, position/profile behavior, preferred
1120 x 820 size, scale fitting and resize behavior are unchanged.

All 66 navigation routes passed mocked traversal. Existing tests retain
small-screen/scale fitting, horizontal/vertical scrolling, Apply offsets,
footer accessibility and combat resize protection. Actual font extents,
scrollbar behavior and overlap on Retail remain **UNVERIFIED**.

## I. Automated test results

**VERIFIED on the correction working tree:**

- Full suite: 28 Lua regression files passed, each in a fresh LuaJIT process.
- Syntax: all 98 repository Lua files compiled without execution.
- TOC: 65 Lua references passed, including load-order requirements.
- Public API: retained names passed against the validator's fixed baseline.
- Settings: 66 navigation routes passed.
- ArtPack: 83 PNGs, 40 registrations and 26 duplicate pairs validated read-only.
- `git diff --check`: passed.

This includes Enhanced QoL merchant/repair and fail-closed tests, Resource Monitor,
pagination lifecycle, Settings, Inventory, Bank snapshot safety, profile,
SavedVariables compatibility, historical retirement and ArtPack regressions.
No existing tests were deleted or weakened.

The three new focused regressions were also run against pre-change source loaded
from Git into memory, without replacing repository files. They reproduced:
pagination's missing detach restoration, Resource Monitor's nil comparison, and
Settings' missing nested bounds. All three pass with the corrected source.

Commands executed from the external repository (variables identify the actual
LuaJIT executable and temporary official embedded Python 3.13.1 runtime):

```powershell
Set-Location C:\Dev\ArmoryPrototype
$env:ARMORY_ARTPACK_ROOT='C:\Program Files\World of Warcraft\_retail_\Interface\Addons\ArmoryPrototype_ArtPack'
$tests=@(Get-ChildItem tests -Filter *.lua -File | Sort-Object Name)
foreach ($test in $tests) {
  & $Lua $test.FullName
  if ($LASTEXITCODE -ne 0) { throw ('Regression failed: ' + $test.Name) }
}
$sources=@(Get-ChildItem -Recurse -Filter *.lua -File)
foreach ($source in $sources) {
  & $Lua -e "assert(loadfile([[$($source.FullName)]]))"
  if ($LASTEXITCODE -ne 0) { throw ('Syntax failed: ' + $source.FullName) }
}
& $Python -B tests\toc_validation.py
& $Python -B tests\public_api_contract.py
& $Python -B tests\artpack_validation.py --artpack-root $env:ARMORY_ARTPACK_ROOT --luajit $Lua
git --no-pager diff --check
```

Every Python exit code was checked explicitly by the executed runner.
Python was initially unavailable; the official temporary runtime was restored
only for required validation, without changing system execution policy.
Mocked results are not Retail verification.

## J. Retail API verification

Evidence uses the pinned [Blizzard UI source mirror, tag 12.0.1](https://github.com/Gethe/wow-ui-source/tree/12.0.1),
not assumptions from another client. No local WoW Knowledge Database was found.

| Check | Pinned source and verified contract |
| --- | --- |
| Container metadata/quality | [ContainerDocumentation.lua:183](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L183): `GetContainerItemInfo(bag, slot)` may return nothing. Its structure at line 757 includes ID/link/count/lock/value flags; quality is nullable. |
| Item identity | [ItemDocumentation.lua:464](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L464): `C_Item.GetItemGUID(ItemLocation)` returns a WOWGUID. Historical/current key matching remains a separate, unimplemented requirement. |
| Vendor/basic facts | [ItemDocumentation.lua:589](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L589): `GetItemInfo` may return nothing; sell price is return 11 and crafting-reagent status return 17. |
| Quest metadata | [ContainerDocumentation.lua:272](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L272): `GetContainerItemQuestInfo(bag, slot)` returns isQuestItem/isActive booleans and nullable quest ID. It does not by itself establish every historical quest association. |
| Equipment sets | [ContainerDocumentation.lua:149](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L149): `GetContainerItemEquipmentSetInfo(bag, slot)` returns nonnullable inSet/setList. No cached completeness assumption is necessary for this live-slot query. |
| Toy collection | [Blizzard_ToyBox.lua:322](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_Collections/Mainline/Blizzard_ToyBox.lua#L322): UI uses `C_ToyBox.GetToyInfo` and explicitly handles missing ID/name. Ownership uses global `PlayerHasToy`, not `C_ToyBox.PlayerHasToy`. Reliable negative classification of arbitrary items remains unverified. |
| Mount collection | [MountJournalDocumentation.lua:234](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/MountJournalDocumentation.lua#L234): mount-from-item ID is nullable. `GetMountInfoByID` at line 273 may return nothing; collected status is return 11, not 10. |
| Appearance collection | [TransmogItemsDocumentation.lua:514](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/TransmogItemsDocumentation.lua#L514): item appearance information may return nothing. Ownership query at line 907 takes a modified appearance ID. Missing information is not proof of non-collectibility. |
| Cosmetic/decor coverage | [ItemDocumentation.lua:1195](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L1195) and [line 1241](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L1241): cosmetic/decor booleans are nullable. Full pet/toy/mount/appearance/decor exclusion coverage is not established. |
| Secret values | [SecureTypes.lua:34](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_SharedXMLBase/SecureTypes.lua#L34): native UI checks `issecretvalue` before indexing/storing values. Container transaction APIs declare `AllowedWhenUntainted`, not unrestricted secret handling. No protected-operation pcall workaround was added. |
| Merchant interactions/transactions | [PlayerInteractionManagerDocumentation.lua:49](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerInteractionManagerDocumentation.lua#L49): interaction checks take PlayerInteractionType and return a boolean. [ContainerDocumentation.lua:575](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L575) defines UseContainerItem's bag/slot and optional arguments. Neither signature proves sale completion; no transaction was introduced. |
| Wheel lifecycle | [SimpleScriptRegionAPIDocumentation.lua:94](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua#L94): EnableMouseWheel takes a boolean and rejects secret arguments; it is a protected function. The getter at line 479 returns a nonnullable boolean. The current owners are addon Settings viewports, not protected gameplay buttons. |
| Nested scroll ownership | [SimpleScrollFrameAPIDocumentation.lua:37](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScrollFrameAPIDocumentation.lua#L37): GetScrollChild returns the designated SimpleFrame. This is excluded from outer-canvas measurement, unlike surrounding scroll chrome. |
| Combat restrictions | Protected API annotations were inspected; no new protected gameplay mutation or selling operation was added. Existing combat guards remain unchanged. Actual Retail lockdown/taint and transaction behavior remain **UNVERIFIED**. |

## K. Remaining risks

- Selling functionality lost during Triage retirement remains a merge blocker.
- Complete collection and historical protection eligibility is not proven.
- No new seller means no live-slot revalidation, sale completion, duplicate-event
  or positive ItemSafety authorization tests can be claimed for a restoration.
- All Retail visual, combat, secret-value and persistence acceptance is pending.
- No theme expansion, Inventory redesign or Action Bar changes were attempted.

## L. Updated PR #20 commit SHA

The verified post-push SHA is reported in PR #20's delivery update and the final
response. `git log -1 --format=%H` identifies the commit containing this report.
The starting commit above is not a claim about the final PR head.

## M. Merge/deployment status

Keep the existing PR open, draft and unmerged for independent review.
Only the existing feature branch is authorized for this delivery.
No merge, deployment, installed addon update, live SavedVariables modification,
force push or replacement PR is part of this work.

## N. Retail acceptance checklist

Do not deploy this blocked branch merely to complete the checklist. Following
separate deployment authorization and resolution/authorization of the selling loss:

1. Confirm Retail 12.0.1 initialization has no new errors.
2. Open Resource Monitor with CPU profiling disabled/enabled; check valid/zero/N/A
   displays, explicit reload action, manual GC, auto-GC threshold/cooldown and combat.
3. Switch Modules/Scaling and non-paginated Settings pages repeatedly; verify
   ordinary scrolling, 150 ms debounce, Shift-horizontal scrolling, nested
   dropdown/slider/scroll focus, Previous/Next and restored wheel ownership.
4. Inspect all Settings categories at small resolutions and multiple UI/module
   scales, including nested panels/scrollbars; footer/navigation must stay usable.
5. Verify Apply/Reset/profile switching, Default/shared-profile protections,
   positions and preferences across a user-triggered reload.
6. Verify Inventory/Bank live/cached tooltips, manual categories and bank guards,
   Auto Repair, Modern Armory and existing theme switching remain unchanged.
7. Confirm the current blocked state never automatically sells items, including when a historical
   sellGrey preference is true. Do not infer restored selling from repair tests.
8. Before any future seller is approved, test protected/manual/reserved/quest/
   equipment-set/uncollected/unknown/cached items, stale slot identity/count,
   merchant close/repeated events and combat. Require confirmed sale outcomes,
   not attempted-transaction success messages.
