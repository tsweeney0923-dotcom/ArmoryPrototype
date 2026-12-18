# Quest Tracker In-Game Regression Checklist

All items are **UNVERIFIED** until exercised in a Retail 12.0.1 client. Static Lua tests do not count as in-game validation.

## Initialization and recovery

- [ ] Fresh install, existing install, reload, and relog all leave exactly one visible tracker (Blizzard Native).
- [ ] Missing, malformed, and legacy saved configuration safely resolves to Blizzard Native without deleting unknown quest tracker fields.
- [ ] A saved Armory Custom preference with a recorded failure does not retry on reload/relog.
- [ ] Explicit Retry records the unsupported-engine blocker and leaves Blizzard Native active.
- [ ] Restore Blizzard Defaults returns preferred/effective engine to Blizzard Native.
- [ ] Repeated engine requests do not create or leave a second visible frame.

## Quest coverage and interactions

- [ ] Accept, complete, abandon, and track/untrack quests using Blizzard UI.
- [ ] Campaign, regular, world, bonus, dungeon, and scenario objectives continue to use native behavior.
- [ ] Achievement, profession, initiative/activity, and monthly activity tracking remains native.
- [ ] Quest items and native row/context-menu interactions remain functional.
- [ ] No quest is untracked by changing tracker visibility or engine settings.

## Layout, profiles, and combat

- [ ] Blizzard Edit Mode positions the native tracker; opening/closing it does not cause anchor drift.
- [ ] Armory Layout Editor does not move the Blizzard-owned tracker and reports its unavailable status.
- [ ] MicroMenu and XP/reputation bar positions remain independent.
- [ ] Custom profile save/switch and selecting protected Default leave the current preferred engine unchanged; explicit Restore Blizzard Defaults restores Blizzard Native.
- [ ] A mode request during combat leaves the functioning tracker unchanged and resolves after combat ends.
- [ ] Reload after a combat-deferred request applies the requested safe state without suppressing the native tracker.

## Appearance and unsupported controls

- [ ] Blizzard Default remains visually and functionally unchanged.
- [ ] No disabled preset/category/font/size/opacity control is exposed as working functionality.
- [ ] No optional art pack is needed for the native tracker.

## Blocked future-engine scenarios

- [ ] Do not test/enable Armory Custom until Blizzard suppression, input pass-through, Edit Mode ownership, and combat restoration have verified supported contracts.
- [ ] Do not test native movement, resizing, font, or opacity controls until their API and combat behavior are verified for this client build.
