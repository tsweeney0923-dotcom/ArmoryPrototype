# P2 QoL and Usability Status

## Completed in this branch

- Settings navigation keeps General, Appearance, and General's Modules, Profiles, Layout, and Scaling pages available. Module-owned categories are shown only when the corresponding module was enabled when this UI session loaded.
- The Modules page distinguishes the loaded session state from the saved selection and staged pending selection. If a module page becomes unavailable, navigation returns to General > Modules.
- Existing apply/reload and combat-deferred reload behavior remains unchanged. The setting controlling prompt suppression is labeled "Auto-Reload on Apply" to make its effect explicit.
- Mythic+ status now distinguishes an inactive challenge from unavailable challenge data, and unavailable key, death-count, or elapsed-time data is displayed explicitly.

## Partial or deferred

- **Module reload workflow:** the existing prompt, opt-in automatic reload, and combat deferral are retained. `Core/ModuleManager.lua` was not changed because Agent 1 owns its stabilization; reload behavior still needs Retail testing.
- **Enhanced QoL:** the existing HUD, player cooldown/interrupt readiness, secure utility buttons, low-space warning, equipment-set summary, and bounded recent-loot list are present. New-item acknowledgment, item-level overlays, equipment-set inventory categorization, spec/talent-aware interrupt selection, and full utility setup remain incomplete or unverified.
- **Mythic+:** active state, keystone level, death count, and elapsed-time display have existing implementations; unavailable values now have explicit states. Affix names, objective progress, battle-resurrection availability, and supported party utility indicators are not complete. The current `C_Scenario.GetInfo` objective query has not been verified for this target and is not treated as a supported data source.
- **Retail API evidence:** the [Blizzard UI API mirror's `ChallengeModeInfoDocumentation.lua`](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChallengeModeInfoDocumentation.lua) documents `C_ChallengeMode.IsChallengeModeActive`, `GetActiveKeystoneInfo`, `GetDeathCount`, and `GetStartTime`. Its branch currently reports interface 12.1.7, while this addon TOC declares 120001; exact target-version compatibility and in-game behavior remain to be confirmed. The current [scenario API documentation](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ScenarioInfoDocumentation.lua) uses `C_ScenarioInfo.GetScenarioInfo`, not the query used by this addon.
- **Profiles and layouts:** export/import, role presets, alignment/distribution, and spec-specific layouts are deferred because they require `Core/ProfileManager.lua`, `Core/LayoutManager.lua`, and/or `UI/LayoutEditor.lua`, owned by Agent 2. Those files were not changed.

## Retail acceptance still required

Test module toggles across Apply, Reload Later, explicit reload, reload-prompt suppression, and entering/exiting combat. Confirm navigation after toggling each module and after reloading. In an active and inactive Mythic+ run, compare the HUD's challenge state, keystone level, death count, and elapsed time with Blizzard's native tracker; also test unavailable API/data paths. No in-game testing was performed for this branch.
