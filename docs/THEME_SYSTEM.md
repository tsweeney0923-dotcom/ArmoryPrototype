# Theme system

Armory keeps its `modernarmory` development default and existing theme IDs.
Built-in themes and external registrations share one registry. External
addons register through the versioned global `ArmoryThemeAPI`; the existing
Settings > Appearance > Themes selector reads the registry at render time.

External themes may provide a partial palette, artwork roles, or both. Missing
palette colors inherit the `modernarmory` palette. Missing artwork roles fall
back to the matching `modernarmory` role when available, otherwise no
decorative texture is applied. If an external provider is not enabled or
installed, its previously saved theme selection is preserved and Armory
renders the `modernarmory` fallback until the provider is available again.

The existing city theme IDs, race-to-city mapping, and minimap artwork paths
remain supported through a compatibility bridge for
`ArmoryPrototype_ArtPack`. It also resolves the pack's city and Dark Obsidian
Settings backgrounds. New packs do not use or depend on that bridge.
Current artwork consumers are the existing minimap and Settings background;
registering other roles does not yet skin Character Sheet, bags, bank,
action bars, Game Menu, Quest Tracker, World Map, or Settings controls.

See [External theme registration](ART_PACK_API.md) for the API v1 contract,
Retail addon loading requirements, fallback details, and a minimal example
pack in `examples/Armory_Theme_Example/`.
