# BattleDim testing notes

[Player setup](README.md#get-started) · [Recovery](#recovery) · [Audio recovery](#audio-recovery) · [Diagnostics](#diagnostic-commands) · [Build from source](#build-from-source) · [Offline tests](#offline-tests)

## 0.9.1 · Startup profiles and reconnects · January 1, 2027

**Offline checks.** In each of two 12-process simulations, one client saved Medium / High. All 12 loaded that pair on a fresh start. We switched to Low / Low, reloaded the twelfth client and relayed its request to the other 11. It joined at Low / Low. We repeated the test at High / Effects only. Neither rejoin changed the other clients or replaced the saved pair. A fresh start still used Medium / High. Reset left the live session alone and the next fresh start used High / Low.

The lifecycle tests covered missing and malformed preferences, failed writes, unavailable IPC, interrupted startup, late replies, conflicting answers and explicit profile commands during login. They ran with both a text stub and Windower's text library. These tests simulate game events and IPC delivery. A live reconnect in FFXI still needs verification.

**How to check in game.** Save a pair you like, switch to Low during a session and reload BattleDim in just one window. Check `//bdim status` for Low / Low and `//bdim defaults` for the saved pair. Switch focus and verify that the other windows stayed on Low. At the next fresh start, check the saved pair again.

## 0.9.0 · Per-character HUD layouts · January 1, 2027

**Offline checks.** A fresh character started with the HUD hidden and no layout file. A drag saved once on release. Idle time, focus changes, zone transitions and cancelled drags left the file alone. Reloading in a smaller window kept the panel on screen without losing the preferred coordinates. Tests also covered explicit on and off, a hidden reset, early commands, stop and restart, login, malformed and mismatched layouts, and a failed write. Both simulated text and the installed Windower text library passed.

Two groups of 12 simulated clients shared a data directory within each group. In the second group, each client saved a different position. Six left the HUD visible and six hid it. After the addons reloaded, each client recovered its own position and visibility. Graphics started at High in front and Low behind.

**In-game check.** Imoq loaded BattleDim on one character, moved the visible HUD and reloaded the addon. About five seconds later the HUD reappeared in the same spot without another HUD command. The 12-client results above come from the offline tests.

## 0.8.0 · Interactive HUD · January 1, 2027

**Offline checks.** A simulated screen with the installed Windower text library and a separate text stub both passed. Tests covered profile selections, local weather, volume clicks and wheel steps, limits, Shush and restore, drag thresholds, blocked events, focus changes, zoning and hidden panels. Two groups of 12 simulated clients replayed profile changes. The second group used mouse input in the focused window and checked that opening the picker and changing sound sent no IPC messages.

**In-game check.** Imoq tested the interactive HUD in FFXI with a mouse and reported that all controls worked, including profile selection, weather, volume and Shush. This confirms the controls on one setup. If a click lands on the wrong control, please include your UI resolution, the label you clicked and what changed.

## 0.7.2 · HUD spacing and active profile · January 1, 2027

The HUD gives each row its own spacing and uses a two-pixel outer frame with one-pixel dividers in Windower UI coordinates. Foreground and Background now appear in muted text. A mint bar marks the applied profile and disappears during a switch. Drag any row to move the whole panel. The HUD still starts off.

**In-game check.** Imoq checked the panel directly below RahvinGS in a background window. The HUD showed High for Front, Low for Back and the mint marker on Back. Both volume levels read 100% and Weather read Off. This confirms the layout at one UI scale.

**Offline checks.** Tests used a simulated screen with both a text stub and the installed Windower text library. They covered dragging from each row, edge clamping, delayed first measurement, frame and marker dimensions, independent row updates, fallback and cleanup. Two groups of 12 simulated clients completed profile, audio, focus and zone changes. The second group enabled the HUD in all 12 windows.

## 0.7.1 · HUD styling · January 1, 2027

**In-game check.** Imoq confirmed the styled version in game. Screenshots showed the highlight on Front with High in the foreground and on Back with Low in the background.

The panel keeps the original four lines, font and padding. Inspired by RahvinGS's Lattice display, the frame follows the measured size of the text. A teal fill moves between Front and Back after a verified switch. It disappears while the profile is pending. The center divider ends above Weather so TEMP and Shushed can appear together.

**Offline checks.** A simulated screen with the installed Windower text library covered a delayed first measurement, odd dimensions, dragging to the edges, position reset, switching, inactive frames, zoning and cleanup. A simulated drawing error partway through setup left the standard text background visible. Two groups of 12 simulated clients passed with the HUD disabled and enabled respectively. Actual contrast, alignment and rendering cost still need in-game evaluation.

## 0.7.0 · Optional HUD · January 1, 2027

**Offline checks.** The HUD starts off. The addon loads Windower's `texts` library on the first visible panel and uses the existing profile timer. A visible panel samples the two sound levels when it opens, after local audio commands and during regular profile verification (about every two seconds in a stable window). Unchanged text stays on screen without a redraw. Hidden panels do not sample audio. The HUD issues no profile broadcasts, settings writes or recovery file changes.

The single-client test passed with both a simulated panel and the installed Windower `texts.lua` against simulated drawing primitives. Coverage includes drag bounds, reset, profile changes, menu waits, temporary weather, audio edits, Shush, an interrupted audio restore, a renderer failure, zoning and cleanup. In two groups of 12 simulated clients, the first kept the HUD off and the second enabled one panel in every window after the initial checks. Both groups exercised profile broadcasts, focus changes, local mixes, zone transitions and restoration.

**In-game check.** Imoq confirmed that the panel showed SWITCHING during a window switch and BACKGROUND after the switch. The initial screenshot showed all four rows below the status icons. These observations do not measure rendering cost.

## 0.6.1 · Shush and chat notices · January 1, 2027

**Offline checks.** A simulated client restored a temporary 35% music / 50% effects mix after Shush, then recovered the original 61% / 87% with audio reset. Tests cover an already silent channel, two silent channels, menu edits, a failed second write, retrying an incomplete restore, zoning, stop, unload and recovery after interruption. In two rounds of 12 concurrent processes, each worker muted its own mix and recovered it after focus and profile switches. The Lua tests also check local chat mode 1, inline colors and the color reset. They cannot verify actual log placement or audible output.

**In-game check on one Windower 4 client.** Imoq confirmed the sound changes and the colored notices in Window 2. The log shows music and effects going from 100% to 0% and returning to 100% twelve seconds later. Both audio recovery files were clean. We shortened the notices after this check. Offline tests verify the final wording and confirm that hexadecimal masks stay in the logs.

## 0.6.0 · Music and sound effects · January 1, 2027

**In-game check on one Windower 4 client.** Both channels started at 100%. Imoq confirmed that the audible changes worked during play. The game reported music at 0% and then 100%, and sound effects at 25%. We switched away and back while effects were at 25%, then used `//bdim audio reset`. Both channels read back at 100% and both audio journals were clean. High in front and Low in the background continued to switch during this test. We tested audio restoration on zone changes and simultaneous use across multiple clients in simulations only.

**Offline checks.** Tests passed for all 20,402 combinations of starting and target levels across the two channels, volume and focus conflicts, original levels including zero, mute and unmute, menu edits, shutdown and interrupted recovery. Two 12-process runs simulated different levels per client through focus, profile and zone changes. The 050 graphics journal stays unchanged. The audio commands use Gameplay sound entries 9 and 10 from [Config by atom0s](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L31-L32).

## 0.5.0 · Weather Effects · January 1, 2027

All 12 Windower clients started 0.5.0. We tested the [weather shortcut](README.md#weather-effects) in one foreground client during a snowstorm in Beaucedine Glacier. We turned Weather Effects off and back on twice without changing zones. The snow cleared and returned in place. Each of the four requests had a matching readback in the same logged second. The battle filter mask and the other six visual settings stayed the same throughout.

The [screenshots](docs/weather.jpg) show the first switch from On to Off, 12 seconds between captures. Both use the same crop, with the game interface outside the frame. The interval between screenshots is not a latency measurement. With the shortcut back on the High default, switching away, returning and switching away again produced weather values of 0, 1 and 0 under High / Low. This was a visibility test. We did not measure CPU or GPU savings.

Offline tests covered both original weather values, local toggles, focus and zone resets, profile reselection, isolation between clients, journal upgrades and restoration. Two rounds of 12 concurrent test processes exercised the profiles with simulated game state.

## 0.4.3 · Start on load · January 1, 2027

A fresh install now follows the same startup path as a client that previously opted in. After loading in game or receiving a login event, BattleDim checks that the character and zone are stable before saving the original settings. A zone change alone cannot restart a paused session.

Offline tests passed for a clean installation, login and reload, profile selections during startup, cancellation, old startup preferences, recovery and restoration on unload. A legacy activation command has no effect, including after a manual stop. Two rounds of 12 concurrent processes loaded the 0.4.3 DLL and simulated game state and profile delivery. The field results below are from earlier versions.

To check in game, load BattleDim on a logged-in character and look for **Ready!**. Switch windows and check `//bdim status` in each. Unload normally and compare the character's settings with their original values. On a later login, verify that the single load line in `init.txt` starts switching.

## 0.4.2 · Experimental background profiles · January 1, 2027

### Apollyon SW3

We tried three profiles in sequence on the same floor of Limbus with **12 Windower 4 clients**. The same client led all three tests. We verified the active settings in all 12 BattleDim logs. XIris 1.0.21 (diagnostic build for [#393](https://github.com/KraturLabs/XIris/issues/393)) kept the same background limits throughout, up to 15 game updates and one rendered frame per second.

| Measurement | A · High / High | B · High / Low | C · Low / Low |
| --- | ---: | ---: | ---: |
| Duration | 5m 25s | 5m | 5m |
| CPU, entire system | 97.35% | 96.51% | 96.44% |
| CPU, all 12 game processes | 66.34% | 65.04% | 63.79% |
| CPU, 11 background processes | 57.83% | 56.53% | 55.13% |
| Game updates/s per background client | 9.71 | 10.75 | 10.66 |
| Frames of 250 ms or longer per background client per minute | 34.17 | 23.93 | 29.24 |
| Estimated FPS while the lead client had focus | 14.64 | 13.81 | 19.12 |
| GPU usage, entire system | 37.3% | 34.3% | 35.7% |

The first profile in each column is the foreground choice. The second is the background choice. **All 11 background clients updated faster in B than in A.** Their mean update rate rose 10.8% and they logged 30% fewer long frames per minute. Their combined CPU use dropped 1.30 percentage points. Imoq found movement difficult in A. B felt playable even though the foreground FPS average dipped. C felt smoothest with battle effects filtered.

We ran one pass per profile pair with BattleDim active throughout. Combat varied considerably. The median client recorded 174, 104 and 100 enemy actions per minute, respectively. During the first complete 30-second CPU sample in A and B, enemy activity was closer (176.5 vs. 166 actions). Background CPU use was 57.13% vs. 57.03% and the clients averaged 8.23 vs. 9.77 updates/s. These observations cover the whole profile, including shadows, models, clipping, footsteps, animation rate and auras. They cannot isolate the effect filters or establish a repeatable CPU saving.

CPU percentages use the entire machine as the denominator. We averaged 10, 9 and 9 complete intervals of about 30 seconds. We estimated update rates from XIris frame counters, interpolating at interval boundaries and excluding brief focus losses from foreground FPS. Background clients still drew about one frame per second. The rates measure game updates, not input or network latency.

### Coverage and checks

Offline testing covered both focus states, all 262,144 initial Effects masks, the six visual settings, exact recovery, ordinary and pending startup, and two simulated groups of 12 clients. Each client took turns sending the four background choices. The test host loads the x86 DLL using LuaCore. Game interaction and IPC delivery are simulated in these tests. The SW3 comparison above covered High and Low. The independent `bg medium` and `bg effects` options still need in-game testing.

With automatic mode active in every client, check a normal High foreground and Low background. Select `//bdim bg high` from the active window. Verify the other windows reach High without a focus change. Switch windows and check both roles. Repeat with `bg medium`, then `bg effects`. With `bg effects`, expect the High effects mask and all six Low visual values. Switch back with `//bdim bg low`. To check the emergency shortcut, select `bg high`, use `//bdim low` and verify both sides are Low. Return to `//bdim high` for normal play.

For a comparison, keep High in front throughout. Compare `bg low` against `bg effects` to isolate battle filters or against `bg high` to include all visual options. Confirm the actual target in each log. Start each sample after the transition, use equal combat windows and exclude zoning and idle time. Encounter density, focus changes, model loading, prior activity and other software can all affect results. Keep the order and event markers, and reverse the order on a repeat when feasible.

Recovery uses the same 041 format. It stores the original settings independently of active profiles. Check the original values after stopping or unloading.

## 0.4.1 · December 30, 2026

### In-game results

We loaded 0.4.1 on 12 Windower clients. Two clients sent four profile changes in the order Medium, High, Medium, High. All 12 logs recorded the same sequence. Each of the four changes reached all 11 other clients, for 44 remote receipts with no duplicates. No blocked switches or recovery warnings appeared during this test.

With Carbuncle already summoned, we kept the same window in front and switched from High to Medium and back to High. **The halo disappeared and returned without zoning or summoning again.** The client reported `blur=1 → 0 → 1`. Its Effects mask changed from `0x20000` to `0x3DC00` and back, preserving the original Screen shaking preference. Sending that window to the background then produced `blur=0` and `0x3FFFE`.

This confirms the visual change for Carbuncle on the tested setup. We still need observations with other avatars and Trusts, a combat check of the six Medium filters and matched performance runs. No CPU or GPU savings are claimed.

### Visual checks

Watch a single avatar from a fixed position in the active window. With automatic mode running, switch from high to medium and back to high, waiting several seconds at each step. Check the halo at the edge of the avatar. Compare the result with `blur` in the foreground log. If the halo stays unchanged, try summoning the same avatar again in each profile. Record whether the first difference appears on a fresh summon, after zoning or never. A value read back from the game confirms the preference only. A zone transition restores the original settings before applying the profile again.

For a separate effects check, watch the same party member cast a single-target spell on you and on a third party member. In medium, the first target should show the final effect, while the second should be filtered. Repeat in high as a control. Check the original mask and all six original visual values after stopping. No combat performance gain is assumed.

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

| Log field | FFXI setting | High | Medium | Low or default background |
| --- | --- | ---: | ---: | ---: |
| shadow | Shadows | 2 (High) | 0 (Normal) | 1 (Off) |
| models | Character Models Displayed | 50 | 38 | 25 |
| clip | Clipping Plane | 25 | 13 | 0 |
| steps | Footstep Effects | 0 (On) | 0 (On) | 1 (Off) |
| motion | Animation Frame Rate | 3 | 3 | 0 |
| blur | Avatar and Trust auras (0.4.1) | 1 | 0 | 0 |
| weather | Weather Effects (0.5.0) | 1 | 0 | 0 |

Normal shadows use 0. We compared native ranges, saved settings and menu captures to infer the shadow mapping. The motion values are FFXI slider positions. They do not specify an FPS cap.

The 050 recovery record appends the original Weather Effects value to the 041 record. The 041 record added blur to the 030 record, which held the Effects mask, the visible and filtered targets and the first five visual settings. Upgrades keep saved preferences and read any missing settings from the client. Only 041 and 050 recognize a Medium mask derived from the original Screen shaking bit as a temporary target.

Each client tracks its own last confirmed values during a switch. A focus change midway can leave a partial profile until the next eligible update. For a conflict, follow the [recovery instructions](#recovery). Keep the version that created the journal available until recovery succeeds. A verified 021 journal from 0.2.1 through 0.2.3 can resume with its original Effects mask and the current visual settings.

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

The sessions differed in system load, combat and focus changes. Some characters normally hide effects even in front. Showing effects can add work in their foreground windows. One client also had repeated focus changes without a verified background transition. The 0.2.1 log could group several waits into a single message. These two runs are **field observations**, with too many differences to isolate the cost of filtering.

## Recovery

The DLL runs inside the game. A crash or a settings save while a profile is active can leave temporary values in place. Before the first change, BattleDim records the character's original settings in a local recovery journal. A `pending` entry on disk is normal during automatic switching. A **PENDING** warning in chat means recovery needs attention.

1. Keep `data\` intact. Bring the same character to the foreground, wait for zoning to finish and close the settings menus. Check `//bdim status`. If switching is still active, run `//bdim stop` first.
2. For a pending journal, use `//bdim restore`. Verify **Config → Effects, Misc. and Misc. 2** including Weather Effects, plus the original aura setting. Stop and normal unload both attempt to restore each character's own preferences.
3. If another edit prevents restoration, use your saved preferences or the original values in the [local log](#local-diagnostics). *Original On rows* counts from 1 (*All effects during battle*) through 18 (*Screen shaking*). Enable only the listed rows, close the menu and retry restoration.
4. **BLOCKED** can mean a missing or mismatched DLL, an unreadable journal or an unsupported FFXI build. Make sure the Lua and DLL came from the same package. Keep the build checks in place. Resolve recovery with the current version before downgrading.

### Audio recovery

Shush keeps the pre-mute mix in memory for this session. If a restore is interrupted, return to the same window, close settings and run `//bdim unmute` again. A successful channel stays restored. To discard the temporary mix and return to the original levels, use `//bdim audio reset`. After a crash only the original levels are available for recovery.

Each channel you adjust uses its own private recovery file ending in `.music.txt` or `.effects.txt`. **AUDIO PENDING** does not block graphics. With the same character in front and the menus closed, check `//bdim audio` and the original levels before using `//bdim audio reset`. An interrupted session never raises a volume automatically on login. If the live level differs from the saved target, recovery preserves that change. If a record is invalid, inspect the private log and the game's Config → Gameplay menu before taking further action.

## Diagnostic commands

These commands operate on the current client. You can play without using them.

| Command | When to use it |
| --- | --- |
| `//bdim` or `//bdim status` | Check the local state. In automatic mode, compare the profile and settings with the last log entry. |
| `//bdim restore` | Recover interrupted graphics settings. Follow [Recovery](#recovery) first. |
| `//bdim audio` · `//bdim audio reset` | Check or restore sound levels in the current window. See [audio recovery](#audio-recovery). |
| `//bdim shush` · `//bdim unmute` | Toggle silence or restore the saved mix in this window only. |
| `//bdim menus` | Log changes in menu classes and menu/chat flags for up to 30 seconds. Repeat to stop. Chat text stays private. |
| `//bdim focus` | While idle, observe one focus cycle without changing settings. |
| `//bdim test` | While idle, filter only battle effects for one background cycle and restore them on return. |

Audio commands use only the current client. The profile commands use Windower IPC. A local profile command can start an idle sender. Remote profile messages affect automatic clients, including those waiting for automatic startup. They leave idle and diagnostic clients alone. A failed broadcast still lets the sender switch locally. A normal logout ends the session. A zone change restores the original settings on departure and resumes switching after arrival when possible.

### Startup synchronization

During the normal login delay, the new client asks once for the active profiles and waits until the next stable sample, about one second later. A zone or identity change invalidates that request. Active automatic clients reply with a request identifier and both profile names. Replies carry no character details, layout, audio or weather override. They never trigger another broadcast.

If replies disagree, the most frequently reported pair wins. Ties favor Low, Medium, then High in front, followed by Low, Effects only, Medium, then High in back. A profile command received during startup overrides the side it changed. The emergency Low command sets both sides. Late and unrelated replies are ignored.

The startup log records `profiles=peer`, `saved`, `factory` or `fallback`. A `+command` suffix indicates a profile selection during startup. A missing preference file uses High / Low. A malformed or unreadable file also falls back to High / Low and stays untouched until an explicit save or reset.

## Local diagnostics

Local diagnostic logging is enabled by default. BattleDim appends events to `data/<server>-<id>-<name>.log`. The corresponding `.txt` file is a recovery journal. Both stay local to the addon. The addon has no upload feature. If the folder is synced by another application, that application's settings still apply.

- Log lines use local wall time to the second. Startup, manual status checks, mode changes, waits, zone transitions, verified masks, restoration and error paths help reconstruct what happened. An unchanged target can be verified without a write. Idle polls do not continuously write samples.
- The **Ready!** chat notice shows the profile names. Its private `AUTO READY` log entry keeps the original, foreground and background Effects masks. In logs, `level` is the foreground profile and `bg` is the background profile.
- `FOREGROUND verified` and `BACKGROUND verified` record the effective and original masks. Bit 0 is **All effects during battle**, bits 1–16 are category filters and bit 17 is **Screen shaking**. High uses `0x00000` or `0x20000`. Starting with 0.4.1, medium uses `0x1DC00` or `0x3DC00` to filter the six combinations of party or non-party players acting on monsters, party members or non-party players other than you. In Low, including the default background, the mask is `0x1FFFE` or `0x3FFFE`.
- `AUDIO` records local volume queries, original levels, verified changes and restoration. A readback confirms the setting. Listening confirms the audible result.
- `WEATHER requested` records a local shortcut. Look for `weather=1` (On) or `weather=0` (Off) in the next foreground verification. `weatherOverride` marks a temporary choice that differs from the active profile.
- `PROFILE requested` includes the foreground level, background choice, origin and command scope. Check the values on the affected side after a switch. A change to the opposite side or a repeated request can leave all current settings unchanged.
- `WAIT` means a requested change was deferred. Use the next verification to establish which mask was actually applied. A wait alone cannot establish why another client slowed down.
- `RESTORED` records a verified return to the snapshot. Check any `PENDING` or `BLOCKED` message before starting again. [Recovery instructions](#recovery) cover interrupted sessions.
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

## Build from source

The native module supports the FFXI client build checked in [config146.hpp](src/config146.hpp). You'll need 64-bit Windows, PowerShell 5.1 or later, Visual Studio 2022 Build Tools in the default location, MSVC x86/x64 C++ tools and a Windows 10 SDK.

From the repository root, adjust the Windower path and run

```powershell
.\Build.ps1 -Windower 'C:\Windower4' -OutDir "$env:TEMP\BattleDim-build"
```

The build runs [offline tests](#offline-tests) using your `plugins\LuaCore.dll`. Omit `-Windower` to build and run only the native tests. The script does not install anything.

For a manual install, copy `BattleDim.lua` to `Windower4\addons\BattleDim\` and `_battledim060.dll` from the build output to `Windower4\addons\BattleDim\libs\`. Create a writable `data\` directory next to `libs\`. Keep the entire existing data directory on upgrades. Follow the [player instructions](README.md#get-started) to load the addon.

## Offline tests

[Build instructions](#build-from-source) cover the prerequisites. The build uses a separate output folder.

- Native tests cover every one of the 262,144 possible 18-bit masks, focus and value conflicts, readback, and synthetic client layouts. Visual tests cover every original value of the seven options, incorrect keys and metadata, focus races, failed setters and exact restoration.
- With a local Windower installation, a 32-bit host loads the built module through LuaCore and checks its exports and input validation. A simulated client then exercises the addon, including session ownership, interrupted writes, old and current journals, partial transitions, chat input, menu holds, zone changes, manual edits, stop and unload.
- Two rounds of 12 concurrent processes share an isolated test directory using synthetic identities and different starting masks and visual settings. The two sets include matching targets, intermediate values and a 51-model original. Each loads the real DLL, then exercises game-dependent operations against a test double.

The offline tests never start FFXI. They cannot validate a new client layout, guarantee recovery after a crash or measure performance in combat.
