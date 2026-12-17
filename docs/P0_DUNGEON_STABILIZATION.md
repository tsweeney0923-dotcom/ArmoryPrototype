# Retail dungeon stabilization

Target: interface 120001 (Retail 12.0.1). Automated tests use mocks and do not
establish that protected actions or Blizzard UI transitions work in game.

## Source evidence

- [Retail 12.0.1 multi-action bars](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_ActionBar/Shared/MultiActionBars.xml#L45-L237)
  associates the seven multi-action binding prefixes with action pages 6, 5,
  3, 4, 13, 14 and 15.
- [Retail action-bar controller](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_ActionBarController/ActionBarController.lua#L138-L165)
  uses `C_ActionBar` for vehicle, override, temporary shapeshift and bonus
  indices, and gives vehicle state precedence over override state.
- [Retail bag bindings](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_FrameXML/Bindings_Standard.xml#L1206-L1226)
  call `ToggleBackpack` and `ToggleAllBags`, respectively.
- [Retail bag implementation](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua#L1903-L2026)
  defines `OpenAllBags`, `ToggleAllBags` and `CloseAllBags`.
- [Retail secure action dispatch](https://github.com/Gethe/wow-ui-source/blob/078d0cf7512bfc9c83c576ae83d14ef6a173ea3b/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L771-L805)
  selects down/up activation according to the action button setting.

## Remaining risks

- **UNVERIFIED / dungeon blocker:** Bar 1 uses global bar-index functions and
  fixed fallback page numbers rather than the Retail `C_ActionBar` functions.
  Its state-driver precedence differs from Blizzard's controller. Vehicle,
  possession, override and temporary shapeshift transitions need a verified
  secure implementation and in-game testing; do not assume the fallback pages
  are correct.
- **UNVERIFIED:** Blizzard bar `Show` hooks and hide/restoration may taint or
  conflict with Blizzard Edit Mode, vehicle UI or other addons. The tests do not
  emulate the secure execution environment.
- **VERIFIED:** Applying module preferences updates `IsEnabled` immediately and
  invokes some module refreshes before the reload prompt. Reload is still
  requested by the existing settings flow, but selecting Reload Later can leave
  a mixed old/new runtime. A complete reload-boundary fix needs to account for
  profile switching and all module owners.
- **UNVERIFIED:** During combat the inventory key falls back to Blizzard's
  `ToggleAllBags`; an already-open Armory window cannot necessarily be hidden
  safely until combat ends. Vendor/bank ownership and interactions with other
  bag addons remain untested in game.
- **UNVERIFIED:** Stance spell attributes, override bindings, user clicks and
  press-and-hold behavior need real-client testing. Mock tests do not prove
  action execution or absence of taint.

## Retail acceptance checklist

- [ ] With each bar individually enabled, verify mouse actions and both saved
      bindings execute the correct slot, including Bars 2-8 and disabled
      Blizzard bars; confirm unrelated bars remain visible.
- [ ] Exercise Bar 1 pages, class stances, bonus bars, vehicle, possession and
      override states entering and leaving combat; verify both key-down and
      key-up settings and any held actions.
- [ ] Change bindings and stance availability in combat; confirm changes are
      applied after combat without blocked-action or taint errors.
- [ ] Toggle bags with both bag bindings and mouse controls inside and outside
      combat, including combat entered while Armory inventory is open.
- [ ] Open and close bank and vendor interfaces with replacement on and off;
      verify native bag restoration and cached inventory remains intact.
- [ ] Enable and disable each relevant module, choose both Reload Now and
      Reload Later, and verify state before and after reload. Request reload in
      combat and verify it is deferred. Check Blizzard UI restoration.
- [ ] Repeat with Blizzard Edit Mode, another bag/bar addon where applicable,
      and taint logging enabled; run an actual dungeon encounter.
