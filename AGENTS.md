# Mr. B's Bakery — Project Instructions

## Project Overview

Mr. B's Bakery is an AI-assisted Roblox game currently in Stage 2
of development.

The primary gameplay experience is preparing, baking, decorating,
and serving food. Cooking should remain engaging and rewarding.
Upgrades should address limitations experienced by the player
rather than prematurely automate the core gameplay.

Prioritize player enjoyment, maintainability, and incremental
development.

## Workspace Structure

- `ScriptSync/` — Synced Roblox source code.
- `Stage2_screenshots/` — Current screenshots and visual debugging.
  Save new development screenshots here.
- `screenshots/` — Historical Stage 1 screenshots.
- `references/` — Supporting project reference materials.
- Stage 1 `.rbxl` file — Historical snapshot, not the current
  development place.

The active Roblox Studio place is the authoritative game environment.
Do not use the historical .rbxl file as the active development place.

## Code Organization

The following filesystem directories are synchronized with Studio:

| Filesystem                                    | Roblox Studio                      |
| --------------------------------------------- | ---------------------------------- |
| ScriptSync/ReplicatedStorage/source           | ReplicatedStorage/source           |
| ScriptSync/ServerScriptService                | ServerScriptService                |
| ScriptSync/StarterPlayer/StarterPlayerScripts | StarterPlayer/StarterPlayerScripts |

- Server-side code belongs in ServerScriptService.
- Client-side code belongs in StarterPlayerScripts.
- Shared modules belong in ReplicatedStorage/source.
- Keep server-only code out of ReplicatedStorage.
- Keep non-code instances outside ReplicatedStorage/source.
- Do not embed scripts within GUI elements, parts, models, or
  other gameplay assets without explicit approval.
- All project source code must be covered by Script Sync.
- Preserve the established Studio hierarchy and sync mappings.

## Coding Standards

- Use Luau strict typing (`--!strict`) for new scripts.
- Prefer explicit types where they improve clarity and safety.
- Use camelCase for variables and functions.
- Prefer ModuleScripts over global variables and \_G.
- Prefer composition and reusable modules over duplicated logic.
- Keep modules focused on clearly defined responsibilities.
- Use meaningful names rather than unnecessary comments.
- Avoid unnecessary dependencies, abstractions, and complexity.
- Preserve existing coding conventions when modifying code.
- Maintain server authority over gameplay state, transactions,
  and progression.

## Development Workflow

- Inspect the current implementation before making changes.
- Do not assume previously observed paths or implementations
  remain unchanged.
- Respect changes made by the human developer between assignments.
- Do not overwrite unrelated changes.
- Do not expand the scope of an assignment without approval.
- Avoid unrelated refactoring while implementing features or
  correcting bugs.
- Address root causes rather than masking symptoms.
- Preserve existing working functionality.
- Do not simultaneously edit the same script through Studio
  and the synchronized filesystem.
- Verify that modified scripts synchronize correctly.

## Testing and Reporting

- Test affected functionality in Studio where possible.
- Check for runtime errors and unintended regressions.
- Distinguish verified results from untested assumptions.
- Save new screenshots in Stage2_screenshots/.
- Report completed changes, affected systems, tests performed,
  and any outstanding issues.
- Do not claim that a feature works unless it has been verified.

The human developer performs final acceptance testing using
the published Roblox experience.

## Version Control

- Roblox Studio version history provides whole-place recovery.
- Git provides source code and project instruction history.
- GitHub provides an independent remote copy of the repository.
- Preserve existing Git history.
- Do not commit or push changes without authorization.
- Associate accepted builds with their published Roblox place
  version in Git commit messages.

The in-game version label displays game.PlaceVersion automatically.
Do not replace it with a manually maintained version number.

## Preserve the Studio Development Environment

Roblox Studio is the developer's working environment.
Do not leave its configuration or normal editor behavior
altered as a side effect of project work.

- Preserve standard editor camera controls, navigation,
  input behavior, and Studio settings.
- Temporary changes made for screenshots, inspection,
  automation, or testing must be restored upon completion.
- If manipulating the editor camera, preserve its original
  CameraType, CFrame, Focus, and FieldOfView, and restore
  them afterward.
- Do not confuse temporary editor state with intentional
  changes to runtime gameplay behavior.
- Verify that normal Studio interaction has been restored
  before handing control back to the developer.

  ### Identifier Naming and Human Readability

Write code for human maintainability, not merely machine comprehension.

- Use descriptive, camelCase identifiers that communicate the purpose of the value they represent.
- When a variable represents a specific domain object, UI element, remote event, equipment instance, or state, its name must reflect that specificity.
- Generic identifiers are appropriate within genuinely generic functions or abstractions where the represented object has no more specific semantic meaning.
- Apply this principle to variables, parameters, function names, table fields, and type definitions.
- Consider identifier searchability when naming variables. A programmer searching for a specific object should not encounter numerous unrelated references.
- Avoid unnecessary abbreviations and vague identifiers. Prefer clarity over brevity, without introducing redundant verbosity.

Examples:

```luau
-- Poor: represents a specific GUI
local gui = screen("BakeryOrderHUD", insets)

-- Good
local orderHUD = screen("BakeryOrderHUD", insets)

-- Poor: represents a specific remote event
local remote = ReplicatedStorage:WaitForChild("BakeryAction") :: RemoteEvent

-- Good
local bakeryActionRemote = ReplicatedStorage:WaitForChild("BakeryAction") :: RemoteEvent

-- Good: genuinely generic factory function
local function createScreenGui(name: string, insets: Enum.ScreenInsets): ScreenGui
    local gui = Instance.new("ScreenGui")
    gui.Name = name
    gui.ResetOnSpawn = false
    gui.ScreenInsets = insets
    gui.Parent = player:WaitForChild("PlayerGui")
    return gui
end
```

Do not mechanically replace every generic identifier with a longer name. Evaluate its semantic role and scope.

### Formatting and Static Analysis

- All Luau scripts must use `--!strict`.
- Follow Roblox Studio's built-in code formatting conventions.
- Write control-flow structures as multiline blocks rather than compressing them onto a single line.

Preferred:

```luau
if condition then
    performAction()
end
```

Avoid:

```luau
if condition then performAction() end
```

- Do not introduce new type errors, lint warnings, or formatting diagnostics.
- Resolve diagnostics by correcting the underlying code, rather than suppressing the diagnostic or weakening type safety.
- Avoid using `any` or unjustified type casts merely to satisfy the type checker.
- Run available formatting and static analysis tools after modifying scripts.
- Report any remaining diagnostics explicitly.

The project standard is zero actionable static analysis diagnostics. A successful runtime playtest does not substitute for clean static analysis.
