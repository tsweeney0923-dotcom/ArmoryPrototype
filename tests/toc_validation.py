from pathlib import Path

toc = Path("ArmoryPrototype.toc")
seen = set()
seen_order = {}
missing = []

for toc_index, raw in enumerate(toc.read_text(encoding="utf-8").splitlines()):
    line = raw.strip()
    if not line or line.startswith("##"):
        continue
    if "\\" not in line and "/" not in line:
        continue
    path = Path(line.replace("\\", "/"))
    if path.suffix.lower() != ".lua":
        continue
    key = path.as_posix()
    if key in seen:
        raise SystemExit("Duplicate TOC Lua reference: " + key)
    seen.add(key)
    seen_order[key] = toc_index
    if not path.is_file():
        missing.append(str(path))

if missing:
    raise SystemExit("Missing TOC Lua references: " + ", ".join(missing))

retired = {
    "Modules/Bags/Triage.lua",
    "Modules/Bags/Triage/TriagePersistence.lua",
    "Modules/Bags/Triage/TriageValuation.lua",
    "Modules/Bags/Triage/TriageExplanation.lua",
    "Core/UI/ItemTooltipPresenter.lua",
}
if retired & seen:
    raise SystemExit("Retired TOC modules remain: " + ", ".join(sorted(retired & seen)))

required = [
    "Core/Profiles/ProfileSchema.lua",
    "Modules/Bags/Inventory/ItemIdentity.lua",
    "Core/Compatibility/ItemAPI.lua",
    "Core/Items/ItemClassification.lua",
    "Core/Values/ItemValue.lua",
    "Modules/Bags/Bank/BankSnapshotSafety.lua",
    "Core/UI/SettingsControls.lua",
    "Core/UI/Pagination.lua",
]
for path in required:
    if path not in seen:
        raise SystemExit("Required Phase 3 module missing from TOC: " + path)

dependencies = [
    ("Core/Compatibility/ItemAPI.lua", "Core/Items/ItemClassification.lua"),
    ("Core/Items/ItemClassification.lua", "Modules/Bags/InventoryCategories.lua"),
    ("Core/Profiles/ProfileSchema.lua", "Core/ProfileManager.lua"),
    ("Modules/Bags/Inventory/ItemIdentity.lua", "Modules/Bags/InventoryData.lua"),
    ("Modules/Bags/Bank/BankSnapshotSafety.lua", "Modules/Bags/BankWindow.lua"),
    ("Core/ThemeManager.lua", "Core/UI/SettingsControls.lua"),
    ("Core/UI/SettingsControls.lua", "UI/SettingsPanel.lua"),
    ("Core/UI/SettingsControls.lua", "UI/LayoutEditor.lua"),
    ("Core/UI/SettingsControls.lua", "UI/Performance.lua"),
    ("Core/UI/Pagination.lua", "UI/SettingsPanel.lua"),
    ("Core/Shared4/Dependencies.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Core/Shared4/Combat.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Core/Shared4/Scheduler.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Core/Shared4/Profiles.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Services/Gameplay/Items.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Services/Gameplay/Mounts.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Core/Profiles/ProfileSchema.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Core/ProfileManager.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Core/ModuleManager.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Core/LayoutManager.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Modules/UtilityBar/ClassificationData.lua", "Modules/UtilityBar/Classification.lua"),
    ("Modules/UtilityBar/Classification.lua", "Modules/UtilityBar/UtilityBar.lua"),
    ("Modules/CastBars/CastBarDiagnostics.lua", "Modules/CastBars/CastBarManager.lua"),
    ("Modules/CastBars/CastBarBlizzard.lua", "Modules/CastBars/CastBarManager.lua"),
    ("Modules/CastBars/CastBarManager.lua", "Modules/CastBars/CastBar.lua"),
]
for before, after in dependencies:
    if before not in seen_order or after not in seen_order:
        raise SystemExit("Dependency files missing from TOC: " + before + ", " + after)
    if seen_order[before] >= seen_order[after]:
        raise SystemExit("Invalid TOC dependency order: " + before + " must load before " + after)

print("TOC validation passed: %d Lua references" % len(seen))
