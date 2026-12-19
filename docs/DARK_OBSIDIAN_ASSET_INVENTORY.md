# Dark Obsidian and optional ArtPack audit

Snapshot: 2026-12-18; source is the **read-only installed**
`ArmoryPrototype_ArtPack`, not a core dependency. The companion
`DARK_OBSIDIAN_ASSET_INVENTORY.csv` contains one row per available image,
including filename, ArtPack-relative path, format, intended purpose and
evidence, registered theme/role, actual source consumer, status, PNG header
check, SHA-256, and duplicate paths. Paths and registrations are case-sensitive
in the audit even where the host filesystem is not.

## Results

**VERIFIED:** 83 PNGs, of which 40 paths are registered (14 Settings
backgrounds and 26 minimap borders); 43 are unregistered: 13 Dark Obsidian,
26 city-folder minimap duplicates and four city concepts. All 83 passed PNG
signature, nonzero IHDR dimensions, chunk bounds and CRC, and IDAT/IEND
presence checks. This is not a full image decode or proof of client support.
There are 26 SHA-256 duplicate pairs, each a city-folder minimap image and
its registered flat minimap counterpart; exact hashes and counterparts are
in the CSV. `Textures/Themes/DarkObsidian/filler` is a one-byte, extensionless
non-image, not an artwork row. No additional files were found in `Textures`.

**VERIFIED:** `ThemeRegistration.lua` registers API v1 legacy artwork for
14 IDs. Dark Obsidian registers only `settings.background`; no Dark Obsidian
minimap texture is registered or present. Its other 13 images have no
registered role and no source consumer. Their filename-derived purposes are
**INFERRED**, not a design specification. No missing files among the 40
registered mappings were found. Registration is not rendering.

**VERIFIED:** core's `ArmoryPrototype.toc` and the pack TOC declare Retail
interface `120001`; the pack depends on `ArmoryPrototype` and loads
`ThemeRegistration.lua`. Core loads `Core/ThemeManager.lua` before
`UI/Theme.lua` and `UI/SettingsPanel.lua`. Pack registration is at
`ThemeRegistration.lua:12,96-106`. `RegisterLegacyArtwork` and
`GetTextureForRole` are at `Core/ThemeManager.lua:277,434`; Settings calls
`GetTexture` at `UI/Theme.lua:29` and `UI/SettingsPanel.lua:325`, while
minimap calls `GetTextureFor` at `Modules/Minimap/Minimap.lua:94`. Legacy paths are
also synthesized centrally for older packs in `GetTextureForRole`; those
fallbacks are not evidence of registration or actual file loading.
`Core/Events.lua:148` forwards late addon loads to
`Core/ThemeManager.lua:647` (`OnAddonLoaded`).
`docs/ART_PACK_API.md` documents the existing loading and API contract.

**UNVERIFIED:** all WoW texture loading, PNG decoding by Retail, alpha,
layering, sizing, color, visual transitions, minimap shape behavior, client
events and combat behavior; no WoW runtime was used. This change uses no new
Blizzard API. Existing client APIs, including `C_AddOns.IsAddOnLoaded`, were
not independently verified against current Blizzard source in this audit.

## Coverage and missing consumers

These are source observations, not in-game assertions. A palette or accent
connection does not imply use of an ArtPack image.

| Surface | Evidence and limits |
| --- | --- |
| Settings | `UI/SettingsPanel.lua` creates `themeBackground` and requests `Settings`; `UI/Theme.lua` updates it. Dark Settings image is registered. |
| Settings navigation and controls | `UI/SettingsPanel.lua` reads palette tokens for navigation, buttons, surfaces, borders and labels; no Dark navigation/control image is registered. |
| Shared controls | `Core/UI/SettingsControls.lua` owns token-based surfaces, borders, labels and typed controls; `UI/Theme.lua` refreshes them independently of opening Settings. No Dark control image is registered. `UI/PanelTemplate.lua` supplies scrolling, not artwork. |
| Inventory | `Modules/Bags/InventoryWindow.lua` uses accent and has live/cached slots; no registered Dark slot/panel image consumer. |
| Bank and cached bank | `Modules/Bags/BankWindow.lua` uses accent and live/cached buttons; no registered Dark bank panel/slot image consumer. |
| Whispers | `Modules/Whispers/WhisperWindow.lua` has no ThemeManager artwork lookup; no registered Dark image consumer. |
| Action bars | `Modules/ActionBars/ActionBars.lua` has no ThemeManager artwork lookup; ActionNormal/Hover/Active and HotbarBacking are unused. Protected button behavior remains unchanged. |
| Cast bars | `Modules/CastBars/CastBar.lua` uses `GetAccentColor` and its own status-bar textures; no ArtPack artwork lookup. |
| LayoutEditor | `UI/LayoutEditor.lua` uses shared toggles/action styling and registered theme surfaces/borders; no ArtPack image lookup. Positions and secure layout behavior remain separately owned. |
| Minimap | `Modules/Minimap/Minimap.lua` asks ThemeManager for the selected shape and applies the returned border; Settings also previews it. Dark has no registered border and returns no Dark border. |
| ResourceMonitor | `UI/Performance.lua` uses shared controls, registered theme surfaces/borders/labels and common scrolling. No ThemeManager artwork lookup. Palette integration is not image consumption. |
| Native tooltips | Inventory, bank and action buttons use `GameTooltip`; no Dark ArtPack skin/texture consumer was located. Tooltip ownership and appearance are not changed. |

Other unregistered Dark images (CharacterPanel, GameMenuPanel, PanelHeader,
QuestTrackerPanel and WorldMapPanel) likewise have no registered consumers.
Unknown future role registrations are not proof that a core consumer exists.
No unused art was wired into frames, no position or preference was migrated,
and Modern Armory remains the default. Older pack compatibility paths remain
in place; actual registered paths take precedence.

## Reproduce

Use Python 3 and LuaJIT with a **trusted** ArtPack: the validator executes its
`ThemeRegistration.lua` against a mocked API. It reads the pack only, checks
the complete expected texture set, exact registration mapping, source consumer
markers, PNG chunks and hashes, and compares the CSV snapshot:

```powershell
python tests\artpack_validation.py --artpack-root "C:\Program Files\World of Warcraft\_retail_\Interface\Addons\ArmoryPrototype_ArtPack" --luajit "C:\Users\Drecan\AppData\Local\Programs\LuaJIT\bin\luajit.exe"
```

`--write-inventory` updates only the repository CSV after validation; inspect
changes before accepting a new snapshot. The expected set and role mapping are
deliberate audit baselines, so an intentional pack change requires review and
an update to the validator, not blind regeneration. Consumer checks are source
markers, not a substitute for UI/runtime tests.

The separate Lua integration test executes that same trusted registration
against the real core manager, including provider absence, late loading,
Dark/Modern Settings switching, shared-control refresh without SettingsPanel,
unchanged positions, mocked reload persistence, and city minimap shape resolution:

```powershell
$env:ARMORY_ARTPACK_ROOT = "C:\Program Files\World of Warcraft\_retail_\Interface\Addons\ArmoryPrototype_ArtPack"
& "C:\Users\Drecan\AppData\Local\Programs\LuaJIT\bin\luajit.exe" tests\artpack_integration.lua
```
