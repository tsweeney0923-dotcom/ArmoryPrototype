# 04 - Master Source Selection Matrix

| System | Selected source | Basis |
|---|---|---|
| Cast Bars | Feature branch implementation | Newer and safer combat/ownership behavior |
| Utility Bar | Feature branch | New implementation unavailable in main |
| Shared Lua 4 | main | Already merged in main |
| Modular inventory/Triage | `origin/integration/modular-architecture-v3` | Verified implementation set not present in installed addon |
| Enhanced QoL | main/candidate reconciliation | Conflict with Triage branch preserved conservatively |
| Profile, settings, themes | Candidate merge of feature and modular implementations | Existing compatibility retained |

The modular Triage implementation remains under conflict validation because its automated-selling policy conflicts with PR20/native-junk tests.
