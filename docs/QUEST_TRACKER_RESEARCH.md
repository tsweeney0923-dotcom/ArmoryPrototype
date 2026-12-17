# Unified Quest Tracker: Research and Implementation Status

**Target:** Retail interface 120001 (ArmoryPrototype.toc)
**Blizzard source inspected:** Retail 12.0.1 tag `078d0cf7512bfc9c83c576ae83d14ef6a173ea3b`
**Status:** Native-first controller implemented. Armory Custom and unsafe native edits remain blocked.

## Evidence classification

- **VERIFIED:** The checked-in addon's declared interface is 120001. The cited upstream source exists at the 12.0.1 tag.
- **IMPLEMENTED:** Armory has one engine controller, profile-aware preference/failure state, one Quest Tracker Settings page, and no competing custom tracker frame.
- **TESTED:** `git diff --check` and a check of every TOC path passed. The Lua tests were added but not run because Lua 5.1 is unavailable and installing it was denied. No in-game test was performed.
- **UNVERIFIED:** Runtime protection status, exact combat restrictions for calling Blizzard's internal Objective Tracker methods, and in-game appearance or interaction behavior.
- **BLOCKED:** Activating the Armory renderer, suppressing Blizzard's tracker, and modifying the native tracker's anchors or style without a verified supported contract.

## Existing addon behavior

`Modules/QuestTracker/QuestTrackerLive.lua` previously created an independent frame that listed watched quest titles. It neither rendered Blizzard objective rows nor suppressed Blizzard's Objective Tracker, so enabling that implementation could produce two visible presentations. That frame and its stale preview gate were removed from the TOC and replaced by `Core/QuestTrackerController.lua`.

Armory's `Core/BlizzardLayoutIntegration.lua` already marks `BlizzardQuestTracker` unavailable to `LayoutManager`; the native tracker must remain positioned by Blizzard Edit Mode. The unified settings page reports engine health and recovery state, offers restoration to Blizzard Native, and disables the unavailable engine. It does not expose unsupported appearance, category, scale, size, or movement controls.

## Third-party implementation research

### MSUF Suite

Inspected [Objectives.lua](https://github.com/Mapkov2/MSUF-Suite/blob/7724c4c2f3cc16f0e53d99939b76c4aecc34ae49/MSUF_Suite_HUD/Objectives.lua), [ObjectivesData.lua](https://github.com/Mapkov2/MSUF-Suite/blob/7724c4c2f3cc16f0e53d99939b76c4aecc34ae49/MSUF_Suite_HUD/ObjectivesData.lua), [ObjectivesTracker.lua](https://github.com/Mapkov2/MSUF-Suite/blob/7724c4c2f3cc16f0e53d99939b76c4aecc34ae49/MSUF_Suite_HUD/ObjectivesTracker.lua), [ObjectivesActions.lua](https://github.com/Mapkov2/MSUF-Suite/blob/7724c4c2f3cc16f0e53d99939b76c4aecc34ae49/MSUF_Suite_HUD/ObjectivesActions.lua), [ObjectivesDetails.lua](https://github.com/Mapkov2/MSUF-Suite/blob/7724c4c2f3cc16f0e53d99939b76c4aecc34ae49/MSUF_Suite_HUD/ObjectivesDetails.lua), and [EditMode.lua](https://github.com/Mapkov2/MSUF-Suite/blob/7724c4c2f3cc16f0e53d99939b76c4aecc34ae49/MSUF_Suite_Modules/EditMode.lua).

- Data is collected from Blizzard quest APIs into reusable display records; sources include watched quests, world quests, bonus objectives, achievements, and scenarios. Objective detail collection checks whether returned data is public before using it.
- The custom renderer assigns explicit group order, uses pooled rows and section state, and renders headers and objective lines independently of Blizzard's frame.
- Event dirtiness is coalesced into a deferred refresh instead of rebuilding on every event. Combat guards prevent unsafe native-window actions; quest-log and quest-detail actions are delegated to Blizzard-owned buttons.
- Its Edit Mode integration is for frames owned by MSUF and its own public API. It is not a contract for taking ownership of Blizzard's Objective Tracker.

**Armory decision:** Reuse the architectural lessons (source separation, coalesced updates, guarded interactions) only if a future custom engine is approved. No source was copied. The repository metadata reports no declared license (`NOASSERTION`).

### BlizzMove QuestTracker plugin

Inspected [BlizzMovePlugin_QuestTracker.lua](https://github.com/NumyAddon/BlizzMovePlugin_QuestTracker/blob/8b3e30c0dde167057c9bfb932bfdb3e85d24ace9/BlizzMovePlugin_QuestTracker.lua), especially frame discovery and handle creation (lines 17-34, 51-79), `ForcePosition` registration (81-94), and `EditMode.Exit` handling (96-103).

The plugin creates a movement handle attached to the selected tracker frame, registers the frame with BlizzMove using `ForcePosition = true`, and listens for Edit Mode exit. This is a separate frame-position authority. Armory will not combine it with Blizzard's own Edit Mode anchor management or continuously reapply `SetPoint`.

**Armory decision:** Do not adopt force-position or parent-movement behavior. The repository metadata has no declared license. No specific historical SetPoint failure report was independently verified; the concrete conflict risk is supported by Blizzard's current anchor-management source below.

### MoveAnything

Inspected [Position.lua](https://github.com/sirus-addons/MoveAnything/blob/3c29318a2052bbd836916bcb9c419b874b6293b4/MoveAnything/Modules/Position.lua) (apply/reset, lines 42-56 and 128-158), [Scale.lua](https://github.com/sirus-addons/MoveAnything/blob/3c29318a2052bbd836916bcb9c419b874b6293b4/MoveAnything/Modules/Scale.lua) (apply/reset, lines 13-60 and 93 onward), [Alpha.lua](https://github.com/sirus-addons/MoveAnything/blob/3c29318a2052bbd836916bcb9c419b874b6293b4/MoveAnything/Modules/Alpha.lua) (lines 12-55), and [Profile.lua](https://github.com/sirus-addons/MoveAnything/blob/3c29318a2052bbd836916bcb9c419b874b6293b4/MoveAnything/Profile.lua) (profile dialogs and copy/reset actions).

MoveAnything captures original points and scale, marks some frames to bypass the UIPARENT position manager, unmanages and reanchors frames, and has a distinct restore path for Edit Mode frames. Its alpha operation changes visual alpha only and is not proof that mouse input is disabled.

**Armory decision:** The restoration and profile concepts are useful, but its frame-manager bypasses and direct positioning are not safe to transplant to a Blizzard-managed tracker. The repository metadata has no declared license.

### MoveIt Remastered 3.00

The [CurseForge project page](https://www.curseforge.com/wow/addons/moveit-remastered-3-00) describes positioning, reanchoring, scaling, resizing, hiding, alpha, parent, strata, and delayed changes. The implementation source and exact safety behavior were not independently inspected.

**Armory decision:** Treat these as product-page claims only; no implementation or API conclusions are drawn and no code is reused.

## Blizzard Retail 12.0.1 source findings

The following links are pinned to the `12.0.1` source tag, not the moving `live` branch.

- [`Blizzard_ObjectiveTracker.xml`](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTracker.xml#L3-L9) declares `ObjectiveTrackerFrame` with `UIParentRightManagedFrameTemplate`, `EditModeObjectiveTrackerSystemTemplate`, and the Objective Tracker container template.
- [`EditModeSystemTemplates.xml`](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_EditMode/Shared/EditModeSystemTemplates.xml#L226-L234) associates the Edit Mode system with `Enum.EditModeSystem.ObjectiveTracker`. [`EditModeSystemTemplates.lua`](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_EditMode/Shared/EditModeSystemTemplates.lua#L335-L378) shows `BreakFromFrameManager` removing a non-default-position system from its frame manager, reparenting it to `UIParent`, and `ApplySystemAnchor` restoring its Edit Mode anchors. Blizzard's [ObjectiveTrackerContainer.lua](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerContainer.lua#L49-L111) sorts and lays out modules with `SetPoint`, updates its own container, and hides/shows based on content and Edit Mode state.
- The tracker frame registers native events and handles quest acceptance/watch sorting in [`Blizzard_ObjectiveTracker.lua`](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTracker.lua#L3-L50). The quest module handles watched quest updates and its own row actions in [`Blizzard_QuestObjectiveTracker.lua`](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_QuestObjectiveTracker.lua#L3-L104).
- [`QuestLogDocumentation.lua`](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L328-L343) declares watched-quest and world-quest watch counts; lines [411-438](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L411-L438) declare quest IDs by watch index; lines [477-490](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L477-L490) declare `C_QuestLog.GetQuestObjectives(questID)` and its result type; lines [659-672](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L659-L672) declare `C_QuestLog.GetTitleForQuestID(questID)`. The documentation marks these quest ID arguments `SecretArguments = "AllowedWhenUntainted"`; it does not establish that every value is always readable or safe to process from addon code.
- The Objective Tracker manager source contains `SetOpacity` (lines 86-91) and `SetTextSize` (lines 93-107) in [`Blizzard_ObjectiveTrackerManager.lua`](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerManager.lua#L86-L107). These are implementation methods, not a documented addon API contract; the source does not establish a safe combat-call guarantee. Armory therefore does not expose them as settings.
- Blizzard supplies distinct modules for [campaign quests](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_CampaignQuestObjectiveTracker.lua#L1-L20), [world quests](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_WorldQuestObjectiveTracker.lua#L1-L25), [bonus objectives](https://github.com/Gethe/wow-ui-source/blob/12.0.1/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_BonusObjectiveTracker.lua#L1-L25), scenarios, achievements, professions recipes, initiative tasks, monthly activities, and adventure objectives. No separately named dungeon-objective tracker module or generic dungeon category identifier was found in the 12.0.1 source tree; dungeon-related quests may still appear through native quest tracking.
- Quest tracking state belongs to Blizzard's quest APIs; the inspected tracker reads watched-quest state instead of maintaining an independent quest database. Quest-item and other interactive rows rely on native module/button behavior. Armory's custom interactions are not implemented.

The source establishes anchor competition as a real risk: the Edit Mode system applies its own anchors while the Objective Tracker container also positions child modules. It does **not** establish that calling `Hide`, `SetAlpha`, or an internal manager method is a safe, supported way for an addon to suppress the complete tracker. Opacity alone would also leave the frame's input behavior unverified.

**Licensing:** No third-party implementation was copied. MSUF metadata reports `NOASSERTION`; the BlizzMove and MoveAnything repository metadata report no license. Source inspection is used only for research and citations.

## Architecture and limitations

- `QuestTrackerController` keeps `PreferredEngine`, `EffectiveEngine`, `EngineHealth`, and `RecoveryPending` separate. Only Blizzard Native can become effective in this build.
- A request for Armory Custom is recorded, fails closed to Blizzard Native, and stores the reason and failed engine. Reload/profile application does not retry a recorded failure; the explicit retry action retries once and records the blocker again. Combat-time requests are deferred until `PLAYER_REGEN_ENABLED`.
- The controller never calls `Hide`, `SetAlpha`, `SetPoint`, `SetParent`, or any other operation on `ObjectiveTrackerFrame`. Therefore the native tracker is never suppressed before a replacement exists, and no custom frame can intercept its input.
- Preferred-engine state is saved in `ArmoryPrototypeDB.questTracker` and included in profile snapshots. The protected Default profile restores Blizzard Native; unrelated fields in the saved quest tracker table are retained when profiles are applied.
- The Settings page exposes engine status and native restoration only. It does not expose a custom rendering selector, theme presets, category filters/order/collapse, typography, transparency, resize, or native tracker movement because the required contracts are not verified.
- Armory Layout Editor continues to report `BlizzardQuestTracker` unavailable. Native Edit Mode remains the only supported movement authority; no Armory movement target is registered for the Blizzard frame.
- The old `questTrackerLive` SavedVariables table is left untouched for compatibility but is no longer rendered or read.

## Validation and release checklist

Automated Lua tests are provided in `tests/quest_tracker_controller.lua` and `tests/profile_management.lua` for persistence, failure-loop avoidance, fallback state, Default-profile protection, and combat deferral. They were not run in this environment because Lua 5.1 was unavailable and the requested runtime installation was denied. They would not prove Retail UI behavior even if they passed.

Use the accompanying [in-game regression checklist](QUEST_TRACKER_REGRESSION.md) before enabling any additional engine or native customization. No in-game testing was performed for this change.
