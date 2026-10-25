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

## Raid achievements

Each inspection requests the selected character's raid achievements. The default
Critical view prioritizes Lich King normal and heroic kills, ICC normal and
heroic full clears, Halion normal and heroic kills, ToGC clears, and A Tribute
to Insanity. Separate columns show 10-player and 25-player completion and dates.
Filters expose ICC wing clears, RS/ToC, and older raid milestones, including
Ulduar, Algalon, Yogg-Saron without keepers, and Naxxramas.

Results are character-specific snapshots cached for five minutes. **Refresh
achievements** checks them again without refreshing gear; a full inspection
refresh also refreshes achievements. Missing or timed-out responses are shown
as unavailable, rather than confirmed unearned achievements. The summary counts
earned milestone achievements, rather than boss kills or a raid-readiness score.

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

Recruitment messages can be queued for Yell, a configured global channel, and
Trade where available. Chat submission is paced, and long messages are split
into queued lines. The client does not provide a delivery confirmation to
Inspector, so a successful queue operation does not prove channel acceptance.
The recurring broadcast interval is at least 30 seconds.

Applicant capture is enabled by default and, by default, limited to an active
advertiser or the ten minutes after a recruitment message is queued. The queue
holds up to 50 applicants in memory and clears when the UI reloads or the game
exits. Pause listening or clear the queue from the applicant module. Whisper
formatting codes are removed from the displayed text.

Class, specialization, role, and GearScore parsed from whispers are inferred
from what applicants type. Use inspection to verify equipment and achievements.
Invitations and raid group changes depend on your group permissions.

## Saved settings

Preferences are stored in the game's `InspectorDB` SavedVariables, including
window position, report options, advertiser configuration, and queue settings.
The applicant queue itself is not saved. The addon has no automatic updater.
