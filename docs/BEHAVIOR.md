# Inspection and recruitment behavior

## Selected players and shared inspect data

Inspector pins results to the player selected through Inspect Target, Inspect
Self, an applicant's inspect action, or a normal Blizzard inspect action.
Moving the mouse over another player does not change the selected player,
equipment, score, or talents.

The client shares its inspect data between addons. While a foreground request
is pending, Inspector briefly suppresses cross-player mouseover inspect requests,
such as GearScoreLite tooltip scans. This protection ends when the request
completes, is cancelled, or reaches its five-second timeout. Other inspect
requests can still replace the shared data. Responses without a player GUID
are rejected when competing requests make their ownership ambiguous.

Inspector waits for inventory readiness before auditing gems and enchants,
with a one-second fallback for clients that omit the notification. Later
inventory notifications can update the audit while Inspector still owns that
player's inspect data. Item-metadata retries use previously captured links to
avoid reading a different player's equipment from the shared buffer.

Once another inspect request replaces the data, the displayed results remain
a snapshot. **Refresh** requests new data for the pinned player. If the character
is no longer available, target that player nearby and use Inspect Target.
A timeout keeps the last completed results on screen.

## Compact inspection and tier sets

Compact uses a 530 x 620 window; Comfortable uses up to 530 x 740 with larger text
and roomier rows. Choose UI density in Settings > Display and confirm the reload.
Compact remains the default. Main navigation is horizontal. The Gear view
scrolls through all 17 audited slots. Click a row to read its audit details in
the persistent detail area. Selection stays on that slot when item data updates.
Each row has an enchant icon and
visible effect text, plus individual gem icons with their own item tooltips.
Enchants use a shared engraving icon; empty sockets use a red cross. Uncached
gems show a question mark until item metadata arrives. Gem item links come from
GetItemGem on the captured equipment link: the gem fields inside an equipment
link are enchantment IDs and must not be queried as item IDs. Clients without
GetItemGem retain occupied-socket markers with an explanation. Full item/audit
details also appear on hover. Character, Experience, and Report share the pinned character.

Comfortable adapts the window height to the available screen at load time,
down to 620 UI units, using shorter scrollable regions to preserve text size.

Two cards above the inspection tabs show equipped Tier 9 and Tier 10 totals,
matching sets, and 2pc/4pc thresholds. Active thresholds have green text and
borders. Hover either card for that tier's set breakdown. Counts use item IDs
from AzerothCore's original 3.3.5a item_template itemset data, covering all ten
classes, both T9 factions, and all upgrade ranks (1,140 item IDs). Item names
and cached tooltips are not needed. Different specialization sets are not
combined into a false 4-piece bonus. The summary describes equipped pieces,
not bank/bag contents or performance. Reports can include it via Tier sets.

## Raid achievements and statistics

Each inspection requests the selected character's raid achievements. The default
Key kills view prioritizes Lich King normal and heroic kills, ICC normal and
heroic full clears, Halion normal and heroic kills, ToGC clears, and A Tribute
to Insanity. The size switch selects 10-player or 25-player completion and dates.
Filters expose ICC wing clears, RS, normal ToC, heroic ToGC, and older raid milestones, including
Ulduar, Algalon, Yogg-Saron without keepers, and Naxxramas.

Results are character-specific snapshots cached for five minutes. **Refresh**
checks them again without refreshing gear; a full inspection
refresh also refreshes achievements. Missing or timed-out responses are shown
as unavailable, rather than confirmed unearned achievements. The summary counts
earned milestone achievements, rather than boss kills or a raid-readiness score.

Experience also shows recorded boss statistics for ICC, RS, ToC, ToGC, and
selected older raid bosses. The size switch selects 10/25-player records.
Matching boss statistics share their achievement row, showing status, count,
and earned date together. Other normal and heroic statistics have separate
labeled rows. Normal ToC and heroic ToGC have separate raid filters, boss rows,
and full-clear statistics (4044/4046 for normal, 4045/4047 for heroic).
The default Key kills overview fits without scrolling. Completion and rescue
statistics retain those labels. Statistics are captured in the same owned
comparison response as achievements and cached with that character. Unsupported,
missing, failed, and nonnumeric values remain unavailable; only an explicit zero
is shown as zero. Kill totals do not establish recent activity or player skill.

The Statistics tab shows the complete statistics tree from the same owned
comparison response, matching Blizzard's comparison Statistics tab: categories from
GetStatisticsCategoryList, entries from GetAchievementInfo(category, index), the
target's values from GetComparisonStatistic, and yours from GetStatistic. Values
are shown as the client formats them (including money). Choose a top-level
category, whose subcategories follow under headers, or search names across all
categories. The data is cached and refreshed together with Experience.

Inspector preserves an open Blizzard achievement comparison and detects other
addons changing or clearing the shared comparison. Ambiguous replies without
a GUID are rejected. Clients without the required APIs show Unavailable.

Refresh attempts to find the pinned character through the current target,
focus, group tokens, Blizzard's inspect token, or a deliberate mouseover of
that same character. If no matching token exists, the interface asks you to
target the named player. An owned reply can finish after you clear your target.

PvP equipment detection remains part of the gear audit; there is no separate
PvP analysis tab in the current interface.

## Recruitment and applicants

Recruit uses Compose and Options & templates pages. Compose puts raid, size,
difficulty, requirements, role counts, and classes together. Standard raid choices
generate explicit normal/heroic names; ToC heroic switches to ToGC. Custom names
remain editable and control their own difficulty wording. Options contains
templates, channels, timer, reserves, and message preferences. Preview and dispatch
remain visible on both pages. Fresh installations start without preselected role,
spec, or reserve requirements; saved choices remain intact.

Clicking a class toggles recruitment for any spec of that class. The separate
Specializations selector browses a class's spec buttons without changing
recruitment selections. Any-spec and specific-spec selections for the same class are
mutually exclusive. Selecting a hybrid class does not assign a role. Role
counts remain separate. Presets replace class/spec choices; existing saved spec
choices and intentionally cleared selections survive reload.

Applicants use a scrollable list with a selected applicant's message and actions
below. Hover the message for its full text. Listening and keyword preferences
are in Settings > Recruitment. Display and report options have their own pages.
Clearing the whole queue requires confirmation. Invite is the primary action;
Mark declined changes queue status, while Remove deletes the queue entry.
Recruitment text fields support Tab and Shift-Tab within their page.

Recruitment messages can be queued for Yell, a configured global channel, and
Trade where available. Chat submission is paced, and long messages are split
into queued lines. The client does not provide a delivery confirmation to
Inspector, so a successful queue operation does not prove channel acceptance.
The recurring broadcast interval is 30-3600 seconds. Stopping automatic
recruitment cancels queued recruitment messages but preserves queued reports.
Auto recruitment does not start when its configured group size is already full.
The configured global channel is used exactly; an unavailable channel is reported
without silently posting to another channel or changing the saved selection.

Reports and rejection whispers also use the paced chat queue, with each submitted
line limited to 230 bytes. A queued status is not a delivery confirmation. Group
reports require a party or raid; they never fall back to public Say. Manual report
edits survive background updates for the same character. Reset report regenerates
the text, and selecting a different character discards the previous draft.
Report gem issues include inactive metas, missing buckles, and low-tier gems.

Applicant capture is enabled by default and, by default, limited to an active
advertiser or the ten minutes after a recruitment message is queued. The queue
holds up to 50 applicants in memory and clears when the UI reloads or the game
exits. Pause listening or clear the queue from the applicant module. Whisper
formatting codes are removed from the displayed text.

Applicant realm suffixes remain intact. Roster events establish Joined/Left
states through exact name matching, rather than matching system-message text.
Invites require the correct party/raid permissions and available group capacity.
An invite request is not proof that the applicant accepted.

Class, specialization, role, and GearScore parsed from whispers are inferred
from what applicants type. Use inspection to verify equipment and achievements.
Invitations and raid group changes depend on your group permissions.

## Raid group management

Open Raid in the main menu, or use `/ins raid`, `/ins groups`, or `/ins roster`.
All eight groups and 40 player slots fit in two columns in Compact density.
Comfortable uses larger member buttons in a scrollable roster. Both show
class colors, leader/assistant markers, and offline labels.
Tooltips show full names, class, rank, online/dead state, zone, and raid role.
The roster remains viewable for ordinary members and during combat.

Select a member, then click a destination group header or empty slot to move
them. A group holds five players; moving to a full group is disabled. To exchange
two players, select the first, choose Swap, then click someone in another group.
Swap works between full groups. Clear removes the selection; Cancel swap exits
swap mode. Selecting roster members does not change the pinned inspection.

Changes use SetRaidSubgroup and SwapRaidSubgroup, as in Blizzard's original
3.3.5 raid UI. Both require raid leader/assistant permission here, and Inspector
pauses changes during combat. Each operation resolves selected player GUIDs
against the live roster again. Full exact roster names are used only for members
whose raid unit has no GUID, such as an offline member on some server forks.

Inspector submits one operation and waits for RAID_ROSTER_UPDATE to confirm
membership. It displays the server roster, never a speculative arrangement.
Further changes are disabled while a request is pending. A five-second timeout
releases the controls with a message; no changes are retried automatically.
Leaving the raid or a selected member's departure cancels the pending operation.
Unsupported APIs, incomplete rosters, and denied requests show an explanation.
The Report tab's group buttons and `/ins move` use the same checks.

Native API reference: [Blizzard_RaidUI.lua, 3.3.5](https://github.com/tekkub/wow-ui-source/blob/3.3.5/AddOns/Blizzard_RaidUI/Blizzard_RaidUI.lua).
Server acceptance, timing, and visuals still require testing in the actual client.

## Themes

Settings > Display > Appearance selects the window theme. A theme replaces the
shared colour palette before the window is built, so choosing a different
theme asks for confirmation and reloads the interface. Cancelling keeps the
current theme.

- **Default** is the original dark interface with gold accents.
- **Wrath of the Lich King** uses the Icecrown palette: void black, Frostmourne
  blue accents, and frost-grey text. It adds ice-crystal and frozen-rim
  textures, plus a glowing title bar. The title uses Cinzel Decorative with
  a blue glow. Tabs, functional headings, and body text use Arial Narrow;
  functional labels use the same casing in both themes.

Inspector checks once that the client can render the theme font. If it
cannot, the title keeps the default font rather than appearing blank. A theme
saved by a newer version and unknown to this one falls back to Default.

## Saved settings

Preferences are stored in the game's `InspectorDB` SavedVariables, including
window position, report options, advertiser configuration, and queue settings.
The applicant queue itself is not saved. The addon has no automatic updater.
