# Armory Enhanced QoL: Tonight Acceptance Checklist

**Back up your installed addon and SavedVariables before testing.** This is a broad integration beta, not a certified all-26 release.

## Startup and regressions
- [ ] Load core with Art Pack enabled and disabled. No missing texture errors.
- [ ] Check Lua errors on login, `/reload`, relog and spec switch.
- [ ] Test inventory hotkey, bank NPC, account Inventory/Bank tabs and cached read-only content.
- [ ] View cached Warband Bank, close Inventory, and reopen using the inventory key and then a bank NPC; each opening must show live character bags. Confirm the snapshot is still accessible and read-only.
- [ ] View Warband Bank while live, then check its cached currency and recorded timestamp. An unavailable balance must not appear as zero.
- [ ] Select All Items; verify one grid in bag and slot order, search, resizing, and profile switching. Use Cleanup Bags to test Blizzard's bag sort. In Categories, test per-category Group By preview, Apply, Cancel, and subgroup collapsing.
- [ ] In Categories, preview and save a custom rule using `search:`, confirm assignment and priority behavior, and group Equipment Sets by Equipment Set. Check that unavailable set names remain visible under Unknown.
- [ ] Switch themes with Inventory open; confirm the background and slot appearance update, quality borders remain visible, and the optional Art Pack is not required.
- [ ] Check minimap menu Settings / Layout Editor / Whispers and character-name conversation list.
- [ ] Verify Action Bar abilities, cooldowns, hotkeys and secure buttons during combat.
- [ ] With Blizzard bars locked, hold the configured pickup modifier and drag an Armory action without activating it. Verify mouse clicks activate on release and modified/unmodified keybinds honor the key-down setting, including in combat.
- [ ] Confirm original Blizzard UI restores when Armory modules are disabled.

## Enhanced QoL Settings
- [ ] General: HUD OFF by default; toggle ON; toggle combat-only; low-space threshold.
- [ ] Dungeon: configure your own interrupt spell ID; set 2 known spell IDs; observe cooldowns.
- [ ] Dungeon: add 2 real item IDs to Utility Bar; test clicks outside combat, then in combat. Do not modify item IDs in combat.
- [ ] Inventory: enable recent loot; loot an item; check for no Lua errors. Check equipment-set summary.
- [ ] Mythic+: outside dungeon display inactive; inside an active key inspect level, deaths and elapsed time.
- [ ] Layout: select presets and verify only QoL HUD preset changes, not other frames.
- [ ] Enhanced QoL > Inventory: opt-in grey selling, personal repair, guild repair. Test on vendor with expendable grey items only.
- [ ] Verify guild repair does not fall back to personal funds.

## Profiles and persistence
- [ ] Save a custom profile with QoL preferences; switch profiles and back; verify options.
- [ ] Switch profiles with different module preferences; verify live Action Bar changes and reload-required module notices. Theme, tracker, minimap appearance, and account-wide preferences remain unchanged.
- [ ] Reload; check HUD location and utility bar state.
- [ ] Confirm Default profile remains protected and other profiles/caches remain intact.
- [ ] With legacy global layouts and Default selected, verify Default opens at its baseline; old coordinates are retained in `profileSystem.legacyDefaultLayoutBackups`.
- [ ] With Bar 1 disabled and another bar enabled in an editable profile, switch to Default: confirm Bar 1 is visible, Bars 2-8 are hidden, and the Blizzard bars do not reappear unexpectedly. Duplicate Default and confirm the copy uses the same baseline; switch back and confirm the editable profile is unchanged.
- [ ] Move multiple Armory action bars and the Micro Menu independently, Apply, reload, and switch profiles. Verify each position and repeat after opening and closing Blizzard Edit Mode.
- [ ] Confirm enabled bars return after a combat-locked profile change or reload once combat ends.
- [ ] In an editable profile, move the Micro Menu and shared XP / Reputation Bars; Apply, reload, and switch profiles. Verify micro-button and bag behavior, automatic bar switching, and tooltips.
- [ ] Cancel layout edits and confirm pre-edit anchors return; open Blizzard Edit Mode and verify its saved positions remain independent.
- [ ] Confirm the protected Default profile cannot enter Armory Layout Mode and the shared-profile confirmation can be reached from the editor. Reconsider the confirmation UX before public release.
- [ ] Delete an assigned profile and verify character and specialization assignments return to Default. Confirm Reset Profile affects only the selected profile.
- [ ] Move XP / Reputation Bars when XP and reputation are both visible, then test tracked-faction changes, maximum level, reload, combat, and Blizzard Edit Mode.
- [ ] Reset to Defaults: cancel first, then confirm on a disposable test configuration; check modules/theme/positions and manually reload.

## Dungeon readiness
- [ ] Test target/cast/unit frames, keybinds, bags, minimap and chat in a normal dungeon before Mythic+.
- [ ] Enter combat and confirm no blocked/protected action errors or taint.
- [ ] Report each Lua error with file, line, action performed, and whether in combat.

## Not implemented or not verified in this beta
- Full 26-feature completion is **not** claimed: Blizzard Quest Tracker movement (native Edit Mode custom positioning reparents this managed frame, which this integration is prohibited from doing); universal layout presets and frame alignment/distribution; secure spec-specific layout assignments; safe profile export/import; per-item equipment-set categories and item-level overlays; durable new-item acknowledgment UI; cross-character recent-loot persistence; full Mythic+ objective/progress/affix tracking; verified battle-res charges; verified party utility cooldowns; full combat HUD composition with cast/unit frames.
- Exact Blizzard-default positioning for every custom frame is not verified.

Retail 12.1.7.71423 source references: [StatusTrackingBar.xml](https://github.com/Gethe/wow-ui-source/blob/ff5f9e7/Interface/AddOns/Blizzard_StatusTrackingBar/Mainline/StatusTrackingBar.xml) defines the two Edit Mode containers; [StatusTrackingManager.lua](https://github.com/Gethe/wow-ui-source/blob/ff5f9e7/Interface/AddOns/Blizzard_StatusTrackingBar/Shared/StatusTrackingManager.lua) assigns visible bars by priority; [StatusTrackingManagerOverrides.lua](https://github.com/Gethe/wow-ui-source/blob/ff5f9e7/Interface/AddOns/Blizzard_StatusTrackingBar/Mainline/StatusTrackingManagerOverrides.lua) creates the XP, reputation and other supported bars in each container.
