# 07 - Validation Results

Passed:
- 43 Lua test files in the broad suite.
- LuaJIT syntax compilation for 0 failing Lua source files.
- 356-file SHA-256 backup manifest.
- `git diff --check`.
- No high-confidence secret patterns found.

Failed:
- `tests/inventory_hotkey.lua`: stale interaction callback can close newly opened native bags.
- `tests/enhanced_qol.lua`: native selling expectation conflicts with conservative Triage filtering.
- `tests/merchant_accounting.lua`: native selling expectation conflicts with conservative Triage filtering.
- `tests/triage.lua`: unprotected grey item selling did not execute.
- `tests/triage_retirement.lua`: this policy test rejects retaining Triage, while the modular integration intentionally retains it.

Not executed:
- Python static test suite: Python executable is unavailable.
- Art Pack integration test: trusted `ARMORY_ARTPACK_ROOT` was not supplied.
- In-game regression tests: WoW Retail was not available to this validation session.
