# Inspector Suite

**Inspect players. Audit gear. Build your raid.**

A raid leader's toolkit for **World of Warcraft: Wrath of the Lich King 3.3.5a**.
Check equipment and raid achievements, prepare recruitment messages, and manage
applicants from one in-game window.

**Version:** 1.1.1 · **Client interface:** 30300 · **Author:** Renor

[Installation](#installation) · [Quick start](#quick-start) ·
[Commands](#commands) · [Troubleshooting](#troubleshooting) ·
[Contributing](CONTRIBUTING.md)

## Features

- **Player inspection** — Equipment, average item level, talent specialization,
  a paperdoll view, and optional GearScore integration. Results stay pinned to
  the selected player while you move your mouse over others.
- **Gear auditing** — Find missing enchants, empty sockets, low-tier gems,
  inactive meta gems, and PvP equipment. Partial results stay marked as loading
  until the required item details arrive.
- **Raid achievements** — Compare 10-player and 25-player milestones for ICC,
  Ruby Sanctum, ToC/ToGC, Ulduar, and Naxxramas, including completion dates.
- **Recruitment advertiser** — Build announcements with raid presets, role and
  specialization needs, gear requirements, and loot reserves. Queue a message
  once or run a timed broadcast with an optional stop when the group is full.
- **Applicant queue** — Capture recruitment whispers, infer class, role, and
  reported GearScore, then inspect, invite, reply, or decline from the queue.
- **Raid tools** — Share inspection reports and move the inspected player
  between raid groups when you have the required group permissions.

## Installation

1. Download the repository ZIP from **Code → Download ZIP**, or use a packaged
   release if one is available.
2. Extract it and rename the addon folder to **`Inspector`**. This folder must
   contain `Inspector.toc` directly; avoid an extra nested folder.
3. Copy that folder into your game client's `Interface/AddOns/` directory:

   ```text
   World of Warcraft/
   └── Interface/
       └── AddOns/
           └── Inspector/
               ├── Inspector.toc
               ├── Inspector_Core.lua
               ├── …
               └── UI/
   ```

4. Enable **Inspector Suite** in the character selection screen's AddOns menu.
   Start the game, or use `/reload` if the addon was already installed. Restart
   the client if a newly installed addon does not appear.
5. Type `/ins` to open the window.

### Optional GearScore integration

Install a **3.3.5a-compatible GearScoreLite or GearScore addon** that provides
`GearScore_GetScore` to display GearScore values. Inspector does not bundle a
GearScore formula or third-party scoring tables.

Without a compatible provider, the GearScore card displays **Unavailable**.
Item levels, gear audits, raid achievements, and recruitment tools remain usable.

## Quick start

1. **Inspect a player:** target someone nearby and enter `/ins target`, or open
   `/ins` and choose **Inspect Target**. Use **Inspect Self** to check your own gear.
2. **Review their gear:** open the audit to see equipment issues, then check
   **Raid Achievements** for the character's raid milestones.
3. **Prepare recruitment:** open `/ins ad`, choose a raid preset, set your
   requirements and reserves, and select the channels you have joined. Review
   the preview, then broadcast once or start the timer.
4. **Handle replies:** open `/ins queue` to review applicants and use their
   inspect, invite, and whisper actions. Applicants must be available nearby
   to inspect their equipment.

The minimap button also opens the interface. Settings control window behavior,
report contents, and other preferences.

## Commands

Both `/ins` and `/inspector` accept the following commands.

| Command | Action |
| --- | --- |
| `/ins` | Show or hide the main window |
| `/ins target` | Inspect your current target |
| `/ins details` | Open the gear audit |
| `/ins achievements` | Open raid achievements |
| `/ins ad` | Open the recruitment advertiser |
| `/ins broadcast` | Queue one announcement to the selected channels |
| `/ins ad start` | Start recurring recruitment announcements |
| `/ins ad stop` | Stop recurring recruitment announcements |
| `/ins queue` | Open the applicant queue |
| `/ins report` | Open the report dialog |
| `/ins report whisper` | Whisper a report to the inspected player |
| `/ins report raid` | Send a report to your raid or party |
| `/ins move <1-8>` | Move the inspected player to a raid group |
| `/ins config` | Open settings |
| `/ins minimap` | Toggle the minimap button |
| `/ins help` | Show the in-game command summary |

## How results and messages work

**Inspection results are snapshots.** Inspector keeps the selected player's
results on screen if another addon requests inspect data. Use **Refresh** to
request fresh equipment for that character. If they are no longer available,
target them again nearby.

**Achievement states are distinct.** Loading or unavailable data does not mean
an achievement is missing. Results are cached per character for five minutes;
use **Refresh achievements** to check again. The summary counts earned milestone
achievements, rather than boss kills.

**Applicant listening is enabled by default.** By default, it captures whispers
while the advertiser is active or within ten minutes after an announcement is
queued. The queue holds up to 50 applicants in memory and clears on `/reload`
or exit. You can pause listening or clear the queue in the applicant window.
Class, role, and GearScore inferred from whispers should be verified by inspection.

**Broadcasts are queued and paced.** Recurring announcements have a minimum
interval of 30 seconds. A queued message does not confirm that the server
accepted it; channel membership and server chat restrictions still apply.

See [inspection and recruitment behavior](docs/BEHAVIOR.md) for details about
refreshing data, timeouts, and interaction with other addons.

## Troubleshooting

| Problem | What to check |
| --- | --- |
| The addon does not appear | Verify the path is `Interface/AddOns/Inspector/Inspector.toc`, then restart the client. |
| GearScore shows Unavailable | Enable a compatible GearScore provider alongside Inspector. |
| Inspect times out or shows old results | Target the player nearby, wait for the current request to finish, then refresh. |
| Achievements show Unavailable | Target the character again and refresh achievements. Client forks and servers may differ in comparison API support. |
| Recruitment does not reach a channel | Check that you have joined the configured channel and that the server allows you to post there. |
| The applicant queue is empty | Check that listening is enabled and that recruitment is active or a message was queued recently. |

Inspector targets the original **3.3.5a client**, rather than modern Retail or
Wrath Classic clients. Some tooltip and PvP detection depends on English text
and server item data. Private-server client forks may behave differently.

## Development

The addon is written in Lua and uses the game client's native UI widgets. There
is no build step. Regression suites cover startup, inspect ownership, raid
achievements, gem auditing, and UI behavior.

See [CONTRIBUTING.md](CONTRIBUTING.md) for the source layout, test commands,
bug-report details, and the in-game release checklist.

## License

No project license has been selected yet.
