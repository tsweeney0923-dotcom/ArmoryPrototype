# Shared UI integration: development evidence and Retail checklist

## Delivery status

The historical focused PR #20 follow-up is recorded in
[PR20_STABILIZATION_REPORT.md](PR20_STABILIZATION_REPORT.md). Its selling blocker
is superseded by the explicit policy decision and native implementation in
[PR20_NATIVE_JUNK_SELLING.md](PR20_NATIVE_JUNK_SELLING.md).

**DRAFT / RETAIL ACCEPTANCE PENDING.** The user explicitly removed historical
Triage protection requirements from automatic junk selling. Auto Sell Junk is
restored using the existing opt-in `sellGrey` preference and Blizzard's native
API, with merchant-session and combat guards. Historical data is retained and
is not selling authority. No ItemSafety service or per-item seller is introduced.
Do not merge or deploy this branch.

**VERIFIED** means inspected source or completed local tests. **INFERRED** means
a conclusion from that evidence. **UNVERIFIED** includes all Retail rendering and
runtime behavior. **PROPOSED** includes any
future artwork consumers. Mocked tests are not in-game verification.

## A. Starting repository state

- Installed repository: `C:\Program Files\World of Warcraft\_retail_\Interface\Addons\ArmoryPrototype`.
- Installed branch: `main`, HEAD `afe623b302aa2f808d6f197565698f020a3f68af`.
- Remote main baseline: `32520410dd55824386124d7b80371dee9f9c5192`.
- Local main already contained `2b8072e`, `e44b57b` (Retail hook repair), and
  `afe623b` (tooltip detail/responsive Settings repair).
- Four uncommitted Settings modernization files existed. They were preserved,
  not discarded, committed in place, or deployed over.

## B. Preserved uncommitted Settings work

The exact four-file patch was copied into the independent checkout; SHA-256
comparisons established matching source contents before implementation.
Commit `0f4e571d1ff1a6c70de6cbea366a0935afd5f5fe` preserves:

- `UI/SettingsPanel.lua`
- `UI/CategorySettings.lua`
- `tests/settings_theme.lua`
- `docs/OBSIDIAN_TRIAGE_TOOLTIPS.md`

All 26 baseline Lua regression files passed there before integration.

## C. Development workspace/worktree status

Development uses an independent, non-hardlinked clone at
`C:\Dev\ArmoryPrototype`, not a linked worktree in the installed repository.
The installed branch, files, Git metadata, other branch and worktree registrations
are unchanged. Existing backups were untouched; their content/restorability
was not independently validated. Live SavedVariables were never modified.

This checkout is the development source, not an automatic deployment target.
Rollback is to the preservation commit within this external checkout using
normal, explicitly authorized Git operations. Do not reset the installed tree
or overwrite user data. A future deployment requires separate authorization.

## D. Branch and commits

Branch: `feature/shared-ui-artpack-cleanup`. It retains the three existing local
main commits and the dedicated preservation commit above. Integration commit:
`19f792b0935da2c80411926a9e38323bc03fe056`. Citation correction:
`f0de2f302d9db9760eee6cad5edb8222855750b2`. The subsequent delivery-record
commit is identified in the final response and the branch log.
No main commit, force push, rebase, merge or branch deletion is authorized here.

## E. Shared SettingsControls implementation

`Core/UI/SettingsControls.lua` is the authoritative typed-widget implementation.
It provides shared tokens, labels, action styling, `CreateFactory`, pooled
toggles, segmented selectors, dropdowns, sliders, `RefreshControl` and
`RefreshTheme`. Factory methods are bound closures called with dot syntax.

- Factories own presentation and widget reuse, not preferences.
- SettingsPanel owns navigation, page composition, registration and Apply.
- Modules retain preference APIs; ProfileManager retains ownership/safeguards.
- Reset hides/releases pooled controls and clears callbacks.
- Callback identity prevents stale menu/slider callbacks from writing after
  page or profile changes.
- Theme registries are namespace-owned weak tables, not new global variables.
- UI/Theme refreshes shared controls even without opening Settings.
- TOC loads both shared UI libraries after ThemeManager and before consumers.

## F. Boolean control conversion inventory

All active Settings boolean rows delegate to the shared switch: General/module
enablement, appearance, Inventory/categories, Bank presentation, Enhanced QoL,
Action Bars, Cast Bars, Unit Frames, Quest Tracker, Whispers, Minimap,
tooltips and developer preferences, where those controls actually exist.
The module-reload reminder also uses it.

Other owned interfaces converted:

| Interface | Boolean controls | Actions retained |
| --- | --- | --- |
| Layout Editor | Grid, Snap | Apply Moves, Cancel |
| Resource Monitor | Auto GC | Enable/Disable CPU (Reload), Run GC, Close |
| Legacy CastBarOptions | Enabled | Existing actions; file is not TOC-loaded |

Two-choice preferences use segments; multi-choice preferences use dropdowns;
numeric preferences use sliders. Existing Apply/Reset/profile behavior remains.
Triage controls remain removed. The restored Auto Sell Junk toggle uses the
existing `sellGrey` key, with no secondary enablement flag. Secure Action Bar `CheckButton` frames are gameplay
buttons, not boolean configuration, and remain untouched.

## G. Settings layout corrections

Preferred size remains 1120 x 820. Screen/scale fitting and shared resize
handling preserve position preferences. Navigation/header/footer are outside
the scrolling content viewport. Narrow/short categories scroll horizontally/
vertically rather than shrink text or buttons. Reset Page, Apply and Close
remain anchored and accessible; Reset to Defaults uses a separate footer row.
Content bounds include visible nested controls/regions and nested scroll chrome,
but exclude nested scroll children owned by their inner viewport.

The former Personal Notes/Tooltip Detail overlap is obsolete because Triage
Settings are retired. Categories retain numeric-row spacing and shared-profile
safeguards. No Settings pages, preferences, hidden flags or slash commands
were added. Narrow Layout Editor toolbars wrap switches/actions instead of
clipping the newly shared controls.

## H. Shared pagination implementation

`Core/UI/Pagination.lua` exposes `Attach(owner, options)` and `Detach(owner)`.
Options provide `getPage`, `getCount`, `onChange` and optional `enabled`.
No separate page state or SavedVariables are introduced.

- Down/up moves exactly one page; first/last boundaries clamp.
- A 150 ms debounce prevents rapid multi-page jumps.
- Existing ordinary scrolling executes first. Paging occurs only when offsets
  did not change, at a content boundary.
- Nested ScrollFrames, sliders and dropdown focus block owner pagination.
- Shift-horizontal scrolling, sidebar scrolling and disabled/hidden panels
  retain priority.
- Reattachment replaces callbacks without stacking wheel handlers.
- Detach restores the previous handler and wheel-enabled state only while its
  wrapper owns the script, preserving newer external ownership. The reusable
  wrapper/debounce state survives synchronous Settings rerenders.
- Previous/Next and wheel navigation use the same existing page callbacks.

Integrated actual paginated content: General > Modules and General > Scaling,
five module rows per page. Empty lists retain a valid one-page indicator.
Action Bar secure gameplay page state is deliberately not UI pagination.

## I. Obsidian Triage removal report

Removed five Triage-only Lua/TOC entries: Triage, TriagePersistence,
TriageValuation, TriageExplanation and ItemTooltipPresenter. Removed active
Inventory/Bank annotations, menus, view mode, tooltip sections, Settings,
cached candidate API and `/armorytriage`. Three obsolete Triage suites are
replaced by retirement/historical-data coverage.

Native Inventory/Bank tooltips, cached warnings, vendor values, indicators
and item-location append/refresh remain. Legacy Triage view selections fall
back to Categories without rewriting stored layout fields. The obsolete
presenter's invalid Retail hook is no longer an active initialization path.

Automatic grey selling formerly depended on `Triage:CanAutoVendor`.
The user explicitly removed that policy from this feature. Its replacement is
a single native request per valid merchant session, controlled only by the
existing `sellGrey` preference. There is no custom eligibility authority or
manual fallback. Historical Triage records remain unchanged. Auto Repair remains.

## J. Shared services preserved

ItemAPI, ItemClassification, ItemValue, InventoryIdentity, CategoryEngine/
InventoryCategories, CategoryPacking, ItemLocations, BankSnapshotSafety,
ProfileManager/ProfileSchema and window/layout infrastructure remain.
ItemValue has real Inventory/EnhancedQoL consumers and was not removed.
Bank click/drag/receive-drag transaction guards and cached read-only behavior
are unchanged. Category overrides, rules, grouping/search and cache ownership
remain in existing modules.

## K. SavedVariables compatibility

No live data was opened for writing. No schema migration, purge or reset is
introduced. Historical decisions, protection records, notes, preferences,
profile fields and unknown Triage fields remain stored and inactive.
Inventory capture retains unknown historical snapshot/profession fields and
known-recipe records; removed Triage-only scans/cache writes no longer refresh
obsolete data. Account-wide QoL preferences are not copied into profile
snapshots. Default and shared-profile safeguards remain.

## L. Dark Obsidian asset inventory

See `DARK_OBSIDIAN_ASSET_INVENTORY.csv` for all 83 PNGs and
`DARK_OBSIDIAN_ASSET_INVENTORY.md` for evidence/consumer mapping.

- 40 registered paths: 14 Settings backgrounds and 26 minimap borders.
- 43 reserved/unregistered images; 13 are Dark Obsidian images.
- 26 SHA-256 duplicate pairs.
- The one-byte extensionless filler is not an image.
- All PNGs passed signature/dimensions/chunk bounds/CRC/IDAT/IEND validation.
- Registration paths exist; actual client loading/decoding/rendering remains
  **UNVERIFIED**. Intended purposes inferred from filenames are marked as such.

## M. ArtPack integration and theme coverage

The optional pack remains read-only and separate from core logic. Dark Obsidian
registers only a Settings background; no Dark minimap image exists. Its other
13 images have no consumers and were not forced into unrelated frames.

Settings/navigation/shared controls, Layout Editor and Resource Monitor use
shared palette refresh. Inventory/Bank, Cast Bars and Minimap retain existing
accent/artwork ownership. Whispers, Action Bars and native tooltips have no
new Dark image consumer. Coverage limitations are explicit in the asset report.

Real registration source plus mocked core tests cover absent/late providers,
Dark/Modern background replacement, minimap shapes, shared-control refresh,
unchanged positions, no extra widgets and mocked reload persistence. Texture
path traversal is rejected using pure Lua validation. Modern Armory stays the
default; the optional pack is not required.

## N. Resource Monitor modernization

Preferred size is 480 x 320, fitted to screen/scale. Metrics scroll; narrow
footers stack. Auto GC uses the shared switch. CPU profiling and Run GC stay
explicit actions. CPU's existing user-click reload behavior is retained; no
automatic Retail reload was performed.

Labels distinguish addon memory, cumulative CPU time, measured refresh/update
time, refresh sampling count, client FPS and automatic-GC cooldown. Cumulative
CPU time is not per-frame overhead. Existing GC threshold (1024 KB), cooldown
(60 seconds), combat behavior and algorithm are unchanged.
Missing/invalid/secret measurements display N/A, while valid zero remains zero.
Invalid memory never authorizes automatic GC or enters its arithmetic.

## O. Regression test results

**VERIFIED:** all 28 `tests/*.lua` files pass in fresh LuaJIT processes;
all 98 remaining/new Lua files pass syntax compilation.
Settings smoke testing traverses 66 existing navigation routes.

Focused coverage includes shared state/callbacks/disabled/reuse/theme behavior,
Apply/Reset/profile guards and stale callbacks, numeric release commits,
small-screen/scale/content/footer behavior, real Settings page indicators and
staged-state retention, standalone nested-scroll/debounce/boundaries, Layout
Editor wrapping/toggles/persistence/combat, Resource Monitor controls and GC,
Triage retirement/history, Inventory and Bank safety, and actual pack registration.

Executed from the external checkout with LuaJIT at
`C:\Users\Drecan\AppData\Local\Programs\LuaJIT\bin\luajit.exe` and a temporary
official embedded Python 3.13.1 executable in this session's
`files\python-validation\python.exe`:

```powershell
Set-Location C:\Dev\ArmoryPrototype
$env:ARMORY_ARTPACK_ROOT='C:\Program Files\World of Warcraft\_retail_\Interface\Addons\ArmoryPrototype_ArtPack'
$tests=@(Get-ChildItem tests -Filter *.lua | Sort-Object Name)
foreach ($test in $tests) { & $Lua $test.FullName }
$sources=@(Get-ChildItem -Recurse -Filter *.lua -File)
foreach ($source in $sources) { & $Lua -e "assert(loadfile([[$($source.FullName)]]))" }
& $Python -B tests\toc_validation.py
& $Python -B tests\public_api_contract.py
& $Python -B tests\artpack_validation.py --artpack-root $env:ARMORY_ARTPACK_ROOT --luajit $Lua
git --no-pager diff --check
```

The executed runner checked every exit code and failed explicitly on errors.
`$Lua`/`$Python` denote those executable paths; substitute your installed Python
when reproducing after temporary-runtime cleanup.

## P. Public API and TOC validation

**VERIFIED:** normal Windows TOC validation passes 65 Lua references, including
shared-service presence, library order and retired-entry absence. Paths now
normalize with `as_posix()`; no temporary in-memory patch is needed.
Public API name-contract validation passes with explicit Triage namespace and
BankData candidate-method retirement; no unrelated removals are permitted.
ArtPack validation passes 83 images/40 mappings/26 duplicate pairs.
`git diff --check` passes. API-name checks are not proof of runtime behavior.

Newly used/reviewed Retail contracts are documented in the version-pinned
[12.0.1 Blizzard API source](https://github.com/Gethe/wow-ui-source/tree/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated):
`SimpleFrameAPIDocumentation.lua` (`SetResizable`, `SetResizeBounds`),
`SimpleScriptRegionAPIDocumentation.lua` (`GetScript`, mouse-wheel handlers),
`InputDocumentation.lua` (`GetMouseFoci`, table of ScriptRegions), and
`PerformanceDocumentation.lua` (global addon CPU/memory update/query functions).
The performance functions are not invented `C_AddOns` methods.

## Q. Retail acceptance checklist (not performed)

Perform only after separately authorizing deployment of an acceptable branch.
Do not modify live SavedVariables or auto-reload the client.

- [ ] Settings: shared switch appearance/disabled states, every category,
  alignment, Apply, Reset Page, protected Default/shared profiles, profile
  switching and preferences after manual `/reload`.
- [ ] Settings: 1120 x 820 preference, drag position, resize/reopen, low
  resolutions and UI scales, horizontal/vertical scrolling, fixed footer.
- [ ] Pagination: Modules and Scaling down/up, Previous/Next, indicators,
  first/last/rapid input, preserved pending changes, ordinary/nested/sidebar
  scroll priority, dropdowns and sliders.
- [ ] Inventory: keybinding, live/cached characters, categories/custom rules/
  overrides, search, scrolling, resize, native item tooltips, vendor values,
  indicators and item locations; no Triage sections or duplicate annotations.
- [ ] Bank: Character/Warband tabs, currencies, cached warnings/read-only
  behavior, live click/drag guards and accurate item tooltips. Never test a
  transaction on a valuable item merely to demonstrate safety.
- [ ] Themes: Modern Armory to Dark Obsidian and back, ArtPack absent/late,
  selected minimap shapes, no stale/missing/duplicate texture overlays,
  palette refresh and unchanged positions/profiles.
- [ ] Resource Monitor: Auto GC state/persistence, existing CPU reload action,
  Run GC, metrics/cooldown, narrow footer and scrolling; combat/module-off behavior.
- [ ] Layout Editor: Grid/Snap, narrow toolbar, Apply/Cancel, profile-owned
  positions after reload, protected frames/combat and native Edit Mode.
- [ ] General: module ON/OFF and Blizzard restoration, existing profiles,
  Action Bar positions/keybindings, Whispers, optional-art independence and
  no Lua errors.
- [ ] Test opt-in native junk selling, OFF/missing behavior, session closure,
  repeated events and combat; confirm Auto Repair remains independent.

## R. Remaining risks

The historical selling-policy blocker is resolved by the user's explicit
decision, not by proving a new Triage safety authority. Native selling runtime
acceptance is pending; no replacement Triage system was added.
All Retail visuals, textures, event timing, secret-value behavior, combat/taint,
client restore behavior and real reload persistence remain **UNVERIFIED**.
Unused images are reserved, not missing implemented consumers. Backup recovery
was not tested. Broad audits or unrelated fixes were not performed.

## S. PR link and merge status

Published one consolidated **draft** PR targeting main:
[PR #20](https://github.com/tsweeney0923-dotcom/ArmoryPrototype/pull/20).
The feature branch was pushed successfully; the initial stalled transport was
stopped and the bounded HTTP/1.1 retry succeeded. The native selling correction
is documented separately; this is not merge-ready until Retail acceptance.
No merge, automatic merge, live deployment, SavedVariables change or backup
deletion is permitted or performed.
