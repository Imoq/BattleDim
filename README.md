# BattleDim

BattleDim is a Windower 4 addon built for **multiboxing in Final Fantasy XI**. Enjoy full battle effects and detailed shadows in the window you're playing. By default, BattleDim filters out battle effects, turns off shadows and lowers the character display limit in your other windows.

When you switch windows, your foreground profile follows you. If you keep several clients visible side by side or on a second monitor, you can also [choose what stays visible in the background](#choose-a-background-profile).

**Playing solo?** BattleDim works with a single client, too. Drop to Medium or Low during a busy fight and switch back to High with one command.

**[Download BattleDim 0.9.1 for Windower 4](https://github.com/Imoq/BattleDim/raw/refs/heads/downloads/BattleDim-0.9.1.zip)** · [SHA-256](https://github.com/Imoq/BattleDim/raw/refs/heads/downloads/BattleDim-0.9.1.zip.sha256) · [Interactive HUD](#optional-hud) · [12-client field test](TESTING.md#apollyon-sw3)

**New in 0.9.1** — Reconnecting mid-fight? A returning client can pick up the group's current graphics profiles without changing anyone else's view. You can also [save your preferred profiles for a fresh start](#startup-profiles-and-reconnects).

Windows · Windower 4 (x86) · Works with or without XIris

The ZIP includes the matching Lua addon and DLL. GitHub's source archives require a [build](TESTING.md#build-from-source).

![BattleDim profiles in Western Altepa Desert. High shows detailed shadows and a bright glow around Carbuncle. Medium keeps normal shadows without the extra glow. Low turns both off.](docs/profiles.png)

*Compare Carbuncle's glow and the shadows underfoot. All three shots use XIris and HD textures.*

## Get started

1. [Upgrading?](#upgrading) Back up the previous version first. Extract the `BattleDim` folder from the ZIP into `Windower4\addons\`. Check that `BattleDim\BattleDim.lua` and `BattleDim\libs\_battledim060.dll` are both present.
2. Add this one line to `Windower4\scripts\init.txt` to start BattleDim every time you play.

   ```text
   lua load BattleDim
   ```

Already in game? Type `//lua load BattleDim` in the window you want to use, or [load it on several clients](#multiple-clients). **Loading is all it takes.** About five seconds after the character and zone are stable, you'll see the selected profiles in chat. With the defaults, the message reads

> [BattleDim 0.9.1] Ready! Foreground: High | Background: Low

**To turn it off**, run `//lua unload BattleDim`. On normal unload, BattleDim restores that character's original settings. Remove the load line from `init.txt` if you only want to use BattleDim on demand.

## Optional HUD

Type `//bdim hud` to show or hide the panel for **this character only**. It starts **off** for each new character. Use `//bdim hud on` or `//bdim hud off` to choose explicitly.

![BattleDim in the foreground. Front High is highlighted, Back is Low, Music is at 100%, SFX at 55% and Weather is On. The Shush button is at the bottom right.](docs/hud.png)

*In this example, the mint bar shows that High is active. Switch windows and the character left behind drops to Low. Click Shush to silence just this window, then Unmute to return to 100% music and 55% sound effects.*

Drag any row and release it where you want the panel to stay. BattleDim saves the position when you release the mouse button. The next time you log in or reload the addon, the panel returns to that spot. If you hid it, it stays hidden until you show it again. Stopping BattleDim temporarily hides the panel and keeps your preference.

**Upgrading from 0.8.0?** Show and position the HUD once after upgrading. Earlier versions kept the position in memory only. If you added a separate `bdim hud` line to a startup script, remove it to avoid toggling your saved choice at every login. Keep `lua load BattleDim`.

When the header says **Foreground**, use the left mouse button or wheel. The mint bar marks the active profile. **Switching** or **Waiting** means a change is pending.

| Control | What to do | Applies to |
|---|---|---|
| **Front / Back** | Click the side to edit, then choose High, Medium or Low in the same row. Back also offers Effects for battle effects only. Click the header to cancel. | All local clients running BattleDim in automatic mode |
| **Weather** | Click to toggle weather effects. **TEMP** marks an override for this foreground visit. | This window |
| **Music / SFX** | Hover to reveal **−** and **+**. Click the left or right half of the control, or scroll over it, to adjust by five percentage points. | This window |
| **Shush** | Click to silence both channels. Click **Shushed** again to restore your previous mix. The button reads **Unmute** on hover. | This window |

**Example.** If a fight gets busy, click **Front**, then **Medium**. Your background windows keep their current profile. For an emergency, **Front → Low** sets both profiles to Low. To keep the active window looking its best while minimizing the others, choose **Back → Low** and **Front → High**.

Unmute before adjusting either volume. **Edited** means a volume changed while shushed. **Retry** lets you retry an interrupted restore. A `--` means the value is temporarily unavailable.

Use `//bdim hud reset` to move the panel back below the status icons without changing visibility. In a smaller window, BattleDim keeps the panel in view and preserves your preferred position for the next time you use a larger window.

BattleDim remembers the panel's position and visibility **per character** in `data/*.hud.txt`. Music, SFX, Shush and temporary weather overrides stay local and are never saved as startup preferences. Keep your private `data` folder when updating.

## Pick a profile

Type a profile command **once in one window**, without Send. All active BattleDim clients on this computer follow it, even outside your party.

| Command | What you'll see in the active window |
| --- | --- |
| `//bdim high` | **High** is the default. See everyone's battle effects, high shadows, avatar auras and weather effects. |
| `//bdim medium` | **Medium** keeps your actions, monster actions and effects aimed at you. Fewer characters and effects compete for your attention. |
| `//bdim low` | **Low** uses the same minimum settings in every window, including the one you're playing. |

Profile choices last across zone changes. To use a favorite pair the next time you start the game, [save it once](#startup-profiles-and-reconnects).

### Choose a background profile

If you play with several windows visible, you may want to watch your healer cast on a second monitor while you control your tank. Use `//bdim bg effects` to see the animations without turning up shadows or model count. Use `//bdim bg high` if you want the full view everywhere.

Enter one command in any participating window. It sets the background profile for all participating clients and leaves the foreground profile alone.

| Command | Background settings |
| --- | --- |
| `//bdim bg high` | Full High, including battle effects, shadows, avatar auras and weather. |
| `//bdim bg medium` | Medium visuals and selected battle effects. |
| `//bdim bg effects` | All battle effects with the other settings at Low. |
| `//bdim bg low` | **Default.** Filter battle effects and minimize the other settings in background windows. |

When you switch to another app, all game windows use the background profile. BattleDim leaves XIris and FPS limits alone. At one rendered frame per second you can miss brief effects even on High. Check `//bdim status` for the foreground and background profiles and the current settings in that window.

### Switching profiles mid-battle

- **Keep the active window looking good** with `//bdim bg low`. Only your background windows drop to Low.
- **Reduce everything at once** with `//bdim low`. This resets both profiles to Low, even if the foreground was already on Low.
- **Go back to normal** after that with `//bdim high`. You'll have High in front and Low behind. To bring back a custom background, select it again.

Both `//bdim high` and `//bdim medium` keep your current background choice. Changing profiles during a fight leaves your saved startup pair alone.

When **Mireu** shows up in Domain Invasion, try `//bdim medium` mid-fight to keep your own actions and Mireu's visible while filtering some of the crowd's effects. If things still feel choppy, try `//bdim low`.

You can do the same in Besieged or Limbus (especially Apollyon). When the action dies down, `//bdim high` brings back all the spells, shadows and glowing avatars you love.

<details>
<summary>Exactly what changes in each profile</summary>

| FFXI setting | High | Medium | Low | Default background |
| --- | --- | --- | --- | --- |
| Battle effects | Visible | Selected | Filtered | Filtered |
| Shadows | High | Normal | Off | Off |
| Character Models Displayed | 50 | 38 | 25 | 25 |
| Clipping Plane | 25/25 | 13/25 | 0/25 | 0/25 |
| Footstep Effects | On | On | Off | Off |
| Animation Frame Rate | Maximum | Maximum | Minimum | Minimum |
| Avatar and Trust auras (`blureffect`) | On | Off | Off | Off |
| Weather Effects | On | Off | Off | Off |

Medium hides six categories of actions by other players, inside and outside your party, aimed at monsters or at players other than you. If you want to see a teammate's weapon skill animation, use High. A spell that started while hidden may be over by the time you switch back.

In **Config → Effects**, On means the effect is hidden. BattleDim keeps *All effects during battle* off and preserves *Screen shaking*. The aura setting is FFXI's `/localsettings blureffect`. The animation slider is separate from FPS limits. Textures, colors and XIris settings stay as you set them.

</details>

## Weather Effects

Enjoy the snow in Beaucedine Glacier until you need to spot something across the ravine. Type `//bdim weather` to clear your view. Type it again to bring the storm back. You can also use `//bdim weather off` or `//bdim weather on` directly.

![Beaucedine Glacier on High. Blowing snow obscures the distant trees and cliff on the left. With Weather Effects off, the same treeline and ravine are clearly visible on the right.](docs/weather.jpg)

*Same camera, same High profile, 12 seconds apart. Only the way this window displays the weather changes. The zone's weather stays the same.*

**High** shows weather, including `//bdim bg high`. **Medium**, **Low** and `//bdim bg effects` hide it.

The shortcut applies **only to the window you're playing**. Switch away, change zones or select a foreground profile again and BattleDim goes back to following the profile automatically. Changing just the background profile leaves your temporary choice in place.

## Music and sound effects

**Watching YouTube during Limbus?** Type `//bdim shush` mid-fight. Music and sound effects drop to zero in that FFXI window. Your video keeps playing at its usual volume. Type `//bdim shush` again or use `//bdim unmute` to resume exactly where you left the two sliders, even if one was already at zero.

When weapon skills drown out the music in Dynamis, try `//bdim effects 50`. This sets Sound Effects Volume to 50% in **this window only**. The music and battle animations stay as they are. After the fight, `//bdim audio reset` brings back your original mix.

Use these commands in the active window once BattleDim is ready, with the settings menus closed.

| Command | What it does |
| --- | --- |
| `//bdim shush` · `//bdim mute` | Toggle silence for music and sound effects in this window. |
| `//bdim unmute` · `//bdim unshush` | Restore the pre-mute mix. Safe to repeat. |
| `//bdim audio` | Show both game volume levels and whether Shush is active. |
| `//bdim music 35` | Set Music Volume to 35%. |
| `//bdim effects 50` | Set Sound Effects Volume to 50%. |
| `//bdim music` · `//bdim effects` | Check a single channel. |
| `//bdim music off` · `//bdim music on` | Set music to zero or bring back the last nonzero level. |
| `//bdim effects reset` | Restore the original sound effects level. |
| `//bdim audio reset` | End Shush and restore the levels from before your first adjustment. |

For example, if you started at 100% on both sliders, set music to 35% and effects to 50%, then used Shush, `//bdim unmute` returns to **35% / 50%**. A later `//bdim audio reset` returns to **100% / 100%**. Unmute before adjusting a single channel.

> [BattleDim] Shhh... Music and sound effects muted.
>
> [BattleDim] Sound restored! Music: 35% | Effects: 50%

Both `music` and `effects` accept whole numbers from 0 to 100, `off`, `on` or `reset`. For example, if you set music to 35% and then turn it off, `//bdim music on` brings it back at 35%. If the channel was already at zero and has no previous nonzero level, choose a number first.

**How long does it last?** Your mix survives Alt+Tab and graphics profile changes. When you leave the zone, stop BattleDim or unload it normally, each channel returns to the level it had before your first adjustment. If you set a different level manually in the game, BattleDim keeps that edit. Windows volume stays untouched.

**Sound or graphics?** `//bdim effects 50` controls sound in one client. `//bdim bg effects` shows battle animations in background windows across all active clients.

If you see **AUDIO PENDING**, check `//bdim audio` before using `//bdim audio reset` to recover the stored levels. See [audio recovery](TESTING.md#audio-recovery).

## Multiple clients

With the `init.txt` setup above, each window starts on its own. If you already have several clients open and use Windower's Send addon, `//send @all lua load BattleDim` loads BattleDim on every client receiving Send. Use `//send @all lua unload BattleDim` to unload it on all of them.

For profile changes, click **Front → Medium** or type a command such as `//bdim medium` in **one** window. BattleDim shares the selection with other participating clients, including those still starting up.

To pause a single client and restore its original settings, use `//bdim stop` there. It ignores remote profile changes while paused. A local profile command, a reload or the next login resumes switching. Pause before editing the game's settings by hand.

### Startup profiles and reconnects

**The running group takes priority.** On load, reload or login, BattleDim asks active clients on the same computer for their current Front and Back profiles. If a client running 0.9.1 replies during startup, the joining window adopts the pair. Joining never changes the other windows.

If no one replies, BattleDim uses the pair saved for that installation. With no saved choice, it starts at **High / Low**. You can leave it that way without doing anything.

| Command | What it does |
| --- | --- |
| `//bdim defaults` | Show the pair for a fresh start. Use `//bdim status` to check the current session. |
| `//bdim defaults save` | Remember the current Front and Back profiles for every character using this installation. |
| `//bdim defaults reset` | Return the startup pair to High / Low. |

Save and reset only update `data/defaults.txt`. Neither changes the current session. Profile commands and HUD clicks never overwrite the saved pair.

**Example.** You normally play with High in front and Medium on a second monitor. In one active window, run these commands once.

```text
//bdim high
//bdim bg medium
//bdim defaults save
```

In Apollyon, you switch to `//bdim low`. A character who reconnects and hears from the group joins at **Low / Low**. After you close all clients, the first one you start tomorrow uses **High / Medium** again.

Use the same version on every client. Older versions cannot answer the startup request. If you reload **all** clients at once, there may be nobody left to reply, so your startup pair can take effect. To check a single reconnect, reload just one window and use `//bdim status`.

## Upgrading

**Already on 0.6.0 through 0.9.0?** Version 0.9.1 uses the same `_battledim060.dll`. Your existing HUD layouts carry over.

Run `//bdim stop` on each client using the old version. Resolve any **PENDING** warning before unloading it with `//lua unload BattleDim`. Back up the existing BattleDim folder and keep its entire `data` folder. Copy the new files over the existing installation, keeping the matching Lua and DLL together. Use the same version in every window, then [load the addon](#get-started).

**Since 0.4.3**, loading BattleDim starts switching even if you previously disabled automatic startup. If `init.txt` already loads the addon, you're all set. You can remove any separate activation line from old scripts.

## If something looks wrong

- **Want notices in Window 2?** BattleDim displays colored notices locally in the log window you use for Say. If Say appears in Window 2, BattleDim follows it. The addon never sends a chat message or changes your log filters.
- **Check one window** with `//bdim`. **STARTING** means BattleDim is waiting for a stable login. Once active, it shows the current graphics settings. Use `//bdim audio` for volume levels. A profile message confirms sending. Check another window to confirm delivery.
- **Waiting for a switch?** Close Config → Effects, Misc. and Misc. 2. BattleDim also waits for an unidentified menu or a zone transition. Background switching normally takes about a second.
- **BLOCKED or PENDING?** Keep the `data` folder intact and follow [recovery and troubleshooting](TESTING.md#recovery). The DLL supports the FFXI client build tested in December 2026 and January 2027. A game update can require a new build of BattleDim.

[Report a problem](https://github.com/Imoq/BattleDim/issues/new) with your version, client count, profile and what happened when you switched. Logs, saved layouts and recovery files contain character identifiers. Share only [redacted excerpts](TESTING.md#local-diagnostics).

[Build from source](TESTING.md#build-from-source) · [Diagnostic commands](TESTING.md#diagnostic-commands) · [What we've tested](TESTING.md)

## Credits and license

Imoq designed the use case and ran the multibox field tests. Teo (ChatGPT) developed the Lua addon, C++ helper and offline tests with Imoq and helped analyze the logs. SkyDive assisted with controlled visual and focus tests. Thanks to Retroraider for suggesting that avatar auras switch with the active profile.

The compact Lattice display in [RahvinGS](https://github.com/RahvinCode/Gearswap) inspired the HUD's header, frame and layout.

- The C++ configuration interface, entry layout and lookup patterns were adapted from [Config by atom0s](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/config.lua), copyright © 2025 Ashita Development Team. See also the [sound settings](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L31-L32), [visual settings](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L80-L86) and [filter documentation](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L288-L310).
- The menu reader follows [XIris](https://github.com/KraturLabs/XIris) by KraturLabs and uses window identifiers from [RaraProjects/metrics](https://github.com/RaraProjects/metrics/blob/3c36097be9cd9567f939418f48cc7a169eee040d/windows/menu.lua#L26-L30).
- [XI:HQ](https://github.com/NaturalGhast/xihq/blob/a82e04c6e807eef981c17fab0e5d5e60fc3369ab/addon/xihq/modules/ui/gameconfig.lua) provided another example of accessing FFXI configuration. [FrameTamer by AlgarDude](https://github.com/AlgarDude/FrameTamer/blob/main/src/windower.cpp) served as a reference for loading an x86 module with LuaCore.

[GPL-3.0-or-later](LICENSE), without warranty. This repository includes no FFXI, Windower, XIris or Ashita binaries.
