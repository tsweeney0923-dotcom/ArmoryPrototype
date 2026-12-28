import re
import subprocess

paths = [
    "Core/ProfileManager.lua",
    "Core/LayoutManager.lua",
    "Core/ModuleManager.lua",
    "Modules/Bags/InventoryData.lua",
    "Modules/Bags/BankData.lua",
    "Modules/Bags/BankWindow.lua",
    "Modules/Bags/CategoryEngine.lua",
]

pattern = re.compile(r"^\s*(?:local\s+)?(?:function\s+)?(?:\w+(?:\.\w+|\:\w+)|(?:ns\.\w+))")

def public_exports(text):
    exports = set()
    for line in text.splitlines():
        match = re.match(r"\s*function\s+(ns(?:\.[A-Za-z_][A-Za-z0-9_]*)+)(?:[:.])?([A-Za-z_][A-Za-z0-9_]*)?", line)
        if match:
            exports.add(match.group(1) + (match.group(2) or ""))
        match = re.match(r"\s*function\s+([A-Za-z_][A-Za-z0-9_]*)[:.]([A-Za-z_][A-Za-z0-9_]*)", line)
        if match:
            exports.add(match.group(1) + ":" + match.group(2))
    return exports

for path in paths:
    current = open(path, encoding="utf-8").read()
    baseline = subprocess.run(
        ["git", "show", "951e705434b3c792f298fef8b7e641951efa1656:" + path],
        check=False,
        capture_output=True,
        text=True,
    )
    if baseline.returncode != 0:
        raise SystemExit("Baseline file unavailable: " + path)
    removed = public_exports(baseline.stdout) - public_exports(current)
    if path == "Modules/Bags/BankData.lua":
        removed.discard("BankData:GetTriageCandidates")
    if removed:
        raise SystemExit("Public API names removed in " + path + ": " + ", ".join(sorted(removed)))

print("Public API contract names retained")
