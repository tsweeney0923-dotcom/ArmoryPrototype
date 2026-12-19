# PR #20: native automatic junk selling

## A. Scope and policy

Starting HEAD: `38131c3ed7868f06c0166023953efb66de015793`.
Branch: `feature/shared-ui-artpack-cleanup`.
Target: Retail 12.0.1, TOC Interface `120001`.

The user explicitly removed historical Obsidian Triage protection requirements
from automatic junk selling. This supersedes the selling blocker in
[PR20_STABILIZATION_REPORT.md](PR20_STABILIZATION_REPORT.md); it does not establish
equivalent protection or restore Triage. Blizzard alone determines junk.

Only the external development repository is changed. No installed addon, live
SavedVariables, deployment, replacement PR or merge is authorized.
The ending commit SHA is reported in the PR delivery after committing this report.

## B. Exact changed files

- `Core/EnhancedQoL.lua`: native selling and merchant-session lifecycle.
- `UI/SettingsPanel.lua`: restore the existing Auto Sell Junk toggle and help.
- `tests/enhanced_qol.lua`: native automation, lifecycle, repair and data regressions.
- `tests/settings_theme.lua`: actual preference storage, Apply, reload, profile refresh and layout.
- `docs/PR20_NATIVE_JUNK_SELLING.md`: this delivery and Retail checklist.
- `docs/PR20_STABILIZATION_REPORT.md`: mark the prior selling findings historical.
- `docs/SHARED_UI_INTEGRATION_REPORT.md`: update current selling policy/status.
- `docs/MODULAR_ARCHITECTURE_V3.md`: document native selling and preserved ownership.

No Action Bar, Inventory, Bank, Whisper, theme, ArtPack, Unit Frame, profile-manager
or TOC source is changed.

## C. Native implementation

**VERIFIED in source and mocks:** `MERCHANT_SHOW` retains Auto Repair independently,
then queues `C_Timer.After(0, callback)` when `sellGrey` is explicitly true.
This lets Blizzard's merchant UI process the event before checking its visibility.

Runtime-only session identity and a scheduled marker prevent duplicate requests.
The callback rechecks session identity, merchant-open state and the current saved
preference, requires an available combat-state API and no combat, and verifies
`MerchantFrame:IsShown()` is a non-secret boolean true before calling
`C_MerchantFrame.SellAllJunkItems()` with no arguments.

`MERCHANT_CLOSED` invalidates queued callbacks; reopening creates a new session.
Old callbacks cannot sell in a reopened session. Missing timer, combat-state,
merchant-state or native selling APIs are explicitly reported and skip selling.
Secret/unavailable visibility also skips with a message. Hidden/closed merchants,
combat and OFF preferences prevent requests. Skipped or failed scheduled requests
are not retried within that session, including after leaving combat.

There is no per-item selling loop, `UseContainerItem`, ItemSafety service, Triage
lookup, confirmation prompt, extra mode, hidden preference or slash command.
Native exceptions surface normally; no `pcall` suppresses the sale.
No completed-sale or proceeds message is inferred from the void API.

## D. Settings and SavedVariables

The restored shared toggle is under Enhanced QoL > Inventory. ON authorizes native
automatic junk selling; OFF makes no junk-selling request or schedules no new sale.
Disabling while a callback is pending prevents that callback from selling.
The existing setter persists immediately, consistent with adjacent QoL controls;
Apply retains the choice and refreshes the page.

`enhancedQoL.sellGrey` remains the existing **account-wide** preference, rather than
being copied into profile snapshots. Explicit saved true/false choices survive
profile switching and module reload; absent choices default OFF. No profile-manager
behavior or schema is changed. Existing profile hooks refresh the visible control,
and callbacks read the effective store rather than a captured preference table.

Historical protection/reservation/manual records and unknown fields are preserved,
not migrated, deleted or consulted. They no longer protect items from native selling.
No live SavedVariables file was read or written by this correction.

## E. Tests and commands

Run from the external repository in PowerShell:

```powershell
$env:ARMORY_ARTPACK_ROOT='C:\Program Files\World of Warcraft\_retail_\Interface\Addons\ArmoryPrototype_ArtPack'
Get-ChildItem tests -Filter '*.lua' -File | Sort-Object Name | ForEach-Object {
    & luajit $_.FullName
    if ($LASTEXITCODE -ne 0) { throw "Regression failed: $($_.Name)" }
}
git ls-files '*.lua' | ForEach-Object {
    $path = $_.Replace('/', '\')
    & luajit -e "assert(loadfile([[$path]]))"
    if ($LASTEXITCODE -ne 0) { throw "Syntax failed: $path" }
}
python -B tests\toc_validation.py
python -B tests\public_api_contract.py
git diff --check
```

**VERIFIED results:** all 28 Lua regression files pass; all 98 tracked Lua files
compile without execution; 65 TOC references/load order pass; public contract names
are retained; Settings checks all 66 navigation routes; diff whitespace checks pass.
The new native regression fails against the reviewed original EnhancedQoL source,
at the assertion requiring an enabled merchant session to queue a native request.

Focused tests cover explicit ON, OFF/invalid/missing preferences, hidden/closed
merchant, combat at opening and before execution, missing APIs, secret visibility,
duplicate events, close/reopen and stale callbacks, effective-preference changes,
native errors without retry/suppression, independent repair, no manual seller or
Triage dependency, historical data, actual Settings persistence/Apply/profile
refresh/reload and adjacent control spacing. Existing repair and other tests remain.

The first full-suite invocation lacked `ARMORY_ARTPACK_ROOT`; setting the existing
read-only ArtPack fixture resolved that harness failure. PATH Python is a Store
alias, so the Python checks used temporary official embedded Python 3.13.1,
without changing repository dependencies. The temporary runtime is removed after
validation. Mocked persistence is not proof of an actual Retail `/reload`.

## F. Retail API evidence

Pinned Blizzard UI mirror commit:
`078d0cf7512bfc9c83c576ae83d14ef6a173ea3b` (`12.0.1`).

- **VERIFIED:** [MerchantFrameDocumentation.lua:76](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_APIDocumentationGenerated/MerchantFrameDocumentation.lua#L76)
  declares `C_MerchantFrame.SellAllJunkItems()` with no arguments or return values.
  Merchant show/close are synchronous events in that same file.
- **VERIFIED:** [MerchantFrame.lua:1054](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L1054)
  directly invokes that API. The native UI separately presents confirmation;
  this assignment explicitly authorizes no Armory confirmation.
- **VERIFIED:** [MerchantFrame.lua:66](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L66)
  uses `MerchantFrame:IsShown()` after showing the merchant panel.
  [SimpleScriptRegionAPIDocumentation.lua:520](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua#L520)
  declares its boolean return and possible secret shown aspect; Armory checks both.
- **VERIFIED:** [UITimerDocumentation.lua:11](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua#L11)
  declares `C_Timer.After(seconds, callback)` with no returned cancellation handle.
  Armory invalidates callback execution through session identity.
- **VERIFIED:** [SecureHandlers.lua:275](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureHandlers.lua#L275)
  uses the no-argument `InCombatLockdown()` guard.
  [API documentation](https://warcraft.wiki.gg/wiki/API:InCombatLockdown) describes
  its boolean lockdown result; no secure-execution workaround is introduced.

The selling declaration provides no per-item exclusions, quantity controls or
completion receipt, and has no explicit restriction annotation. **UNVERIFIED:**
actual client restrictions, native item selection, bag exclusions, collection
handling, transaction completion and taint behavior. Missing annotations do not
prove unrestricted addon execution. Armory neither reads nor changes Blizzard's
bag exclusion flags.

## G. Runtime limits and acceptance

**UNVERIFIED in Retail:** initialization, event timing, actual transactions, combat/
taint, visual layout and saved preference persistence. The implementation resolves
the policy/removed-seller blocker, not every native runtime uncertainty.
Closing cancels pending Armory execution, not an already-issued native transaction.
No per-item historical protection or completed-sale guarantee is claimed.

After separate deployment authorization, test with expendable junk:

1. Confirm Retail 12.0.1 loads without new Lua errors.
2. Leave OFF (and separately test a missing preference): opening merchants sells
   nothing; personal/guild Auto Repair continues independently.
3. Enable Auto Sell Junk, Apply, reopen a merchant: Blizzard junk sells once;
   no Armory prompt or manual-item fallback appears.
4. Repeat merchant events; close immediately before the queued update; reopen.
   Confirm no duplicate or stale-session sale.
5. Enter combat before execution; confirm no sale or unsolicited retry after combat.
6. Disable while queued; confirm no sale. Reload and switch profiles; verify the
   explicit account-wide choice and visible control remain correct.
7. Check native bag exclusions, collectibles and transaction outcomes without
   assuming historical Triage records provide protection.
8. Check toggle spacing/scrolling and accessible footer at small resolutions/UI scales.

## H. Delivery state

Commit/push only the existing feature branch and update
[PR #20](https://github.com/tsweeney0923-dotcom/ArmoryPrototype/pull/20).
Keep it open, draft and unmerged. No deployment or live user-data changes.
Retail success must not be claimed until the user completes in-game acceptance.
