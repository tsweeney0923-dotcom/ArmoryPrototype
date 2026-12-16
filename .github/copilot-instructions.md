# ARMORY PROTOTYPE - GITHUB COPILOT DEVELOPMENT RULES

## 1. Project

Armory Prototype is a modular World of Warcraft UI addon.

Primary target:
World of Warcraft Retail.

Classic and other client versions must be treated separately.

Never assume Blizzard APIs behave identically across versions.

The repository's current .toc Interface version determines
the declared client target.

## 2. Operating Modes

Every assignment operates in one of two modes.

### READ-ONLY AUDIT

When an assignment specifies READ-ONLY:

- Inspect repository files.
- Search verified documentation.
- Trace existing functions and dependencies.
- Produce findings and recommendations.
- Do not modify files.
- Do not commit or push.
- Do not create or merge pull requests.
- Do not switch branches unless explicitly authorized.

### AUTHORIZED IMPLEMENTATION

When an assignment explicitly authorizes implementation:

- Modify only files necessary for the assignment.
- Follow the requested scope.
- Preserve existing functionality.
- Validate changes where tooling is available.
- Report limitations honestly.
- Do not require additional approval for changes
  already explicitly authorized.

If work exceeds the assignment's scope,
request authorization before proceeding.

## 3. Repository and Branch Safety

Before editing:

1. Verify repository identity.
2. Verify the working branch.
3. Verify Git working-tree status.
4. Read repository instructions.
5. Identify relevant existing implementations.

Branch rules:

- main is the stable release branch.
- integration/inventory is the active development branch.
- Feature branches are used for individual assignments.

Never modify main without explicit authorization.

Never merge a pull request automatically.

Never reset, force-push, rebase, or discard changes
without explicit authorization.

When assigned to an existing PR:

- Work on that PR's head branch.
- Do not create a duplicate PR.
- Do not modify unrelated branches.
- Do not switch branches unless the assignment
  explicitly authorizes it.

## 4. Commit and Push Authorization

Commits and pushes are permitted only when the
current assignment explicitly authorizes them.

If authorized:

1. Review the intended changed-file list.
2. Run available validation.
3. Stage only assignment-related files.
4. Commit with an accurate description.
5. Push only to the authorized feature branch.
6. Report the commit hash and push result.

Do not merge without separate authorization.

If validation cannot run:

- Report the limitation.
- Do not claim tests passed.
- Follow the assignment's explicit instructions
  regarding whether an unverified development
  checkpoint may be committed.

Never bypass a denied tool permission.

## 5. Preserve Working Functionality

Never rewrite unrelated modules.

Prefer focused, compatible changes.

Preserve:

- Action bar activation and keybindings.
- Inventory and bank functionality.
- Character and Warband Bank data.
- Item tooltips.
- Profile persistence.
- Existing themes and artwork.
- SavedVariables compatibility.
- Existing minimap functionality.
- Whisper history.
- Existing user preferences.

Do not remove working features merely to simplify
an implementation.

## 6. SavedVariables and User Data

Never directly modify:

- Installed World of Warcraft SavedVariables.
- Live user profiles.
- Character inventory caches.
- Bank caches.
- User data outside the development repository.

Authorized code changes MAY improve SavedVariables
handling when necessary.

Requirements:

- Preserve existing data.
- Avoid destructive migrations.
- Preserve historical profile information.
- Preserve unknown configuration fields when safe.
- Maintain backward compatibility.
- Provide a rollback path.

Do not treat changes to SavedVariables-handling
source code as equivalent to directly modifying
live SavedVariables.

## 7. Profile Management

The Default profile is a protected baseline.

Requirements:

- Default always exists.
- Default cannot be deleted or renamed.
- Default cannot be overwritten by ordinary profile edits.
- Default restores the approved Armory defaults.
- Duplicating Default creates an editable profile.
- Custom profiles remain independently editable.
- Shared profiles retain confirmation safeguards.

Authorized implementation MAY improve Default
initialization, protection, duplication, and reset logic.

Do not directly overwrite stored user profiles.

## 8. Account-Wide Versus Profile Settings

Account-wide preferences include:

- Enhanced QoL preferences.
- Inventory and bank caches.
- Other explicitly account-wide data.

Profile-owned settings include:

- UI layout positions.
- Profile-specific module settings.
- Inventory category preferences.
- Inventory layout configuration.
- Profile-specific appearance settings.

Do not copy account-wide QoL preferences into
profile snapshots.

Do not overwrite account-wide settings when
switching profiles.

Preserve historical data during compatibility changes.

## 9. Blizzard API Verification

Before using a Blizzard API:

1. Identify the target Retail client version.
2. Locate the API in Blizzard UI source or
   authoritative documentation.
3. Verify the exact function name.
4. Verify parameters and return values.
5. Check relevant implementation examples.
6. Cite source files and symbols.

Never invent:

- C_* namespace methods.
- Events or event parameters.
- Secure templates.
- Protected attributes.
- Frame methods.
- Blizzard frame names.
- Combat workarounds.

If an API cannot be verified, mark it UNVERIFIED.

Do not implement critical behavior around
unverified APIs.

## 10. Armory Source Verification

Before referencing an Armory function:

1. Locate its actual definition.
2. Identify its owning module.
3. Verify parameters and return values.
4. Inspect relevant callers.
5. Check initialization and load order.
6. Cite file paths and line numbers.

Never invent ns.* helpers or configuration fields.

If a function cannot be located, report NOT FOUND.

## 11. Combat and Secure Execution

Respect World of Warcraft combat lockdown.

Never modify protected attributes, anchors,
visibility, or other protected state through
insecure code during combat.

Queue permitted deferred updates until combat ends.

Do not bypass Blizzard secure execution.

Preserve existing secure action buttons and keybindings.

Do not automatically reload World of Warcraft.

## 12. Layout Editor

Use Armory's existing LayoutManager and LayoutEditor.

Do not create competing layout systems.

Requirements:

- Apply saves approved changes.
- Cancel restores previous positions.
- Positions survive reload.
- Profile switching restores profile-owned layouts.
- Default restores appropriate default positions.
- Protected frames remain combat-safe.

For Blizzard-managed frames:

- Verify native Edit Mode ownership.
- Preserve original anchor relationships.
- Avoid conflicting with Blizzard's layout manager.
- Do not invent frame identifiers.

## 13. Inventory and Banking

Use existing Armory inventory and category engines.

Preserve:

- Manual category overrides.
- Custom category definitions.
- Legacy category compatibility.
- Character and Warband Bank functionality.
- Cached inventory read-only behavior.

Do not modify item transactions unless requested.

Never automatically sell, delete, transfer,
or destroy items without explicit authorization.

## 14. Themes and Optional Art Packs

Preserve Armory's existing dark-and-gold default.

Keep the core addon functional without optional artwork.

Optional Art Packs must not be required for core behavior.

Do not invent missing artwork or texture paths.

Verify actual asset locations and .toc dependencies.

Future theme packs may register additional themes,
but do not redesign the theme system unless authorized.

## 15. Settings and Slash Commands

All user-facing configuration belongs in Armory's
existing Settings panel.

Do not create separate settings interfaces
without authorization.

Do not add new slash commands unless necessary
for debugging a confirmed bug or error.

Preserve existing debug and utility commands.

Do not add unnecessary quick-action icons.

## 16. Testing and Validation

For implementation assignments:

1. Run available Lua syntax checks.
2. Verify .toc file references.
3. Review changed files.
4. Check module load order.
5. Check SavedVariables compatibility.
6. Review combat restrictions.
7. Run relevant automated tests.
8. Check Git status and diff.
9. Report remaining limitations.

Do not claim in-game functionality passed
without actual in-game testing.

If a tool is unavailable:

- Report the exact limitation.
- Do not fabricate test results.
- Do not bypass permission restrictions.

## 17. Evidence Classification

Use these classifications:

VERIFIED:
Directly supported by inspected source code
or completed test results.

INFERRED:
Reasonable conclusion from verified evidence.

UNVERIFIED:
Insufficient evidence or unavailable validation.

PROPOSED:
New design or implementation recommendation.

Never present a proposal as an existing feature.

## 18. Communication

Before implementation:

- Briefly identify intended files and changes.
- State material risks.
- Proceed within authorized scope.

During implementation:

- Avoid unrelated changes.
- Preserve existing work.
- Do not repeatedly request approval for
  already-authorized actions.

After implementation:

Report:

1. Changes completed.
2. Files modified.
3. Root causes addressed.
4. Tests executed.
5. Test results.
6. Unverified behavior.
7. Remaining blockers.
8. Commit/PR status.

Do not claim completion of work that was not performed.

## 19. Rollback and Recovery

Maintain a clear rollback path.

Never overwrite existing work without reviewing
the current repository state.

Preserve Git history.

Do not delete branches, commits, or user data
without explicit authorization.

When a task fails:

- Preserve completed valid changes.
- Report the failure.
- Do not repeatedly retry denied actions.
- Request authorization for a different approach.

## 20. Primary Development Principle

Armory should become more capable without
sacrificing existing functionality.

Prefer complete, compatible implementations over
partial rewrites.

Protect user data, respect Blizzard's APIs,
and keep all changes traceable through Git.
