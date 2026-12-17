# Armory Enhanced QoL: Tonight Acceptance Checklist

**Back up your installed addon and SavedVariables before testing.** Test on `integration/inventory`, not `main`. This is a broad integration beta, not a certified all-26 release.

## Startup and regressions
- [ ] Load core with Art Pack enabled and disabled. No missing texture errors.
- [ ] Check Lua errors on login, `/reload`, relog and spec switch.
- [ ] Test inventory hotkey, bank NPC, account Inventory/Bank tabs and cached read-only content.
- [ ] Check minimap menu Settings / Layout Editor / Whispers and character-name conversation list.
- [ ] Verify Action Bar abilities, cooldowns, hotkeys and secure buttons during combat.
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
- [ ] Reload; check HUD location and utility bar state.
- [ ] Confirm Default profile remains protected and other profiles/caches remain intact.
- [ ] In an editable profile, move the Micro Menu and shared XP / Reputation Bars; Apply, reload, and switch profiles. Verify micro-button and bag behavior, automatic bar switching, and tooltips.
- [ ] Cancel layout edits and confirm pre-edit anchors return; open Blizzard Edit Mode and verify its saved positions remain independent.
- [ ] Confirm the protected Default profile cannot enter Armory Layout Mode and shared-profile edits require confirmation.
- [ ] Reset to Defaults: cancel first, then confirm on a disposable test configuration; check modules/theme/positions and manually reload.

## Dungeon readiness
- [ ] Test target/cast/unit frames, keybinds, bags, minimap and chat in a normal dungeon before Mythic+.
- [ ] Enter combat and confirm no blocked/protected action errors or taint.
- [ ] Report each Lua error with file, line, action performed, and whether in combat.

## Not implemented or not verified in this beta
- Full 26-feature completion is **not** claimed: Blizzard Quest Tracker movement (native Edit Mode custom positioning reparents this managed frame, which this integration is prohibited from doing); universal layout presets and frame alignment/distribution; secure spec-specific layout assignments; safe profile export/import; per-item equipment-set categories and item-level overlays; durable new-item acknowledgment UI; cross-character recent-loot persistence; full Mythic+ objective/progress/affix tracking; verified battle-res charges; verified party utility cooldowns; full combat HUD composition with cast/unit frames.
- Exact Blizzard-default positioning for every custom frame is not verified.
