# ARMORY PROTOTYPE: ALL QoL IMPLEMENTATION ASSIGNMENT

**Status:** Authorized implementation scope. This document is a copy-ready coding-agent assignment, not evidence that features have been implemented.

## Goal
Implement all 26 features in the approved Armory QoL roadmap as one integrated development effort on `integration/inventory`. Do not divide delivery into feature phases. Deliver a complete coherent implementation, settings pages, profile integration, module toggles, tests, and a single in-game acceptance plan. Preserve the existing dungeon-critical gameplay behavior.

## Preflight (mandatory)
1. Work on `integration/inventory` only. Confirm branch, clean working tree, latest commit, and current project path. Do not edit `main` or installed addon.
2. Review `AGENTS.md` and `.github/copilot-instructions.md` and the complete TOC load order.
3. Audit all affected modules and call sites, especially `Core/ProfileManager.lua`, `Core/LayoutManager.lua`, `UI/LayoutEditor.lua`, `Core/ModuleManager.lua`, `UI/SettingsPanel.lua`, `Modules/ActionBars`, `Modules/Bags`, `Modules/CastBars`, `Modules/UnitFrames`, `Modules/QuestTracker`.
4. Verify Blizzard Retail target interface and exact APIs against local Blizzard UI source. Mark unverified APIs explicitly; do not invent C_* functions, events, secure templates, or secret-value workarounds.
5. Preserve previously committed profile rename/delete, native bank restoration, Action Bar layout, and combat fixes. Use the current branch as source of truth, not old ZIP snapshots.
6. Before changing files, produce an impact map with each affected file, public interface, and rollback method.

## Complete feature scope (all required)

### Dungeon combat and utility
1. Movable Combat HUD that composes existing cast, unit, cooldown, and player-state information; avoid duplicate secure controls.
2. Configurable cooldown tracker for spells/items, charges, and duration where safely available.
3. Player interrupt readiness indicator with spec/talent-aware configuration; do not infer other players' cooldowns.
4. AutoBar-inspired utility bar for mounts, food, potions, hearthstones, and tools, with secure actions configured only out of combat.
5. Configurable durability warning (suggested warning 30%, critical 10%).
6. Repair cost display only when a verified value is available.
7. Combat visibility rules, using verified secure state drivers for protected frames and ordinary visibility for nonprotected frames.

### Inventory and banking
8. New-item highlighting with acknowledgment.
9. Junk vendor value summary, excluding protected/unknown items; no automatic selling.
10. Equipment-set categories using verified APIs.
11. Item-level overlays when reliable data is available.
12. Unified quick search for inventory, character bank, warband bank, and cached characters, clearly labeling cached results.
13. Storage capacity indicator by storage type, with used/free/total counts.
14. Recently acquired items, with bounded history and bank-transfer safeguards.
15. Shared custom categories, consistent bank/inventory resize and profile-specific dimensions, compact empty slots, and attached bag-management panels. Reuse existing implementations, do not duplicate them.

### Layout and personalization
16. User-selectable Dungeon, Raid, Solo, and Minimal layout presets; do not modify protected Default.
17. Align/distribute selection tools, snap-to-grid, guides.
18. UI lock/unlock via Layout Editor.
19. Profile export/import with schema/version validation, size bounds, preview and conflict resolution; never execute imported text.
20. Spec-specific layout assignments, deferred safely during combat, with rollback.

### Dungeon / Mythic+
21. Mythic+ timer and objective progress using verified current Retail challenge-mode data.
22. Party death counter with clear reset rules.
23. Keystone and affix information using current verified APIs; show unavailable rather than guessing.
24. Battle resurrection availability where supported, otherwise explicit unavailable state.
25. Dungeon objective tracker integrated with existing QuestTracker and Blizzard fallback.
26. Party utility indicators only from supported/observable state; never pretend unknown party cooldowns are known.

## Cross-cutting acceptance requirements
- Every feature has a complete usable UI, discoverable settings, help text, enable/disable behavior, and profile persistence.
- Existing module toggles restore Blizzard interfaces when Armory ownership is disabled.
- Default profile is read-only; custom profiles are editable; shared profiles follow existing confirmation behavior.
- No unsafe in-combat `SetAttribute`, protected `SetPoint`, reparenting, or insecure click delegation.
- All features handle missing APIs, nil data, secret values, unavailable data, UI scaling, reload/relog, and spec changes.
- No automatic item sale, destruction, purchase, move, or other irreversible inventory action.
- Avoid per-frame expensive scans and unbounded caches; throttle refresh and measure performance.
- Do not silently replace working Action Bar, Cast Bar, inventory, or bank systems.
- No automatic `/reload`, commits, pushes, merges, or deployed addon changes without explicit authorization.

## Required validation before handoff
1. Lua parser pass on every loaded Lua file, plus TOC file-existence and load-order checks.
2. Verify each new API against local Retail Blizzard UI reference, with path/symbol citation.
3. Run unit/mock tests for settings, profile lifecycle, cache migration, import validation, and pure classification logic.
4. Document tests that require live WoW and cannot be simulated.
5. Provide a single consolidated defect list and a single in-game acceptance plan for dungeon, bank, profile, combat, reload, and Blizzard fallback workflows.
6. Output a complete file manifest with changed/new paths and concise change summaries.
7. Stop and report blockers rather than fabricating an API or claiming untested behavior passed.

## Delivery criteria
One integrated branch-ready implementation with all 26 capabilities implemented or explicitly marked blocked with verified reason. Do not call the work complete while any feature is a stub, placeholder, or unverified API assumption. Keep `main` untouched until user approves a merge after testing.
