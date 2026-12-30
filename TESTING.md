# BattleDim testing notes

## 0.4.0 · December 30, 2026

### In-game profile switching

We tried the three profiles with **12 Windower clients** running BattleDim in automatic mode. Each client started in high with the same original settings that 0.3.0 had just restored on unload.

We ran `//bdim medium`, `//bdim low` and `//bdim high` twice in that order. Two clients issued the six commands. We used Alt+Tab to bring four different clients to the foreground during the test.

| Check | Observed |
| --- | --- |
| Clients recording all six requests in order | 12 of 12 |
| Remote receipts across the other 11 windows per command | 66 of 66, no duplicates |
| Foreground checks matching the selected profile | 12 of 12 |
| Background checks matching the minimum settings | 17 of 17 |

During the second sequence we selected medium in one window and switched to another. The new foreground client reported normal shadows, 38 models, clipping at 13 and visible battle effects. We selected low there. The next two windows kept the minimum settings when brought forward, with no redundant writes. Selecting high brought the full foreground settings back.

The checks compare the Effects mask and all five visual settings with the expected values. A receipt alone does not confirm a settings change. A client that stays in the background can accept a profile without changing anything until it gains focus. No waits, blocked changes or pending recovery warnings appeared during this check.

This test covered profile delivery and focus switching. It did not measure performance differences between profiles or test stopping 0.4.0 in game.

### Offline coverage

The two twelve-process tests simulate Windower IPC delivery. Each client takes a turn originating all three profiles. They check foreground changes with and without a focus switch, background minimums, duplicate and malformed messages, and restoration from different profiles. The mock does not send real messages. The lifecycle tests also cover changing profiles during a menu hold and a zone transition, interrupted medium recovery, and local switching when IPC fails.

### Repeating the check

Use two or more automatic clients in a stable zone. Note their original settings. From one client choose medium, move to another and check its status. Choose low there, return to the first and check again. Choose high from any active client. Verify that each character restores its own originals on stop or unload. Keep other graphics settings unchanged for performance comparisons.

## 0.3.0 · December 30, 2026

We ran BattleDim on **12 Windower clients** in town and during Domain Invasion in Escha – Zi'Tah. We switched between two game windows during the fight and briefly left all 12 in the background. The transition logs matched the requested profiles. On departure, all 12 clients verified their original settings. After the warp, all 12 verified the background profile.

These checks tell us which settings FFXI reported. They cannot tell us whether every effect appeared, how many models were on screen, or how much work the game avoided. The fight still felt slower with the crowd attacking. We changed XIris picture settings during the event and have no matching run with BattleDim disabled. **The performance impact is still unknown.**

## Interpreting the visual settings

`//bdim status` shows named shadow and footstep settings. Logs keep the native values.

| Log field | FFXI setting | High | Medium | Low or background |
| --- | --- | ---: | ---: | ---: |
| shadow | Shadows | 2 (High) | 0 (Normal) | 1 (Off) |
| models | Character Models Displayed | 50 | 38 | 25 |
| clip | Clipping Plane | 25 | 13 | 0 |
| steps | Footstep Effects | 0 (On) | 0 (On) | 1 (Off) |
| motion | Animation Frame Rate | 3 | 3 | 0 |

Normal shadows use 0. We compared native ranges, saved settings and menu captures to infer the shadow mapping. The motion values are FFXI slider positions. They do not specify an FPS cap.

The 030 recovery line stores the original Effects mask, its two derived targets and the five originals in the order above. Each client tracks its own last confirmed values during a switch. A focus change midway can leave a partial profile until the next eligible update. For a conflict, follow the [recovery instructions](README.md#recovery). Keep the version that created the journal available until recovery succeeds. A verified 021 journal from 0.2.1 through 0.2.3 can resume with its original Effects mask and the current visual settings.

## Earlier versions

### 0.2.2 and 0.2.3 · December 30, 2026

We used 0.2.2 during two Odyssey runs with six participants at a time and 12 clients open. One background client later waited with an unsent command in the input line. No Effects editor was open. This prompted the change in 0.2.3.

We loaded 0.2.3 on 12 clients in town. In a focused check, a draft left in chat allowed switching in both directions. Opening Config → Effects deferred a background change until focus returned. The next background transition verified after closing the editor. These checks cover the menu change. We have no controlled performance comparison for this version.

### 0.2.1 and early prototypes · December 29, 2026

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

Local diagnostic logging is enabled by default. BattleDim appends events to `data/<server>-<id>-<name>.log`. The corresponding `.txt` file is a recovery journal. Both stay local to the addon. The addon has no upload feature. If the folder is synced by another application, that application's settings still apply.

- Log lines use local wall time to the second. Startup, manual status checks, mode changes, waits, zone transitions, verified masks, restoration and error paths help reconstruct what happened. An unchanged target can be verified without a write. Idle polls do not continuously write samples.
- `FOREGROUND verified` and `BACKGROUND verified` record the effective and original masks. Bit 0 is **All effects during battle**, bits 1–16 are category filters and bit 17 is **Screen shaking**. In high and medium the foreground mask is `0x00000` or `0x20000`. In low and all background windows the mask is `0x1FFFE` or `0x3FFFE`.
- `PROFILE requested` records the level and its origin. A background client stays at minimum, so a new request may require no writes. Check `level=` and the actual settings on the next foreground verification.
- `WAIT` means a requested change was deferred. Use the next verification to establish which mask was actually applied. A wait alone cannot establish why another client slowed down.
- `RESTORED` records a verified return to the snapshot. Check any `PENDING` or `BLOCKED` message before starting again. [Recovery instructions](README.md#recovery) cover interrupted sessions.
- `G2 S1 I1 P2` describes the matched configuration layout. These are counts of native lookup matches, unrelated to the number of effects, frames or live writes.

### Reading a wait

`effects`, `misc` and `misc2` identify the three settings editors. `menu-unknown` indicates an open menu that could not be classified. `zone-or-login` means the character is in transition. A chat draft or a recognized ordinary menu alone does not block the change. Use `//bdim menus` to observe menu state for 30 seconds without recording chat text.

For example, a player might return to the window while the Effects editor is still open.

```text
WAIT target=BACKGROUND reason=effects
WAIT_END target=BACKGROUND reason=effects elapsed_ms=2750 outcome=focus-returned
```

Elapsed time runs from the first blocked check to the end observation. A changed reason starts a new interval. Returning to the previous focus, stopping or leaving a zone closes the current interval. A crash may leave it open. After a `cleared` wait, look for a separate verification before treating the window as filtered.

**Keep raw logs and recovery journals private.** File names include world, character ID and character name. The startup line also includes the character name. Logs append across sessions. When reporting an issue, copy only relevant lines, replace names with consistent aliases, omit paths and IDs, and describe the client build, focus sequence, menu/chat state and any zoning. Never upload your journal. Preserve it during upgrades.

## Measuring performance

For a useful comparison, keep the scene, client count, foreground settings, frame limits, renderer and other workload as similar as possible. Alternate the order across repeats. Match the focus sequence and track open menus. Verify each client's actual settings before counting time under a profile.

Compare per-client CPU, game update rates, long frames, GPU utilization and responsiveness. Report system activity separately. Include missed transitions and restoration failures. See [XIris issue #395](https://github.com/KraturLabs/XIris/issues/395) for the related discussion.

## Offline tests

[Build instructions](README.md#build-and-install) cover the prerequisites. The build uses a separate output folder.

- Native tests cover every one of the 262,144 possible 18-bit masks, focus and value conflicts, readback, and synthetic client layouts. Visual tests cover every original value of the five options, incorrect keys and metadata, focus races, failed setters and exact restoration.
- With a local Windower installation, a 32-bit host loads the built module through LuaCore and checks its exports and input validation. A simulated client then exercises the addon, including session ownership, interrupted writes, old and current journals, partial transitions, chat input, menu holds, zone changes, manual edits, stop and unload.
- Two rounds of 12 concurrent processes share an isolated test directory using synthetic identities and different starting masks and visual settings. The two sets include matching targets, intermediate values and a 51-model original. Each loads the real DLL, then exercises game-dependent operations against a test double.

The offline tests never start FFXI. They cannot validate a new client layout, guarantee recovery after a crash or measure performance in combat.
