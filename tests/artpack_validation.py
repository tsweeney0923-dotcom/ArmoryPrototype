"""Audit the optional legacy ArtPack without modifying it.

The registration Lua is executed with a mock API; only use a trusted ArtPack.
"""
import argparse
import csv
import hashlib
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import zlib

REPO = Path(__file__).resolve().parents[1]
INVENTORY = REPO / "docs" / "DARK_OBSIDIAN_ASSET_INVENTORY.csv"
IDS = ("bilgewater darkspear darnassus exodar gilneas gnomeregan ironforge "
       "modernarmory orgrimmar silvermoon stormwind thunderbluff undercity").split()
CONCEPTS = {"darnassus", "ironforge", "orgrimmar", "stormwind"}
DARK = ("ActionActive ActionHover ActionNormal BagBankPanel CharacterPanel "
        "GameMenuPanel HotbarBacking InventoryHover InventoryNormal InventorySelected "
        "PanelHeader QuestTrackerPanel SettingsPanel WorldMapPanel").split()
ROOT = "Textures/Themes/"
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
FIELDS = ("filename", "relative_path", "format", "purpose", "evidence",
          "registered_keys", "consumers", "status", "header", "sha256", "duplicates")


def expected_assets():
    paths = {ROOT + "DarkObsidian/" + name + ".png" for name in DARK}
    for theme in IDS:
        paths.add(ROOT + "Cities/" + theme + "/SettingsPanel.png")
        for shape in ("Circle", "Square"):
            paths.add(ROOT + "Cities/" + theme + "/Minimap/" + shape + ".png")
            paths.add(ROOT + "Minimap/" + shape + "/" + theme + ".png")
        if theme in CONCEPTS:
            paths.add(ROOT + "Cities/" + theme + "/Concepts/AlternateCircleConcept.png")
    return paths


def expected_registrations():
    records = {("darkobsidian", "settings.background"): ROOT + "DarkObsidian/SettingsPanel.png"}
    for theme in IDS:
        records[theme, "settings.background"] = ROOT + "Cities/" + theme + "/SettingsPanel.png"
        for shape in ("Circle", "Square"):
            records[theme, "minimap.border." + shape.lower()] = ROOT + "Minimap/" + shape + "/" + theme + ".png"
    return records


def png_header(data):
    if not data.startswith(PNG_MAGIC):
        raise ValueError("invalid PNG signature")
    pos, chunks, width, height = 8, [], None, None
    while pos < len(data):
        if pos + 12 > len(data):
            raise ValueError("truncated PNG chunk")
        length = struct.unpack_from(">I", data, pos)[0]
        end = pos + 12 + length
        if end > len(data):
            raise ValueError("truncated PNG chunk data")
        kind = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        crc = struct.unpack_from(">I", data, pos + 8 + length)[0]
        if zlib.crc32(kind + body) & 0xffffffff != crc:
            raise ValueError("invalid PNG chunk CRC")
        if not chunks:
            if kind != b"IHDR" or length != 13:
                raise ValueError("missing PNG IHDR")
            width, height = struct.unpack_from(">II", body)
            if not width or not height:
                raise ValueError("invalid PNG dimensions")
        chunks.append(kind)
        pos = end
        if kind == b"IEND":
            if length or pos != len(data):
                raise ValueError("invalid PNG end")
            break
    if not chunks or chunks[-1] != b"IEND" or b"IDAT" not in chunks:
        raise ValueError("missing PNG image data or end")
    return "%dx%d; PNG chunks/CRC valid" % (width, height)


def registration_records(root, luajit):
    # Execute the real registration, not a regex approximation of its table.
    harness = r"""
ArmoryThemeAPI = { API_VERSION = 1 }
function ArmoryThemeAPI:RegisterLegacyArtwork(provider, descriptor)
  assert(provider == 'ArmoryPrototype_ArtPack' and descriptor.apiVersion == 1)
  for role, path in pairs(descriptor.textures) do
    io.write(descriptor.id, '\t', role, '\t', path, '\n')
  end
  return true, descriptor.id
end
assert(loadfile(os.getenv('ARMORY_ARTPACK_REGISTRATION')))('ArmoryPrototype_ArtPack')
"""
    env = dict(os.environ, ARMORY_ARTPACK_REGISTRATION=str(root / "ThemeRegistration.lua"))
    proc = subprocess.run([luajit, "-"], input=harness, text=True, capture_output=True, env=env)
    if proc.returncode:
        raise ValueError("registration harness failed: " + proc.stderr.strip())
    prefix = "Interface/AddOns/ArmoryPrototype_ArtPack/"
    records = {}
    for line in proc.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) != 3:
            raise ValueError("unexpected registration output: " + line)
        theme, role, path = parts
        path = path.replace("\\", "/")
        if not path.startswith(prefix) or ".." in path.split("/"):
            raise ValueError("registration escapes ArtPack: " + path)
        key = theme, role
        if key in records:
            raise ValueError("duplicate registration: " + repr(key))
        records[key] = path[len(prefix):]
    return records


def check_consumers():
    checks = {
        "Core/ThemeManager.lua": ("function manager:GetTextureForRole", "legacyArtwork[themeID]",
                                  "'settings.background'", "'minimap.border.circle'",
                                  "'minimap.border.square'", "function manager:GetTextureFor"),
        "UI/Theme.lua": ("GetTexture('Settings')", "themeBackground:SetTexture"),
        "UI/SettingsPanel.lua": ("GetTexture('Settings')", "themeBackground:SetTexture"),
        "Modules/Minimap/Minimap.lua": ("GetTextureFor('Minimap', themeID)", "border:SetTexture(path)"),
    }
    for name, needles in checks.items():
        text = (REPO / name).read_text(encoding="utf-8")
        for needle in needles:
            if needle not in text:
                raise ValueError("consumer mapping missing in %s: %s" % (name, needle))


def records_for(root, registrations):
    files = {p.relative_to(root).as_posix() for p in (root / "Textures").rglob("*") if p.is_file()}
    expected = expected_assets()
    filler = ROOT + "DarkObsidian/filler"
    if files != expected | {filler}:
        raise ValueError("texture set differs; missing=%s extra=%s" %
                         (sorted((expected | {filler}) - files), sorted(files - expected - {filler})))
    if (root / filler).stat().st_size != 1:
        raise ValueError("unexpected non-image filler")
    image_exts = {".png", ".blp", ".tga", ".jpg", ".jpeg", ".gif", ".bmp", ".webp", ".dds"}
    for file in root.rglob("*"):
        if not file.is_file():
            continue
        path = file.relative_to(root).as_posix()
        if path not in expected:
            with file.open("rb") as source:
                signature = source.read(8)
            if file.suffix.lower() in image_exts or signature == PNG_MAGIC:
                raise ValueError("unaccounted image outside expected set: " + path)
    manifest = (root / "ARTWORK_MANIFEST.md").read_text(encoding="utf-8")
    listed = re.findall(r"^-\s+`([^`]+)`\s*$", manifest, re.MULTILINE)
    if len(listed) != len(expected) or set(listed) != expected:
        raise ValueError("ArtPack manifest does not match expected PNG inventory")
    by_path = {}
    for key, path in registrations.items():
        by_path.setdefault(path, []).append("%s:%s" % key)
    rows = []
    for path in sorted(expected):
        data = (root / path).read_bytes()
        header = png_header(data)
        if "/DarkObsidian/" in path:
            purpose = Path(path).stem + " (filename suggests role)"
        elif "/Concepts/" in path:
            purpose = "alternate circle concept"
        elif "/Minimap/" in path:
            purpose = "minimap border"
        else:
            purpose = "Settings background"
        keys = sorted(by_path.get(path, []))
        consumers = []
        if any(k.endswith(":settings.background") for k in keys):
            consumers.append("UI/SettingsPanel.lua; UI/Theme.lua")
        if any(":minimap.border." in k for k in keys):
            consumers.append("Modules/Minimap/Minimap.lua; UI/SettingsPanel.lua preview")
        rows.append(dict(filename=Path(path).name, relative_path=path, format="PNG",
                         purpose=purpose, evidence="INFERRED from filename" if "/DarkObsidian/" in path
                         and not keys else "VERIFIED registration" if keys else "INFERRED from path",
                         registered_keys="; ".join(keys), consumers="; ".join(consumers),
                         status="registered; rendering UNVERIFIED" if keys else "unregistered/reserved; no consumer",
                         header=header, sha256=hashlib.sha256(data).hexdigest(), duplicates=""))
    by_hash = {}
    for row in rows:
        by_hash.setdefault(row["sha256"], []).append(row["relative_path"])
    for row in rows:
        row["duplicates"] = "; ".join(p for p in by_hash[row["sha256"]] if p != row["relative_path"])
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artpack-root", type=Path, required=True, help="trusted read-only ArtPack directory")
    parser.add_argument("--luajit", default="luajit", help="LuaJIT executable for registration harness")
    parser.add_argument("--write-inventory", action="store_true", help="update repository CSV snapshot")
    args = parser.parse_args()
    root = args.artpack_root.resolve()
    toc = (root / "ArmoryPrototype_ArtPack.toc").read_text(encoding="utf-8")
    if "## Dependencies: ArmoryPrototype" not in toc or "ThemeRegistration.lua" not in toc:
        raise ValueError("ArtPack TOC dependency or registration file missing")
    registrations = registration_records(root, args.luajit)
    expected = expected_registrations()
    if registrations != expected:
        raise ValueError("registration mappings differ: missing/changed=%s extra/changed=%s" %
                         (sorted(set(expected.items()) - set(registrations.items())),
                          sorted(set(registrations.items()) - set(expected.items()))))
    check_consumers()
    rows = records_for(root, registrations)
    if args.write_inventory:
        with INVENTORY.open("w", encoding="utf-8", newline="") as output:
            writer = csv.DictWriter(output, fieldnames=FIELDS)
            writer.writeheader()
            writer.writerows(rows)
    else:
        with INVENTORY.open(encoding="utf-8", newline="") as source:
            if list(csv.DictReader(source)) != rows:
                raise ValueError("inventory snapshot differs; investigate before regenerating")
    print("Validated %d PNGs, %d registrations, %d duplicate pairs; rendering UNVERIFIED" %
          (len(rows), len(registrations), sum(bool(r["duplicates"]) for r in rows) // 2))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        print("ArtPack validation failed:", error, file=sys.stderr)
        sys.exit(1)
