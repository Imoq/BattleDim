# BattleDim testing notes

## Field update · December 30, 2026

We used 0.2.2 during two Odyssey runs with six participants at a time and 12 clients open. One background client later waited with an unsent command in the input line. No Effects editor was open. This prompted the change in 0.2.3.

We loaded 0.2.3 on 12 clients in town. In a focused check, a draft left in chat allowed switching in both directions. Opening Config → Effects deferred a background change until focus returned. The next background transition verified after closing the editor. These checks cover the menu change. We have no controlled performance comparison for this version.

## First day of testing · December 29, 2026

**The visual behavior worked in our first field trial. We have yet to establish a resource saving.**

We developed the prototype and ran the first tests on the same day. Early builds used a controlled spell test with one caster and one target in town. With the target window behind the caster and rendering up to 15 frames per second, the final Cure IV effect was visible in two casts before filtering, absent in the observed frames for four casts while filtered, and visible in two casts after restoration. This was a visual check. At one background frame per second, a short animation can fall entirely between frames.

We then used **0.2.1** with Windower 4 on Windows, XIris 1.0.21, a foreground limit of 60 and background limits of 15 game updates and one rendered frame per second. We had **12 clients open, six in Sortie**. The other six stayed outside the event. During Aminon we switched among five of the six event windows and could see effects in front.

| Observation | Previous Sortie without BattleDim | First Sortie with 0.2.1 |
| --- | ---: | ---: |
| Estimated foreground engine FPS, entry through Aminon | 55.1 | 51.7 |
| Estimated foreground engine FPS during Aminon | 51.0 | 50.8 |
| Average CPU of six participating clients, share of machine | 20.8% | 21.6% |
| Average CPU of those clients during Aminon | 26.8% | 23.9% |
| Average CPU across the whole system | 53.1% | 64.2% |
| Average GPU utilization | 37.8% | 36.9% |

The foreground estimates use XIris frame counters weighted by focused time. They measure game updates and cannot establish display frame pacing. CPU and GPU came from separate system sampling at roughly 30-second intervals. BattleDim itself does not collect these metrics.

In the second run, XIris recorded 26 foreground intervals during Aminon and zero long-frame warnings in the active window during that fight. Over the full run we counted 237 long frames across the six clients, including 236 in the background, versus 15 the previous day. Events on multiple clients may overlap. Neither zero warnings during one fight nor a lower CPU average for that fight proves an improvement.

The sessions differed in system load, combat and focus changes. Some characters normally hide effects even in front. Enabling auto can add work in their foreground windows. One client also had repeated focus changes without a verified background transition. The 0.2.1 log could group several waits into a single message. These two runs are **field observations**, with too many differences to isolate the cost of filtering.

## Local diagnostics

Debug logging is enabled during the proof of concept. BattleDim appends events to `data/<server>-<id>-<name>.log`. The corresponding `.txt` file is a recovery journal. Both stay local to the addon. The addon has no upload feature. If the folder is synced by another application, that application's settings still apply.

- Log lines use local wall time to the second. Startup, manual status checks, mode changes, waits, zone transitions, verified masks, restoration and error paths help reconstruct what happened. An unchanged target can be verified without a write. Idle polls do not continuously write samples.
- `FOREGROUND verified` and `BACKGROUND verified` record the effective and original masks. Bit 0 is **All effects during battle**, bits 1–16 are category filters and bit 17 is **Screen shaking**. A foreground mask is `0x00000` or `0x20000`. A background mask is `0x1FFFE` or `0x3FFFE`.
- `WAIT` means a requested change was deferred. Use the next verification to establish which mask was actually applied. A wait alone cannot establish why another client slowed down.
- `RESTORED` records a verified return to the snapshot. Check any `PENDING` or `BLOCKED` message before starting again. [Recovery instructions](README.md#recovery) cover interrupted sessions.
- `G2 S1 I1 P2` describes the matched configuration layout. These are counts of native lookup matches, unrelated to the number of effects, frames or live writes.

### Reading a wait

In 0.2.3, look for 'effects', 'menu-unknown' or 'zone-or-login'. Ordinary chat and recognized unrelated menus no longer cause a wait. Use //bdim menus to log changes in menu state without collecting text. The older example below explains how to interpret 0.2.2 logs.

### Historical example from 0.2.2

The log pairs each observed wait with its end. This synthetic example shows a window that came back to the foreground while a menu was still open.

```text
WAIT target=BACKGROUND reason=menu
WAIT_END target=BACKGROUND reason=menu elapsed_ms=2750 outcome=focus-returned
```

Reasons distinguish menu, chat, both, unavailable input state (`unknown`) and zone or login state. They describe what Windower reported. They cannot identify a specific menu. A changed reason starts a new interval. Returning to the previous focus, stopping or leaving a zone closes the current interval. A crash may leave it open. Elapsed milliseconds run from the first blocked poll to the end observation. A `cleared` wait means the condition cleared. Look for a separate verified mask before treating the window as filtered. Logging runs on the existing checks without adding a per-frame poll.

**Keep raw logs and recovery journals private.** File names include world, character ID and character name. The startup line also includes the character name. Logs append across sessions. When reporting an issue, copy only relevant lines, replace names with consistent aliases, omit paths and IDs, and describe the client build, focus sequence, menu/chat state and any zoning. Never upload your journal. Preserve it during upgrades.

## What we will measure next

Over the next few days we will repeat tests and adjust the prototype as needed. To isolate filtering, use matching foreground settings, scene, client count, frame limits and background workload. Compare a baseline with effects visible against background filtering, alternating the order across repeats. Match the focus sequence and track open menus. Verify the applied masks before counting time as filtered.

Compare per-client CPU, game update rates, long frames, GPU load and responsiveness. Report system activity separately. Keep missed transitions and restoration failures visible in the results. If the savings are repeatable and meaningful, we plan to explore an optional XIris implementation with separate validation on Windower and Ashita. The current addon forces foreground visibility. A future XIris option would need to honor the player's preferences and leave saved settings untouched.

## Offline tests

[Build instructions](README.md#build-and-install) cover the prerequisites. The build uses a separate output folder.

- Native tests cover every one of the 262,144 possible 18-bit masks, focus and value conflicts, readback, and synthetic client layouts.
- With a local Windower installation, a 32-bit host loads the built module through LuaCore and checks its exports and input validation. A simulated client then exercises the addon, including session ownership, interrupted writes, old journals, zone changes, manual edits, stop and unload.
- Two rounds of 12 concurrent processes share an isolated test directory using synthetic identities and different starting masks. Each loads the real DLL, then exercises game-dependent operations against a test double.

The offline tests never start FFXI. They cannot validate a new client layout, guarantee recovery after a crash or measure performance in combat.
