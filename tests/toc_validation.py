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
    if str(path) in seen:
        raise SystemExit("Duplicate TOC Lua reference: " + str(path))
    seen.add(str(path))
    seen_order[str(path)] = toc_index
    if not path.is_file():
        missing.append(str(path))

if missing:
    raise SystemExit("Missing TOC Lua references: " + ", ".join(missing))

required = [
    "Core/Profiles/ProfileSchema.lua",
    "Modules/Bags/Inventory/ItemIdentity.lua",
    "Modules/Bags/Triage/TriagePersistence.lua",
]
for path in required:
    if path not in seen:
        raise SystemExit("Required Phase 3 module missing from TOC: " + path)

dependencies = [
    ("Core/Compatibility/ItemAPI.lua", "Core/Items/ItemClassification.lua"),
    ("Core/Items/ItemClassification.lua", "Modules/Bags/InventoryCategories.lua"),
    ("Core/Values/ItemValue.lua", "Modules/Bags/Triage/TriageValuation.lua"),
    ("Modules/Bags/Triage.lua", "Modules/Bags/Triage/TriageExplanation.lua"),
    ("Modules/Bags/Triage/TriageExplanation.lua", "Core/UI/ItemTooltipPresenter.lua"),
    ("Core/Profiles/ProfileSchema.lua", "Core/ProfileManager.lua"),
    ("Modules/Bags/Inventory/ItemIdentity.lua", "Modules/Bags/InventoryData.lua"),
    ("Modules/Bags/Triage/TriagePersistence.lua", "Modules/Bags/Triage.lua"),
]
for before, after in dependencies:
    if before not in seen_order or after not in seen_order:
        raise SystemExit("Dependency files missing from TOC: " + before + ", " + after)
    if seen_order[before] >= seen_order[after]:
        raise SystemExit("Invalid TOC dependency order: " + before + " must load before " + after)

print("TOC validation passed: %d Lua references" % len(seen))
