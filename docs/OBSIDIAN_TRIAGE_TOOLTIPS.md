# Obsidian Triage tooltip explanations

## Architecture

`Modules/Bags/Triage/TriageExplanation.lua` is a read-only adapter over
`ns.Triage:Evaluate`, `ns.Triage:GetManual`, and `ns.Triage:IsProtected`. It
does not change Triage state or make a transaction decision. It returns compact
explanation text and at most three default reasons. Shift can expand this to
eight reasons when `tooltipDetailedShift` is enabled.

`Core/UI/ItemTooltipPresenter.lua` owns tooltip integration only. It uses
`TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, callback)`
for supported Blizzard item tooltip contexts, and retains a guarded
`OnTooltipSetItem` fallback for older/legacy frames. It skips comparison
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

## Context and safety

The presenter preserves existing Blizzard tooltip content and appends lines. Duplicate tracking
is reset on `OnTooltipCleared`/`OnHide`, and is also keyed by item, Shift state and active tooltip
preferences so the same item can be appended after clear/reuse and preference changes cannot leave
an old signature active.

Shift and preference refreshes use a context-specific refresh callback when the Armory consumer
provides one. Blizzard tooltips use `RefreshData` where available. The presenter does not use a
generic hyperlink rebuild for active tooltip refresh.
It does not replace normal tooltip ownership or alter comparison frames.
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
