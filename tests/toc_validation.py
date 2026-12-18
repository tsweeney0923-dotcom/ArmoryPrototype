from pathlib import Path

toc = Path("ArmoryPrototype.toc")
seen = set()
missing = []

for raw in toc.read_text(encoding="utf-8").splitlines():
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
    if not path.is_file():
        missing.append(str(path))

if missing:
    raise SystemExit("Missing TOC Lua references: " + ", ".join(missing))

print("TOC validation passed: %d Lua references" % len(seen))
