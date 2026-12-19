# Obsidian Triage tooltip explanations (historical)

**RETIRED on the shared-UI feature branch.** This document preserves earlier
design and Retail-hook investigation evidence. The presenter, explanation
adapter, Triage Settings and their tests are no longer active. Historical
preferences, decisions, protection records and notes remain untouched.
Shared controls and responsive Settings now live in the architecture described
by `SHARED_UI_INTEGRATION_REPORT.md`; native Inventory/Bank tooltips remain.

## Architecture

`Modules/Bags/Triage/TriageExplanation.lua` is a read-only adapter over
`ns.Triage:Evaluate`, `ns.Triage:GetManual`, and `ns.Triage:IsProtected`. It
does not change Triage state or make a transaction decision. It returns compact
explanation text and at most three Compact reasons. Expanded includes the
decision source, binding and account-copy metadata, and up to eight reasons.
Recommendation, protection, cached-item warnings and the optional vendor value
remain visible in Compact. This makes the modes visibly distinct even when an
item has fewer than four reasons.

`Core/UI/ItemTooltipPresenter.lua` owns tooltip integration only. It uses
`TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, callback)`
for supported Blizzard item tooltip contexts. The `OnTooltipSetItem` fallback
is registered only when the data post-call API is unavailable and the frame's
`HasScript('OnTooltipSetItem')` returns true. Retail removed that script; the
presence of `HookScript` alone does not mean a script name is supported.
Cleanup hooks for `OnTooltipCleared` and `OnHide` remain registered in both
paths. It skips comparison
tooltips whose frame names contain `ShoppingTooltip`. Duplicate section guards
use item/link and modifier state signatures.

The existing Armory Inventory and Bank tooltip owners call the Armory
presentation path. Standard Blizzard, bag, bank, chat-link, and loot-style
item tooltip contexts use the Blizzard presentation path. Unsupported
comparison, secret, or item-ID-less contexts remain untouched and are
documented rather than forced.

## Settings

The Triage Settings page stores these fields in the existing
`ArmoryPrototypeDB.triage.preferences` table:

- `tooltipLocation`: `both` (default), `armory`, `blizzard`, or `off`
- `tooltipDetailedShift`: `true` by default
- `tooltipVendorValue`: `true` by default
- Existing `tooltipVerbosity`: remains compatible (`compact` or `expanded`)

`enabled == false` suppresses Triage tooltip sections. There is no secondary
Triage replacement flag. No SavedVariables migration is introduced; legacy
preferences remain unchanged and missing new fields receive the defaults above.

Normal hover uses `tooltipVerbosity`. When `tooltipDetailedShift` is enabled,
holding Shift temporarily expands Compact; releasing Shift restores Compact.
Expanded remains expanded without Shift. Triage controls retain their existing
immediate-save behavior: they call `Triage:SetPreference`, which writes the
existing preference table and refreshes active tooltips. Clicking the Settings
Apply footer preserves these saved choices; Triage is not an appearance preview.
Reloading reuses the same preferences without a migration or profile copy.
Reset Page restores known Triage preference defaults in place, preserving
unknown fields, personal notes and history.

Boolean preferences now use compact toggle switches, Compact/Expanded uses a
two-option segmented selector, and multi-option preferences use dropdowns.
Former cycling numeric buttons use sliders with readable values and the
existing supported ranges; duration presets use dropdowns. Action buttons remain buttons. Existing numeric
sliders are retained. Controls use the existing dark surfaces and theme accents.
No preference keys, values or profile ownership are changed.

Module switches still stage changes until Apply. Appearance switches retain
preview/Apply behavior. Visible Settings controls refresh after profile
application; stale dropdown or slider callbacks cannot write to a newly
rendered page/profile. Typed controls reuse frames during refresh, and invalid
numeric saved values are reported and disabled without being overwritten.
The Categories page uses the same controls for priority, sort, pinning,
visibility, collapse, Group By and presentation. Read-only/shared-profile
safeguards remain intact; collapse remains available for session-only viewing.
Its Reset Page resets the selected category's preferences and presentation
without deleting category definitions, rules or manual assignments. Group By
reset/selection still previews until the existing Apply Group By action.

### Settings window layout

The preferred default window is now 1120 by 820 UI units. Its size is capped to UIParent's
available dimensions at the selected Settings scale, with a screen margin.
Native screen clamping and existing position/layout registration are retained;
screen fitting does not rewrite saved positions or scale preferences.
The bottom-right resize handle uses the existing `WindowResize` helper and
does not start resizing in combat. Preferred dimensions survive reopening
within the current session; they are not new SavedVariables and reset on reload.

Page content uses a shared scroll viewport, while navigation, title chrome and
footer actions stay outside it. Vertical scrolling handles long pages and short
screens. A horizontal scrollbar handles narrow screens without reducing fonts
or button sizes; Shift plus mouse wheel also scrolls horizontally. Changing pages
resets scroll offsets, while refreshing the same page retains valid offsets.
Category dialogs retain their existing non-scrolling window parent.

The Triage controls retain two 330-unit columns with a 30-unit horizontal gap
and 53-unit row pitch. Tooltip controls now start after all toggle rows instead
of overlapping Personal Notes. Reset Page, Apply and Close occupy the lower
footer row; Reset to Defaults and existing metadata occupy the upper row.
No settings pages, configuration controls or slash commands were added.

Retail 12.0.1 API sources for the layout:

- [SimpleFrameAPIDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua):
  `GetScale`, `GetChildren`, `GetRegions`, `SetResizable`, and
  `SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)`.
- [SimpleScrollFrameAPIDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScrollFrameAPIDocumentation.lua):
  `SetScrollChild`, scroll offsets and `UpdateScrollChildRect`.
- [SimpleSliderAPIDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleSliderAPIDocumentation.lua):
  horizontal orientation, thumb texture, values and ranges.
- [VideoDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/VideoDocumentation.lua):
  `DISPLAY_SIZE_CHANGED`.
- [UIParent.lua](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_UIParent/Mainline/UIParent.lua):
  `UIParentMixin:OnLoad` and `UIParentMixin:OnEvent` handle `UI_SCALE_CHANGED`.
- [hooksecurefunc](https://warcraft.wiki.gg/wiki/API_hooksecurefunc):
  secure post-hook of the window's existing `SetScale` method.

Regression coverage checks rendered Compact/Expanded content with few reasons,
Shift press/release and disabled Shift, refresh/duplicate guards, real Settings
control callbacks and Apply, preference reload with unknown fields and notes
preserved, Reset Page, staged module/appearance changes, profile-switch refresh
and stale callbacks, frame reuse, invalid numeric values, Triage control
rectangles, combat-safe resize/reopening, small-screen scaling, both scroll axes
and fixed footer parenting. A mocked navigation smoke test visits all 67 existing
routes; unavailable modules are not claimed as live-tested.

Retail acceptance remains **UNVERIFIED**. After a manual reload, retest detail
selection and Apply, Shift press/release, all tooltip locations, vendor value,
Inventory/Bank/chat tooltips and duplicate prevention. Reopen after another reload
to check persistence. At your normal and smaller resolutions/UI scales, check
Triage spacing, toggles, segmented selection, dropdowns, numeric dragging,
Apply/Reset Page, profile switching, long Settings pages, resizing, both
scrollbars, saved positioning and footer accessibility. Check preferences again
after reload. No live SavedVariables files were modified.

## Context and safety

The presenter preserves existing Blizzard tooltip content and appends lines. Duplicate tracking
is reset on `OnTooltipCleared`/`OnHide`, and is also keyed by item, Shift state and active tooltip
preferences.

On a visible tooltip, preference changes refresh only when the tooltip exposes both
`GetPrimaryTooltipInfo()` with current primary data and `RefreshData()`. The Retail UI source
defines `GameTooltipDataMixin:RefreshData()` as calling `RebuildFromTooltipInfo()`, and
`TooltipDataHandlerMixin:RebuildFromTooltipInfo()` rebuilds the saved data entries, re-fetching
getter-backed data and clearing/repopulating the tooltip. Tooltip data post-call handlers run
again during that rebuild. This retains the original item getter and arguments rather than
replacing a bag, bank, chat, or loot tooltip with a generic hyperlink. Armory Inventory and Bank
callbacks use this same data refresh path and then restore their own cached-item/location/
indicator annotations.

If primary tooltip data is unavailable, the method is missing, or a refresh callback errors or
returns `false`, the presenter leaves the current tooltip untouched and blocks further Triage
appends to that frame until `OnTooltipCleared` or `OnHide`. This is the conservative fallback:
the currently displayed content may remain until the tooltip naturally clears, but the code does
not erase native/other-addon lines or layer another potentially stale explanation over it.
Future tooltip displays use the updated preference. Tooltip callback handlers from other addons
are expected to run again through the normal data refresh path.

The source inspection was against the current `Gethe/wow-ui-source` live branch:
`Interface/AddOns/Blizzard_GameTooltip/Mainline/GameTooltip.lua`,
`GameTooltipDataMixin:RefreshData`, and
`Interface/AddOns/Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua`,
`TooltipDataHandlerMixin:RebuildFromTooltipInfo`:

- [GameTooltip.lua:959-962](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_GameTooltip/Mainline/GameTooltip.lua#L959-L962)
- [TooltipDataHandler.lua:358-389](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua#L358-L389)

The live branch is newer than the addon's declared Retail target; exact Retail 12.0.1 behavior
still requires in-game acceptance testing.
No item facts are persisted. Vendor price display comes from the existing
Triage evaluation/vendor API and remains informational; it does not imply that
an item is safe to sell or destroy.

Protected items remain protected even when a manual vendor or toss-style
candidate mark exists. `Triage:Evaluate` retains final precedence, so tooltip
text cannot override Keep, protection, quest, reservation, or manual decisions.

## Reference review limitations

The supplied `KeepOrToss-2.11.1.zip` and `KeepOrToss-v1.0.4.zip` archives were
not present in the agent workspace. They were not inspected, copied, or
claimed as source. No reference implementation or dataset was imported.

The PR #17 refactor branch was inspected read-only at
`e57940bf2d0d25a740915e667a6e10dbe7ecd1f2`. It contains `TriageValuation`,
`ItemValue`, `ItemAPI`, Triage persistence, and a Settings panel. This
implementation reuses `ns.Triage` decision authority and does not duplicate
`ItemValue` or `TriageValuation`. The presenter and explanation adapter are
separate read-only presentation boundaries suitable for forwarding once PR #17
is integrated. No PR #17 files or branch refs were modified.

## Retail evidence

### Retail 12.0.1 initialization regression

The confirmed initialization failure at the original presenter line 204 was
`tooltip:HookScript('OnTooltipSetItem', callback)`. The callback was a function;
the unsupported script name caused Retail's native argument validation to
reject the registration. Initialization previously attempted this legacy hook
even after registering the modern item data post-call.

The fix selects the modern data post-call path when available and requires an
explicit script capability check before registering the legacy item hook.
It does not catch or suppress hook errors. Cleanup, section signatures, Shift
refresh, location preferences, and Inventory/Bank ownership paths are unchanged.

Verified against the version-pinned Blizzard UI source:

- [Retail 12.0.1 SimpleScriptRegionAPIDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua):
  `HookScript(scriptTypeName, script, bindingType)` accepts a script name,
  function, and optional binding number; `HasScript(scriptName)` returns a boolean.
- [Retail 12.0.1 TooltipDataHandler.lua](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua):
  `TooltipDataProcessor.AddTooltipPostCall(tooltipType, func)` registers callbacks;
  `TooltipDataHandlerMixin:InternalProcessInfo` invokes them with the tooltip and data.
- [Retail 12.0.1 GameTooltip.xml](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_GameTooltip/Mainline/GameTooltip.xml):
  `GameTooltipTemplate` retains `OnTooltipCleared` and `OnHide` handlers.
- [10.0.2 tooltip API migration](https://warcraft.wiki.gg/wiki/Patch_10.0.2/API_changes#Tooltip_Script_Handlers):
  documents removal of `OnTooltipSetItem` and replacement with data post-calls.

`tests/triage_tooltips.lua` now rejects unsupported script names like Retail:
the pre-fix presenter fails during initialization at line 204. It also checks
idempotent initialization, modern-path precedence, supported/unsupported legacy
frames, clear/hide cleanup, and the existing ownership, location, duplicate,
and Shift refresh cases.

Local validation passed: all 26 Lua regression files, syntax checks of all 98
tracked Lua files, and `tests/public_api_contract.py`. The unmodified TOC
validator fails on Windows because it compares native backslash path strings
with slash-separated required names. Running the same validator with only
`str(path)` normalized to `path.as_posix()` passed all 68 references and load
order checks; the validator file was not changed.

In-game acceptance remains **UNVERIFIED**. On Retail 12.0.1, manually reload or
restart after updating and confirm initialization has no hook error. Hover
Armory Inventory, character Bank, Warband Bank, Blizzard bag/bank items, and
chat item links; verify one Triage section, clear/hide/rehover behavior, Shift
press/release refresh, all four tooltip locations, and preserved native and
other-addon content. No SavedVariables changes or new slash commands are needed.

The addon targets `Interface: 120001`. Blizzard's live UI source confirms
`Enum.TooltipDataType.Item` and item tooltip data with `id`, `hyperlink`, GUID,
and update fields. The 10.0.2 API migration recommends
`TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, callback)`
instead of repeated native tooltip script hooks. Relevant sources:

- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoSharedDocumentation.lua
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoDocumentation.lua
- https://warcraft.wiki.gg/wiki/Patch_10.0.2/API_changes
- https://warcraft.wiki.gg/wiki/Structure_TooltipData

This verifies the modern API contract, not exact 12.0.1 runtime behavior.
Retail in-game validation remains unverified.
