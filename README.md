# Inspector Suite

**Inspect players. Audit gear. Build your raid.**

A raid leader's toolkit for **World of Warcraft: Wrath of the Lich King 3.3.5a**.
Check equipment and raid achievements, prepare recruitment messages, and manage
applicants from one in-game window.

**Version:** 1.3.0 · **Client interface:** 30300 · **Author:** Renor

[Installation](#installation) · [Quick start](#quick-start) ·
[Commands](#commands) · [Troubleshooting](#troubleshooting) ·
[Contributing](CONTRIBUTING.md)

## Changes in 1.3.0

- Gear rows show socketed gem icons with individual item tooltips, empty sockets,
  and an enchant icon with visible effect text and its own tooltip. Uncached gems
  update when item data arrives. Enchants use a shared engraving icon.
- Tier 9 and Tier 10 have dedicated cards above the inspection tabs, showing
  equipped totals, matching sets, and active 2-piece/4-piece thresholds.
- Normal ToC and heroic ToGC have separate experience filters and completion
  statistics, with explicit raid names in boss rows and recruitment choices.
- Recruitment uses two columns with all options visible above its message preview.
  Choose Any role or Class or spec, with a multi-select channel picker.
  Achievement requirements, copy text, and a live byte counter make ads easier to prepare.
- Shared dropdowns and readable class colors improve navigation throughout the
  addon. Applicant and raid rows also show class icons.

## Changes in 1.2.2

- The default Experience overview combines milestone status, boss kills, and
  earned dates in the same rows and fits without scrolling.
- Reports preserve manual edits for the selected character. Reset report restores
  generated text. Meta gems, belt buckles, and low-tier gems appear in reports.
- Reports and recruitment messages share a paced chat queue. Group reports require
  a party/raid, and stopping automatic recruitment cancels its pending messages.
- Recruitment retains the chosen channel and reports when it is not joined.
  Class details include Frost Mage, Beast Mastery, Subtlety, and Blood DPS.
- Applicant names retain realm suffixes, and membership follows the actual roster.
  Party invite permissions, full groups, and rejected invites are checked.
- Blizzard options save reliably; older or edited settings are normalized while
  preserving intentionally cleared choices. Removed obsolete UI/PvP code.

## Features

- **Themes** - Choose the window's look under Settings > Display > Appearance.
  **Default** is the original dark interface. **Wrath of the Lich King** uses an
  Icecrown frost palette, frozen textures, and a Cinzel Decorative title.
  Navigation and functional labels use the same readable font in both themes.
  Changing theme reloads the interface.
- **Readable interface** - Choose Compact (530 x 620) or Comfortable (530 x 740)
  in Settings > Display > UI density. Comfortable adapts its height on smaller
  screens and adds larger text, roomier rows,
  and more space for applicant lists and announcement previews. Density changes
  reload the interface. Gear rows scroll; click one to read its audit details.
  Selected controls retain their selection marker through hover. Recruitment widens
  to 900 pixels for two columns: raid/classes on the left and all requirements,
  reserves, channel and repeat settings on the right, with no setup scrolling.
  Other tabs return to their normal width; Comfortable adds message-preview space.
- **Tier set tracking** - Inspection shows equipped T9/T10 counts and matching
  2-piece/4-piece thresholds in separate T9 and T10 cards. Hover for individual sets. Both
  T9 factions and all upgrade ranks are included; mixed spec sets stay separate.
- **Clear recruitment needs** - Choose Any role or Class or spec. Recruit any
  spec of a class or narrow it to specific specs by clicking its class icon.
  Choose Any spec or individual specs in the choices that open below the icons.
  Recruitment buttons and ads
  use BM for Beast Mastery Hunter, fmage for Fire Mage, and sp for Shadow Priest.
- **Combined raid experience** - Achievements and recorded boss kills share the
  Experience tab. Switch 10/25-player records; normal and heroic rows stay distinct.
  Unavailable statistics remain labeled unavailable.
- **Full statistics** - The Statistics tab lists every statistic from the
  achievement comparison (Character, Combat, Kills, Deaths, Dungeons & Raids, PvP,
  and more), with the inspected player's value beside yours. Browse by category
  or search across all categories.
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
  Require achievement links, preserve a custom draft, or copy text with Ctrl+C.
  A live counter checks the outgoing message against a 230-byte budget;
  oversized recruitment is blocked with an exact amount to shorten.
  The Send to picker supports multiple standard chat destinations and every joined
  channel, shows unavailable choices, and remembers names across channel-number changes.
- **Applicant queue** — Capture recruitment whispers, infer class, role, and
  reported GearScore, then inspect, invite, reply, or decline from the queue.
  Invite is emphasized; clearing the whole queue requires confirmation.
- **Raid group manager** - Open the Raid tab or `/ins raid` to see all eight
  groups and up to 40 members. Compact fits them without scrolling; Comfortable
  uses larger rows in a scrollable roster. Select a member, then a group
  header or empty slot to move them. Select Swap, then another member to exchange
  players between groups, including full groups. Requires raid leader/assistant;
  changes pause during combat and wait for server roster confirmation.
- **Raid tools** — Share inspection reports and move the inspected player
  between raid groups when you have the required group permissions.

## Installation

1. Download `Inspector-vX.Y.Z.zip` from the latest
   [release](https://github.com/RasouliMoein/inspector/releases/latest). It
   already contains a correctly named **`Inspector`** folder.
   (Alternatively, use **Code → Download ZIP**, then rename the extracted
   folder to **`Inspector`**.)
2. The **`Inspector`** folder must contain `Inspector.toc` directly; avoid an
   extra nested folder.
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
   **Experience** for the character's raid milestones.
3. **Prepare recruitment:** open `/ins ad`, choose raid, size, difficulty, and
   requirements. Under Players needed, choose Any role or Class or spec.
   The right Options column contains all requirements, experience notes, reserves,
   channel selection, and repeat settings.
   Review the message and byte counter, choose channels, then send once or start
   automatic broadcasts. Choose Custom to edit; Copy text selects the outgoing
   announcement for Ctrl+C.
4. **Handle replies:** open `/ins queue` to review applicants and use their
   inspect, invite, and whisper actions. Applicants must be available nearby
   to inspect their equipment.

Use `/reload` to load updated source files. When upgrading from a version before
1.2.1, restart the game client once to load tier data and raid management modules.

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
| `/ins raid` | Open the raid group manager |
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
| Recruitment does not reach a channel | Open Send to and check its availability. Join the channel or required group, and check that the server allows you to post there. |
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

The Wrath of the Lich King theme bundles **Cinzel Decorative** by Natanael
Gama, licensed under the SIL Open Font License 1.1; see
`Media/Fonts/OFL.txt`. The frost textures are generated by
`tools/make_frost_textures.ps1`.

No project license has been selected yet.
