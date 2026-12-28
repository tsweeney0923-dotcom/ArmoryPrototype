# Cast Bar and Utility Bar

The Cast Bar owns only the player bar. Target and focus remain Blizzard-native.
Player ownership preserves Blizzard's event registrations and restores the
original alpha when disabled or when cast data is restricted outside combat.
Ownership changes requested in combat are retried afterward.
If restricted data arrives while restoration is deferred, an already-visible
last safe Armory presentation remains frozen; it does not invent progress.
If there is no prior visible presentation, this cannot guarantee a visible bar.

The Utility Bar is enabled under General > Modules and moved with `/armoryedit`.
Its Settings pages provide General, Categories, Layout, Buttons, Popups,
Appearance, and Entries. Enabled nonempty categories occupy one horizontal
row; empty categories can be shown explicitly. Left-clicking a category opens
or closes its drawer, with 12 entries per page. Right-clicking a category or
drawer entry uses its selected action. Only one drawer is open at once. Popup
visibility and paging require leaving combat.
Older per-category Quick Use settings remain saved but no longer reverse clicks.
Disabling a category's popup also disables its drawer. Popup direction, preferred action,
automatic or manual priority, category order, assignments and exclusions are
profile-specific. Players can create named categories and assign item, toy,
mount or known spell IDs. Entries retains manual additions, favorites, exclusions and ordering.
Removing a manual entry does not prevent automatic rediscovery. Manual ordering
takes precedence over automatic favorite ordering.
The Settings Layout preview reorders enabled categories by dragging, with a
visible insertion marker and horizontal scrolling. A drop saves immediately
after any shared-profile confirmation; the existing Layout Editor still
moves the whole bar and its Apply/Cancel behavior is unchanged. Button size
and spacing use sliders; a Utility Bar-specific scale is not supported.
Older buttons-per-row settings remain saved but are no longer used.

Utility preferences are stored inside the existing profile settings.
Legacy `utilityBarProfiles` entries are copied on first use and retained
unchanged. Existing flat entries, favorites, exclusions, ordering and placement
are preserved; old primary/drawer placement is retained as historical data but
does not determine category layout. Unknown and unavailable entries remain
saved. Duplicating, renaming, deleting, and resetting profiles use the normal
profile lifecycle. Default is read-only in Settings, and shared-profile edits
require confirmation.

Item, owned toy and known spell actions use Blizzard secure button attributes.
Mount buttons call the Mount Journal's `C_MountJournal.SummonByID` from a
right-click, as Blizzard's Mount Journal does; mount use is blocked in combat.
The experimental `/use mount:<mountID>` macro is no longer used.
Mount discovery defaults to Blizzard favorites that are collected and not hidden
on the current character; temporary usability is checked separately. Mount Source
can also show all collected mounts. Toy Source defaults to Favorites Only and can
show All Collected from the known owned toy snapshot. Names come from the localized collection APIs. Saved choices
are retained when unavailable or unfavorited but cannot activate until
eligible again. Saved favorited toys are verified directly even when filtered
out of the Toy Box. Items absent from the last successful bag scan are not activated.
The item action can equip equippable items, as Blizzard's secure item handler
does. Discovery reads inventory bags, collected mounts, and the currently
filtered Toy Box list; it never changes Toy Box search or filters. The toy
snapshot is partial: filters can hide favorites and All Collected does not claim
to include the complete collection. Previously known owned toys are revalidated
by ID and retained when absent from the exposed list. Saved metadata is
provisional until verified, and partial scans do not replace a verified complete
saved snapshot. Missing APIs and uncached item metadata can leave discovery
incomplete. Item-data completion and bag events do not rescan toys. Relevant
collection and favorite updates are debounced.
Bag, mount and toy scans and ownership checks for saved filtered entries are
cached and processed in batches of at most 32 steps; disabled modules do not
schedule discovery. Profile changes, option changes, reinitialization and
disabling invalidate pending work. Manual entries and
categories each have a limit of 24; saved selections are not truncated.

Automatic categorization uses, in order, explicit profile assignments, a
small curated item table, verified on-use spell IDs, and conservative localized
tooltip matches. Unknown entries require an explicit Custom assignment. Combo
and mage food appear in both Food and Drinks; feasts have a separate category.
Hearthstone toys appear under Hearthstones rather than general Toys, while explicit
custom assignments remain available. Quest items, bandages, elixirs and flasks
retain their class-based categories. Generic potion and food/drink subclasses
are not sufficient to classify an effect.

In Categories, the category and entry dropdowns show localized names and
icons; entry choices are restricted to eligible members of the selected
category. Use Entries to assign a discovered or manual entry to a category.
The "Use only in this category" toggle overrides automatic membership; turning
it off restores automatic membership without deleting older assignments.
Multiple explicit assignments are supported. Preferred Action selects the
right-click action and its icon; Preferred Icon is used when no action is
available. Unavailable saved preferences are retained and shown as unavailable.
For Mounts, the optional Keep Last Used Mount setting remembers a successfully
activated drawer mount per character and profile. It temporarily falls back if
that mount becomes unavailable, without deleting the remembered selection.
Strongest First controls use of curated ranks in sorting.
Category exclusions and global exclusions remain separate. Drawer entries sort
usable first, then preferred, manual entry order, curated rank and stable ID.
The same typed category resolution drives Settings, the bar and drawers. Settings
reports discovered, eligible and currently usable counts separately. An eligible
temporarily unusable mount remains visible with no unsafe action; its saved
preference can recover. Saved icon and action preferences that no longer belong
to the category are retained, but do not select an unrelated entry.
Under Popups, "Automatic priority" chooses the first verified usable entry.
Quick-use items additionally require a verified on-use spell from bag discovery.
Items known to be
unusable or above the player's level are never chosen automatically. If
usability cannot be verified, automatic item selection is disabled. Manual
priority uses the chosen preferred action only if usable and does not choose a fallback.
This is not a cooldown-aware recommendation. Priority values only rank the
verified health and mana potion variants listed below; other items tie and use
stable ID order. Players may prefer a different item for contextual reasons.

The classifier caches by item ID, including ambiguous results. Item metadata
completion invalidates the relevant entry, and changing the curated data
requires incrementing its `version`. The tooltip fallback runs only in bounded
bag discovery outside combat, verifies the bag slot, and accepts only exact
localized descriptions on structured on-use lines. It refuses to classify if
the reference descriptions are incomplete or ambiguous. Tooltip descriptions
may be unavailable until the client loads spell data; those items remain
unknown until relevant item metadata is invalidated or the UI reloads.
No tooltip parsing occurs while configuring secure actions.

Shared4 exposes the Utility Bar service. The bar uses Shared4 Profiles,
Combat, Scheduler, and Gameplay.Items where they provide the required
operations; the mount adapter does not expose favorite or hidden fields, so
the bar validates the native mount result directly without changing Shared4.
ModuleManager and LayoutManager remain the authorities for
enablement and positions. Shared4 Toys exposes only an any-toy check, not
enumeration or per-toy ownership. Its SecureActions service currently
supports action and spell buttons, not item or toy actions, so the Utility Bar
uses the native secure template directly and configures it only out of combat.
Potential future Shared4 extensions for filtered collections and item/toy
secure actions are PROPOSED, not implemented or assumed safe.

## Retail API evidence

The installed executable reports 12.1.7.71586. No exported Blizzard source
was found locally and no WoW Knowledge MCP was available. The following
source-level observations use a locally inspected public mirror snapshot,
[`1b7e7107d1f403ecbffa334516e711861f8eb15e`](https://github.com/Gethe/wow-ui-source/tree/1b7e7107d1f403ecbffa334516e711861f8eb15e),
whose commit identifies the same build. VERIFIED means source evidence only,
not proof that an insecure call is permitted during combat.

| API / signature | Status and source evidence |
| --- | --- |
| `UnitCastingInfo(unit) -> name, displayName, textureID, startTimeMs, endTimeMs, isTradeskill, castID, notInterruptible, castingSpellID, castBarID, delayTimeMs`; `UnitChannelInfo(unit) -> name, displayName, textureID, startTimeMs, endTimeMs, isTradeskill, notInterruptible, spellID, isEmpowered, numEmpowerStages, castBarID` | VERIFIED in `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:828,870`; cast fields can be secret when restricted and the unit argument has an untainted restriction. |
| `issecretvalue(value) -> boolean`; `canaccessvalue(value) -> boolean` | VERIFIED in `Blizzard_APIDocumentationGenerated/FrameScriptDocumentation.lua:287,65`; the latter concerns the immediate caller's permission and does not itself declassify a value. |
| `InCombatLockdown() -> boolean` | VERIFIED in `Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua:45`. |
| `PLAYER_REGEN_ENABLED` | VERIFIED synchronous event in `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:3891`; callers must still recheck lockdown. |
| `SecureActionButtonTemplate` | VERIFIED in `Blizzard_FrameXML/SecureTemplates.xml:4`; spell, toy, and item handlers use different attributes in `SecureTemplates.lua:396,407,418`. Actual combat activation is UNVERIFIED. |
| Button-specific secure attributes | VERIFIED in `Blizzard_FrameXML/SecureTemplates.lua`: `type1` applies to left clicks and `type2` to right clicks. The drawer uses an ordinary hooked handler only outside combat; it does not invoke protected actions. |
| `SecureHandlerClickTemplate` | VERIFIED in `Blizzard_RestrictedAddOnEnvironment/SecureHandlerTemplates.xml:29`; it executes a restricted click handler. This does not establish permission to modify a particular Blizzard frame. |
| `C_ToyBox.GetNumFilteredToys()` and `C_ToyBox.GetToyFromIndex(index) -> itemID`; `PlayerHasToy(itemID)` | VERIFIED as used in `Blizzard_Collections/Mainline/Blizzard_ToyBox.lua:363,547`; enumeration follows current filters. Complete unfiltered enumeration is UNVERIFIED. |
| `C_ToyBox.GetToyInfo(itemID) -> itemID, toyName, icon, isFavorite, ...` | VERIFIED in `Blizzard_Collections/Mainline/Blizzard_ToyBox.lua:515`. |
| `C_MountJournal.GetMountIDs() -> IDs`; `GetMountInfoByID(id) -> name, spellID, icon, isActive, isUsable, sourceType, isFavorite, isFactionSpecific, faction, shouldHideOnChar, isCollected, ...` | VERIFIED in `Blizzard_APIDocumentationGenerated/MountJournalDocumentation.lua:264,273`. |
| `C_Item.GetItemSpell(itemInfo) -> spellName, spellID`, `IsItemDataCachedByID(itemInfo) -> boolean`, `RequestLoadItemDataByID(itemInfo)` | VERIFIED in `Blizzard_APIDocumentationGenerated/ItemDocumentation.lua:970,1520,1710`; returned metadata can be unavailable and arguments have an untainted restriction. |
| `C_Item.GetItemInfoInstant(itemInfo) -> itemID, itemType, itemSubType, itemEquipLoc, icon, classID, subClassID` | VERIFIED in `Blizzard_APIDocumentationGenerated/ItemDocumentation.lua:659`; class and subclass names are documented by [ItemClass](https://warcraft.wiki.gg/wiki/Enum.ItemClass) and [ItemConsumableSubclass](https://warcraft.wiki.gg/wiki/Enum.ItemConsumableSubclass). These facts do not distinguish healing/mana potions or food/drinks. |
| `C_Item.GetItemInfo(itemInfo)` and `C_Item.IsUsableItem(itemInfo)` | VERIFIED in `ItemDocumentation.lua:626,1627`. Item info may be unavailable; its fifth return is minimum level. Usability is checked before automatic selection. |
| `C_Item.GetItemCount(itemInfo, includeBank, includeUses, includeReagentBank, includeAccountBank)` | VERIFIED in `ItemDocumentation.lua:451`. The bar instead uses its bounded bag-slot inventory because bank and other storage items are not available actions. |
| `C_TooltipInfo.GetBagItem(bag, slot)` | VERIFIED in `TooltipInfoDocumentation.lua:137`; it may return nothing and arguments must be untainted. [TooltipDataLineType](https://warcraft.wiki.gg/wiki/Enum.TooltipDataLineType) documents the structured `ItemSpellTriggerOnUse` type. |
| `BAG_UPDATE_DELAYED` | VERIFIED unique event in `ContainerDocumentation.lua:675`; repeated events are coalesced by the bar. |
| `C_Spell.GetSpellDescription(spellID)` | [Documented](https://warcraft.wiki.gg/wiki/API:C_Spell.GetSpellDescription) to return localized text that may be empty while spell data is loading; incomplete reference text never establishes a classification. |
| Item and toy activation | VERIFIED source handlers use secure `item` and `toy` types respectively; item handling may equip. The exact client behavior and taint safety are UNVERIFIED without Retail testing. |

INFERRED: a selected owned toy remains addressable by ID when filters change;
the persistence behavior is implemented and mocked, but not verified in-game.
No protected combat operation is inferred to be permitted by these findings.

## Curated classification evidence

Item sources are public reference data, not a copied AutoBar or PeriodicTable
dataset. Different potion variants are ranked using their listed restoration
amounts; those rankings are not based on required level.

- Health: [Silvermoon Health Potion](https://warcraft.wiki.gg/wiki/Silvermoon_Health_Potion)
  `241305`, `241304`; [Concentrated Silvermoon Health Potion](https://warcraft.wiki.gg/wiki/Concentrated_Silvermoon_Health_Potion)
  `271883`, `271884`; [Potent Healing Potion](https://warcraft.wiki.gg/wiki/Potent_Healing_Potion)
  `258138`; [Algari Healing Potion](https://warcraft.wiki.gg/wiki/Algari_Healing_Potion)
  `211878`, `211879`, `211880`.
- Mana: [Lightfused Mana Potion](https://warcraft.wiki.gg/wiki/Lightfused_Mana_Potion)
  `241301`, `241300`; [Algari Mana Potion](https://warcraft.wiki.gg/wiki/Algari_Mana_Potion)
  `212239`, `212240`, `212241`.
- Food: [Bloodthistle-Wrapped Cutlets](https://warcraft.wiki.gg/wiki/Bloodthistle-Wrapped_Cutlets)
  `242296`. Water: [Mana Lily Tea](https://warcraft.wiki.gg/wiki/Mana_Lily_Tea)
  `242297` and [Bloom Nectar](https://warcraft.wiki.gg/wiki/Bloom_Nectar) `260261`.
  Combo: [Mana-Infused Stew](https://warcraft.wiki.gg/wiki/Mana-Infused_Stew)
  `242303`. Mage: [Conjured Mana Bun](https://warcraft.wiki.gg/wiki/Conjured_Mana_Bun)
  `113509` and [Conjured Mana Cake](https://warcraft.wiki.gg/wiki/Conjured_Mana_Cake)
  `65499`.
- Feasts: [Blooming Feast](https://warcraft.wiki.gg/wiki/Blooming_Feast)
  `242273`, [Hearty Blooming Feast](https://warcraft.wiki.gg/wiki/Hearty_Blooming_Feast)
  `242745`, and [Feast of Knowledge](https://warcraft.wiki.gg/wiki/Feast_of_Knowledge)
  `275266`. Travel: [Hearthstone](https://warcraft.wiki.gg/wiki/Hearthstone)
  `6948`, [Garrison Hearthstone](https://warcraft.wiki.gg/wiki/Garrison_Hearthstone)
  `110560`, and [Dalaran Hearthstone](https://warcraft.wiki.gg/wiki/Dalaran_Hearthstone)
  `140192`; the last two are toys.

Additional hearth-related IDs verified individually against Wowhead's item
tooltip endpoint (`https://nether.wowhead.com/tooltip/item/ID?dataEnv=1&locale=0`):
`28585`, `142298`, `64488`, `93672`, `162973`, `163045`, `165669`, `165802`,
`166746`, `166747`, `168907`, `172179`, `180290`, `182773`, `183716`,
`184353`, `188952`, `190196`, `190237`, `200630`, `206195`, `208704`,
`228940`, `263933`, `281136`, `281615`. The list is not exhaustive; unknown
hearth toys can be assigned manually. `28585` and `142298` are equippable and
the secure item handler can equip them instead of immediately teleporting.

The on-use spell mappings are linked directly by public item tooltip data:
health `1234768`, `1295247`, `1262857`; mana `1236648`; mage food `167152`;
water `1291791`; feast `1259656`; hearthstone `8690`. For example, the
[Silvermoon tooltip](https://nether.wowhead.com/tooltip/item/241304?dataEnv=1&locale=0),
[concentrated tooltip](https://nether.wowhead.com/tooltip/item/271884?dataEnv=1&locale=0),
[potent tooltip](https://nether.wowhead.com/tooltip/item/258138?dataEnv=1&locale=0),
[mana tooltip](https://nether.wowhead.com/tooltip/item/241300?dataEnv=1&locale=0),
[mage tooltip](https://nether.wowhead.com/tooltip/item/113509?dataEnv=1&locale=0),
[water tooltip](https://nether.wowhead.com/tooltip/item/260261?dataEnv=1&locale=0),
[feast tooltip](https://nether.wowhead.com/tooltip/item/242273?dataEnv=1&locale=0),
and [hearthstone tooltip](https://nether.wowhead.com/tooltip/item/6948?dataEnv=1&locale=0)
identify the corresponding item-use effects, not crafting recipes. Source
data and actual Retail behavior can change.

## Retail limitations

- If player cast data becomes restricted after combat begins while the
  Blizzard player bar is suppressed, restoration must wait until combat ends;
  without a previously visible safe presentation neither bar may be visible
  in the meantime. Blizzard may also change native alpha while combat prevents
  Armory from correcting it. This remains a release blocker.
- Popup visibility and paging cannot be changed in combat; an already-open
  popup stays in its prior state until a safe update.
- A bag change in combat cannot safely clear previously configured secure
  item attributes until combat ends; availability can therefore become stale.
- Only positions applied through Layout Editor are saved to the active
  profile. The Utility Bar has no separate direct-drag handler.
- Secure activation, discovery, native cast bar behavior, and profile/layout
  transitions require in-client Retail acceptance testing. Lua mocks do not
  establish that gameplay or taint behavior is correct.

## AutoBar behavioral reference

The reference was reviewed at
[`03212cd4133dd5bd9a1face8cc5f636d3d1e0bf1`](https://github.com/MuffinManKen/AutoBar/tree/03212cd4133dd5bd9a1face8cc5f636d3d1e0bf1).
Its category definitions and Retail data use named curated item sets and
dynamic collections. Its search component scans bags and maintains indexed
and sorted per-button membership; buttons select a primary action and arrange alternatives
in directional popups. Its options and database support custom categories,
ordering, visibility and scoped configuration. Its popup implementation uses
secure handlers; this implementation instead permits popup changes only out
of combat and does not copy its code or artwork. Retail combat behavior and
taint safety of Armory's own popup presentation remain UNVERIFIED.
LibPeriodicTable organizes item IDs into named sets, lazily parsing compressed
set data. AutoBar associates values and optional priority sets with category
membership; Armory uses only its own small sourced table.
