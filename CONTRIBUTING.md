# Contributing to Inspector Suite

Inspector targets World of Warcraft **3.3.5a**, Interface **30300**. Keep changes
compatible with that client's Lua environment and native UI APIs. The addon
loads directly from source; no build or dependency installation is needed to
run it in game.

## Source layout

| Path | Purpose |
| --- | --- |
| `Inspector.toc` | Addon metadata and file load order |
| `Inspector_Tier.lua` | T9/T10 item membership and per-set equipped counts |
| `Inspector_Constants.lua` | Version, defaults, slot metadata, and item-link parsing |
| `Inspector_Core.lua` | Initialization, events, inspect orchestration, and slash commands |
| `Inspector_Hook.lua` | Shared inspect-session ownership and Blizzard inspect integration |
| `Inspector_GearScore.lua` | Adapter for separately installed GearScore providers |
| `Inspector_Audit.lua` | Gear audits and raid achievement comparison |
| `Inspector_PvP.lua` | PvP equipment and resilience detection |
| `Inspector_Advertiser.lua` | Recruitment formatting, chat queue, presets, and timers |
| `Inspector_Raid.lua` | Live raid roster, identity resolution, moves, swaps, and server confirmation |
| `Inspector_Applicants.lua` | Whisper parsing and applicant state |
| `UI/` | Shared widgets, window shell, and module interfaces |
| `UI/Inspector_UI_Theme.lua` | Theme palettes, heading font, and window decoration |
| `Media/` | Theme font (with its OFL license) and frost textures |
| `tools/` | Development scripts, such as the frost texture generator (not shipped in releases) |
| `tests/` | Lua regression suites and a Python shared-library runner |

Achievement comparison lives in `Inspector_Audit.lua`; shared inspect-session
coordination lives in `Inspector_Hook.lua`. Both initialize in TOC order before
the core installs its callbacks.

## Run the checks

Run commands from the repository root. With a Lua interpreter available:

```sh
lua tests/startup_spec.lua
lua tests/inspect_session_spec.lua
lua tests/achievements_spec.lua
lua tests/gems_spec.lua
lua tests/pvp_spec.lua
lua tests/tier_recruitment_spec.lua
lua tests/raid_spec.lua
lua tests/operations_spec.lua
lua tests/ui_spec.lua
```

Alternatively, use Python 3.8 or newer with a Lua shared library. The library
must match your Python process architecture. This runner checks the syntax of
every TOC-listed Lua file and each test suite, then runs the suites in separate
Lua states:

```sh
python tests/run_lua.py --library /absolute/path/to/lua-library
```

For example, on Windows:

```powershell
python tests/run_lua.py --library C:\tools\lua\lua51.dll
```

The tests simulate WoW APIs and widgets. They cover startup in TOC order,
shared inspect-buffer ownership, achievement comparisons, socket and gem
handling, navigation, action availability, and layout constraints. They do not
replace visual or server checks in the actual 3.3.5a client. Prefer Lua 5.1
for client compatibility checks.

## Report a bug

Include the addon version, client build or fork, client language, relevant
addons, steps to reproduce, and the expected and actual behavior. For item
audits, include the affected item link and enchant or socket details. For UI
issues, include a screenshot and your resolution/UI scale. Remove private chat
and character details you do not want to share.

## Prepare a change

- Keep each commit focused and describe the resulting behavior in its subject.
- Add or update regression coverage when changing behavior covered by the suites.
- Preserve the TOC load order and check any new API against the 3.3.5a client.
- Update the README when commands or player-facing behavior change.
- Keep the version in `Inspector.toc` and `Inspector_Constants.lua` synchronized.
- Run the relevant suites and `git diff --check` before submitting a change.

## In-game release checklist

- Test a clean install and an upgrade with existing `InspectorDB` settings.
- Test inspection with and without a compatible GearScore provider.
- Inspect while item metadata is loading; verify partial results stay labeled
  and report/rejection actions wait until the audit is ready.
- Test inspect ownership while moving the mouse over other players and while
  another addon requests inspect data.
- Test achievement completion, refresh, unavailable states, and an open Blizzard
  achievement comparison.
- Check independent gem/enchant tooltips, delayed gem icons, visible tier cards,
  and separate normal ToC versus heroic ToGC filters and clear counts.
- Check recruitment raid/size/difficulty choices, editable custom names, class
  selection and spec refinement, templates, and both pages' persistent preview.
- Check recruitment channels, long messages, recurring broadcasts, and stopping
  when the group is full.
- Check applicant filters, listening controls, inspection, invitations, and
  group permission handling.
- Test raid moves/swaps, full groups, combat, permission changes, roster reordering,
  departures, and delayed server confirmation.
- Verify the Blizzard Inspect integration, small-screen layout, and window
  position/settings persistence.
- Package the addon inside a single `Inspector` directory and verify the ZIP
  installs with `Inspector.toc` directly inside that folder.

## Publish a release

Releases are built by `.github/workflows/release.yml`; there is nothing to
package by hand.

1. In a pull request, set the new version in both `Inspector.toc`
   (`## Version:`) and `Inspector_Constants.lua` (`Inspector_Version`), and add
   a `## Changes in X.Y.Z` section to the README. Merge it into `main`.
2. Tag the merged commit and push the tag:

   ```sh
   git checkout main && git pull
   git tag v1.4.0
   git push origin v1.4.0
   ```

3. The workflow checks that the tag matches both version numbers, runs the
   regression suites with Lua 5.1, and builds `Inspector-v1.4.0.zip` containing
   a single `Inspector/` folder. It then publishes a GitHub Release with the ZIP
   attached, using the README's `Changes in 1.4.0` section as release notes.

If a check fails, nothing is published. Fix the problem, then move the tag:
`git tag -f v1.4.0 && git push -f origin v1.4.0`. To try the build without
publishing, run the Release workflow manually from the Actions tab; the ZIP is
attached to the run as an artifact.
