# Theme system and Dark Obsidian

## Verified architecture

- `Core/ThemeManager.lua` owns the static theme registry, theme resolution,
  optional minimap artwork paths, availability checks, and staged preview/apply.
- `UI/SettingsPanel.lua` owns the existing Appearance > Themes picker and
  preview controls. Theme settings continue to use the existing `theme` field.
- `Core/Settings.lua` defaults `theme` to `modernarmory`; profile snapshots
  already include this setting, so no profile schema change is needed.
- `ArmoryPrototype.toc` declares `ArmoryPrototype_ArtPack` as an optional
  dependency. Core faction emblems are under `Textures/Factions`; the optional
  pack is not present in this repository.
- `UI/Theme.lua` continues to provide the existing accent and faction-emblem
  helpers. The new reusable presentation tokens live on registry entries and
  are consumed by the existing Settings panel.

## Implementation

`darkobsidian` is a core-available registry entry with the display name
**Dark Obsidian**. It uses no optional textures. Its palette adds near-black
surfaces, cool metallic borders, restrained gold accents, blue hover/selection
states, and higher-contrast text. The existing `modernarmory` identifier,
default value, and legacy `Modern Armory` alias remain supported.

The Settings panel now consumes shared palette tokens for its panel surfaces,
cards, borders, buttons, hover, selection, and disabled states. The Modern
Armory values retain the established dark-and-gold presentation. Selecting a
registered optional city theme while its art pack is absent preserves that
selection in SavedVariables and temporarily renders the Modern Armory colors;
the preferred theme becomes active again when the pack loads. Unknown IDs are
rejected by staged apply before other appearance preferences are written.

## Optional artwork and limitations

The manager returns no texture path when the art pack is not loaded, when the
theme has no artwork, or when the component/shape is unsupported. Dark
Obsidian is explicitly marked as core-only. Existing city theme paths remain
available when the optional pack is loaded.

The optional art-pack source and an asset manifest are not present here, so
core cannot verify that each individual legacy city texture file exists after
the pack reports loaded. Its actual file inventory and missing-file behavior
remain unverified. A future art-pack change should provide a verified asset
manifest/registration contract if individual-file detection is required.

Theme-aware restyling is applied to the existing Settings panel. Other
components with hard-coded colors, including the Character Sheet, are not
redesigned by this change; their broader token adoption requires integration
work outside the authorized theme files.

## Automated validation

`tests/theme_manager.lua` adds focused checks for the default, Dark Obsidian
availability, preference persistence, unavailable-art fallback, unknown-theme
preview rejection, and texture path behavior. It could not be executed in this
environment: no Lua interpreter is installed, and permission to acquire a
temporary interpreter was denied. `git diff --check` passed. Calculated
Dark Obsidian contrast ratios are 16.62:1 for body text on content, 10.67:1
for muted text on the sidebar, 9.94:1 for accent text on selected items, and
4.43:1 for disabled text on disabled controls. These are palette calculations,
not an in-game rendering test.

## In-game regression checklist

- Confirm Modern Armory remains the default and retains its current dark/gold
  colors.
- Apply Dark Obsidian, close/reopen Settings, and confirm its colors persist.
- Confirm hover, selected, disabled, header, card, border, and text states are
  legible in Dark Obsidian.
- Select a city theme without the optional pack; confirm the preference stays
  saved, Modern Armory colors are used temporarily, and no texture is assigned.
- Install/load the art pack and confirm the saved city theme and minimap art
  become available.
- Switch profiles and verify each profile's theme preference remains intact.
- Confirm all existing theme IDs and the `Modern Armory` alias still resolve.

No in-game validation was performed for this change.
