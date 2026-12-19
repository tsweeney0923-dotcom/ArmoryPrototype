# Shared4 migration policy

No existing module is migrated by this change. Preserve all working modules,
their public APIs, settings, profiles, layouts, bindings and SavedVariables.
Adoption is opt-in and requires a separately reviewed task.

For a future module:

1. Define its existing ModuleManager identity and Settings/ProfileManager
   contracts; do not add a competing authority.
2. Select the smallest required Shared4 services and declare their versions
   and dependencies. Keep expensive work lazy and context-specific.
3. Give all events, timers, hooks, ownership and state explicit owners. Provide
   a disable/restore path, including failed-start cleanup and combat deferral.
   Use `AcquireService`/`ReleaseService`, and retry `RELEASING` leases and
   failed UI restoration before claiming cleanup is complete.
4. Preserve data provenance; treat unavailable and restricted data honestly.
   Use explicit provider ownership and invalidate on replacement. Unclassified
   tables are opaque; construct validated records from caller-owned data before
   State or serialization. Never assume cached data or frame protection
   bypasses Retail rules. Secure buttons require the controlled creation and
   registration path; old ownerless configuration is intentionally rejected.
5. Add mocked lifecycle, failure, cleanup, combat, and profile tests. Validate
   in Retail before claiming protected-action or gameplay correctness.
6. Only after independent review migrate an existing module incrementally;
   preserve its configuration and rollback path.

The existing settings panel, themes, ArtPack, Layout Editor, and storage remain
authoritative throughout. Shared4 does not automatically add keys, migrate
data, activate a module, install bindings, or deploy code.
