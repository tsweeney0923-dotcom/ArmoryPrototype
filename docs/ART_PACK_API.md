# External theme registration API

Armory exposes a versioned global API named `ArmoryThemeAPI`. Version 1 is
available after the `ArmoryPrototype` addon has loaded its files.

## Retail loading contract

An external theme addon must declare a required dependency in its TOC:

```toc
## Dependencies: ArmoryPrototype
```

`Dependencies` makes the dependency load first and prevents the theme addon
from loading when Armory is missing or disabled. Core deliberately has no
per-pack dependency list. A theme pack includes its registration Lua file in
its own TOC; registration runs during that file's normal addon load, and the
provider is considered available after WoW reports that addon loaded.

WoW loads files in the order listed by each addon's TOC. Its TOC dependency
metadata controls addon load ordering; `ADDON_LOADED` fires after an addon's
files and saved variables have loaded. The API is initialized by core's
`Core/ThemeManager.lua`, which is in the core TOC, before dependent addons run.
This contract does not scan the AddOns directory or infer installed files.
See the Retail addon references for [TOC dependencies](https://wowpedia.fandom.com/wiki/TOC_format)
and the [addon loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process).

## Registration contract, API v1

Call the API with the registering addon name and one descriptor:

```lua
local addonName = ...
local ok, result = ArmoryThemeAPI:RegisterTheme(addonName, {
    apiVersion = 1,
    id = 'publisher.pack.theme',
    name = 'Display Name',
    palette = {
        accent = {0.80, 0.60, 0.30},
        text = {0.92, 0.92, 0.94},
    },
    textures = {
        ['minimap.border.circle'] =
            'Interface\\AddOns\\Publisher_Theme\\Textures\\MinimapCircle.png',
    },
})
```

The descriptor fields are:

| Field | Required | Meaning |
| --- | --- | --- |
| `apiVersion` | Yes | Must equal `ArmoryThemeAPI.API_VERSION` (currently `1`). |
| `id` | Yes | Stable, lowercase namespaced identifier such as `publisher.pack.theme`. At least two dot-separated segments, each starting with `a`–`z` and containing only `a`–`z`, `0`–`9`, `_`, or `-`; at most 96 characters. Do not change it after release. |
| `name` | Yes | User-facing name, at most 80 characters. |
| `palette` | No | Partial map of supported color token names to RGB or RGBA arrays. |
| `textures` | No | Partial map of semantic role names to addon texture paths. |
| `faction` | No | Optional display metadata; it does not change race/faction selection. |

At least one palette token or texture role is required. Palette token names
must be from the currently supported set:
`background`, `header`, `sidebar`, `content`, `footer`, `card`, `divider`,
`subtleDivider`, `border`, `borderAccent`, `cardBorder`,
`navSelectedCategory`, `navSelectedSub`, `navHover`, `navActiveBorder`,
`windowBorder`, `borderDisabled`, `accent`, `accentText`, `button`, `primary`,
`selected`, `disabled`, `hover`, `text`, `labelText`, `muted`, and
`disabledText`. Each color has three or four numeric components from `0` to
`1`. Omitted tokens inherit the corresponding `modernarmory` token.

Texture role names are stable lowercase identifiers such as
`minimap.border.circle`, `inventory.slot.normal`, or `settings.background`.
Texture paths must be under an addon path and use a BLP, PNG, TGA, or JPEG
extension. They may refer to this pack's files or to files owned by an addon
declared as a dependency. API v1 accepts partial role maps; unknown or
currently unused roles are retained for future core consumers. The core
consumes `minimap.border.circle`, `minimap.border.square`,
`settings.background`, and `inventory.slot.normal`. Inventory also uses the
active palette's `background` and `card` tokens; without a slot texture, the
`card` token supplies the slot background.

The API returns `true, id` on success or `false, reason` on rejection. Rejected
registrations are logged. Invalid descriptors and duplicate IDs cannot replace
an existing theme. Built-in and legacy IDs are reserved. Registration copies
the validated palette and texture map so later mutation of the caller's
descriptor does not alter the registered theme.

### Legacy artwork extension

The existing unnamespaced IDs `modernarmory`, `darkobsidian`, `stormwind`,
`ironforge`, `darnassus`, `gnomeregan`, `exodar`, `gilneas`, `orgrimmar`,
`darkspear`, `thunderbluff`, `undercity`, `silvermoon`, and `bilgewater` are
reserved compatibility exceptions, not valid new theme IDs. Normal
`RegisterTheme` calls cannot replace them. The existing
`ArmoryPrototype_ArtPack` may attach artwork to them without modifying their
name, palette, race mapping, or persisted identity:

```lua
local addonName = ...
local ok, reason = ArmoryThemeAPI:RegisterLegacyArtwork(addonName, {
    apiVersion = 1,
    id = 'stormwind',
    textures = {
        ['settings.background'] =
            'Interface\\AddOns\\ArmoryPrototype_ArtPack\\Textures\\Themes\\Cities\\stormwind\\SettingsPanel.png',
    },
})
```

Only the existing provider name is currently allowlisted, and its paths must
belong to that addon. Metadata and palette fields are rejected, as are
duplicate role registrations. This allowlist is a compatibility policy, **not
authentication**: WoW addons share a Lua environment and a caller-supplied
provider name cannot prove identity. Additional providers require a future
explicit compatibility decision.

## Fallback and availability behavior

- Partial palettes inherit missing tokens from `modernarmory`.
- A missing texture role resolves to the corresponding `modernarmory` role;
  if that role has no texture available, the resolver returns `nil` and the
  caller leaves the decorative layer unapplied. To preserve its existing
  appearance, `darkobsidian` does not inherit legacy minimap borders.
- A provider is available only while WoW reports its addon loaded. Disabling or
  removing it does not rewrite SavedVariables or profile selections. The
  current selection renders with `modernarmory` until that provider registers
  again.
- The Settings selector enumerates built-in, legacy, and registered themes
  dynamically. If a previously saved external ID is no longer registered, it
  remains visible as an unavailable selection and can be replaced explicitly.
- Legacy city IDs and race-to-city mapping remain unchanged. A compatibility
  bridge resolves the old `ArmoryPrototype_ArtPack` minimap filenames and the
  Settings images under `Textures/Themes/Cities/<id>/SettingsPanel.png`, plus
  `Textures/Themes/DarkObsidian/SettingsPanel.png`. The bridge requires the
  pack to be loaded; newer registered roles take precedence. Older releases
  of that pack may lack these Settings images, which cannot be detected by the
  addon. New theme registrations are independent of that pack.
- The API validates path shape and extension, but WoW does not provide this
  contract with a filesystem scan. Pack authors must verify every referenced
  file exists in their packaged addon. A role omitted from the descriptor is
  safely handled; a misspelled path to a nonexistent file may render blank and
  must be caught by pack validation.

Retail supports BLP, PNG, TGA, and JPEG texture files. PNG paths must include
the `.png` extension. Verify actual asset dimensions and rendering in the
current client; static registration tests do not establish texture usability.
See the [Retail texture API reference](https://warcraft.wiki.gg/wiki/API:TextureBase_SetTexture).

## Minimal example pack

`examples/Armory_Theme_Example/` is a color-only addon demonstrating a valid
external registration. To make it artwork-only, omit `palette` and provide a
non-empty `textures` map. To provide both, include both fields. Keep texture
files under the addon folder and list them in its package.

Install the example folder under `Interface/AddOns/` alongside Armory, enable
both addons in WoW, and inspect Settings > Appearance > Themes after logging
in. The example registers `example.armory-theme-example.slate`; it does not
change the default or select itself automatically.

## Compatibility and versioning

API v1 is additive. New optional descriptor fields may be introduced without
changing `API_VERSION`; incompatible changes require a new version and a
documented migration period. Theme IDs are persistent user data: do not reuse
or rename released IDs. If a theme is renamed, keep its ID and update only its
display name. If an addon is renamed, preserve the theme ID and declare its
new provider name in the registration call.

## Test checklist

1. Enable Armory alone; confirm Modern Armory remains the default.
2. Enable the example pack; confirm the theme appears without changing core.
3. Register two packs; confirm both remain available.
4. Try duplicate IDs, invalid palette values, bad role names, and unsupported
   paths; confirm each returns a rejection without replacing valid themes.
5. Omit palette tokens and texture roles; confirm fallback is used.
6. Save a pack theme, disable the pack, reload, and confirm the preference
   remains stored while Modern Armory renders.
7. Re-enable the pack; confirm the saved selection becomes active again.
8. Test the legacy city minimap textures and all visuals in the live Retail
   client. In-game verification is required; unit tests are not a substitute.
