# BattleDim

BattleDim switches Final Fantasy XI's graphics settings as you move between Windower windows. See spells, weapon skills and shadows in the window you're playing. Let the other clients use lighter settings until you switch back.

**0.4.0 · Windows · Windower 4 (x86)** · In testing. [Profile switching on 12 clients](TESTING.md#in-game-profile-switching)

## How it works

Run `//bdim auto` on each client or enable [automatic start](#automatic-start). Each saves its own preferences and starts in **high**. Choose a different profile from any active client. Type the command once, without Send.

| Native FFXI setting | `//bdim high` | `//bdim medium` | `//bdim low` | Any background window |
| --- | --- | --- | --- | --- |
| Battle effects | Visible | Visible | Filtered | Filtered |
| Shadows | High | Normal | Off | Off |
| Character Models Displayed | 50 | 38 | 25 | 25 |
| Clipping Plane | 25/25 | 13/25 | 0/25 | 0/25 |
| Footstep Effects | On | On | Off | Off |
| Animation Frame Rate | Maximum | Maximum | Minimum | Minimum |

Try **medium** to keep spell and weapon skill effects while reducing shadows, model count and the game's clipping distance. **Low** hides combat effects even in the active window. Switch back with `//bdim high`. The profiles leave XIris distance overrides alone.

**Stop with `//bdim stop` to restore your own settings.** A normal unload also attempts to restore them. Stop before editing preferences in the game.

- **Effects.** FFXI uses *On* to hide an effect. BattleDim keeps *All effects during battle* off and switches the 16 individual filters. It preserves *Screen shaking*. An animation that started while hidden may already be over when you switch back.
- **Focus.** The active window gets its settings as soon as Windower and Windows agree on focus. Background filtering waits for roughly 750 ms of stable focus elsewhere. A busy client can take longer. The Effects, Misc. and Misc. 2 editors and unidentified open menus defer switching. Chat drafts and ordinary recognized menus are fine.
- **Zone changes.** BattleDim tries to restore the originals on departure and resumes after arrival. Logout ends the session.

BattleDim leaves weather, textures, color and FPS limits alone. *Animation Frame Rate* is the game's animation slider. XIris is optional and controls its own rendering, including any extra draw distance. The two tools can run together.

## Build and install

This repository distributes source. The native module supports the FFXI client build checked in [config146.hpp](src/config146.hpp). You'll need 64-bit Windows, PowerShell 5.1 or later, Visual Studio 2022 Build Tools in the default location, MSVC x86/x64 C++ tools and a Windows 10 SDK.

From the repository root, adjust the Windower path and run

```powershell
.\Build.ps1 -Windower 'C:\Windower4' -OutDir "$env:TEMP\BattleDim-build"
```

The build runs [offline tests](TESTING.md#offline-tests) using your `plugins\LuaCore.dll`. Omit `-Windower` to build and run only the native tests. The script does not install anything.

1. If upgrading, stop and unload the old version on every client. Back up the addon and **keep its entire `data\` folder**. Resolve any pending recovery first.
2. Under `Windower4\addons\BattleDim\`, put `BattleDim.lua` at the top level and the built `_battledim040.dll` in `libs\`. Create a writable `data\` folder if needed. Update the Lua and DLL together.
3. Note your settings in **Config → Effects, Misc. and Misc. 2**. On a logged-in character, close those menus and run `//lua load BattleDim`. Check for `READY`. A nonzero mask is normal. If you see `BLOCKED` or `PENDING`, see [Recovery](#recovery).
4. Run `//bdim auto`. Switch away for a few seconds and return. Check `//bdim status`, then try `//bdim stop` and confirm the original settings.

### Multiple clients

The three profile commands send a single message over Windower IPC to other local clients, including characters outside the party. Clients running BattleDim 0.4.0 in automatic mode or waiting for automatic startup follow that choice. A local profile command starts an idle sender. A remote message leaves stopped, idle and diagnostic clients alone.

Changing profiles preserves the original snapshot through focus and zone changes. The choice is temporary. New sessions start in high. Send the same command again to include a late arrival. A sent message confirms dispatch only. Use `//bdim status` on another client to check the selected level. If IPC fails, the sender can still switch locally.

With Windower's Send addon, run these lines separately. `@all` includes every local client receiving Send, even outside the party. Each window reports its own status.

```text
//send @all lua load BattleDim
//send @all bdim auto
//send @all bdim status
```

Use `//send @all bdim stop` to restore the originals across those windows. To unload afterward, use `//send @all lua unload BattleDim`.

### Automatic start

By default the addon loads idle. For automatic switching at login, add `lua load BattleDim` to Windower's `scripts\init.txt` and put `auto` on the first line of `BattleDim\data\autostart.txt`. The addon waits for a stable login, including when reloaded in game. Remove the text file to disable future automatic starts. Stop the current session separately.

## Commands

| Command | What it does |
| --- | --- |
| `//bdim high` | Use full foreground settings on all automatic clients. |
| `//bdim medium` | Reduce shadows, model count and clipping in front on all automatic clients. |
| `//bdim low` | Use background settings in every window running automatic mode. |
| `//bdim auto` | Start automatic switching on this client. Repeating the command reports status. |
| `//bdim status` | Show the current state, Effects mask and active visual settings. |
| `//bdim stop` | Stop switching on this client and restore its snapshot. |
| `//bdim restore` | Recover a pending snapshot for this character. If active, stop first. |
| `//bdim menus` | Log menu classes and menu/chat flags for 30 seconds. Repeat to stop. |
| `//bdim focus` | While idle, observe one focus cycle without changing settings. |
| `//bdim test` | While idle, filter only battle effects for one background cycle and restore on return. |

## Recovery

The DLL runs inside the game. A crash or a settings save during an override can leave temporary values in place. Before its first change BattleDim writes a recovery journal for that character. A `pending` entry on disk is normal while switching is active. A **PENDING** warning in chat means recovery needs attention.

1. Keep `data\` intact. Return to the same character in front after zoning, close the settings menus and run `//bdim status`. If pending, use `//bdim restore` and check all three menus.
2. If an outside change prevents restoration, use your saved preferences or the original values in the [local log](TESTING.md#local-diagnostics). *Original On rows* counts from 1 (*All effects during battle*) through 18 (*Screen shaking*). Enable only the listed rows, close the menu and retry restoration.
3. A **BLOCKED** message can mean a missing or mismatched module, an unreadable journal or an unsupported game build. Check the Lua and DLL versions. Leave the build checks in place. Before downgrading, restore with the current version.

Logs and recovery files contain character identifiers. Keep them private. [Testing notes](TESTING.md) explain how to report a problem and what we have measured so far.

## Credits and license

Imoq designed the use case and ran the multibox field tests. Teo (ChatGPT) developed the Lua addon, C++ helper and offline tests with Imoq and helped analyze the logs. SkyDive assisted with controlled visual and focus tests.

- The C++ configuration interface, entry layout and lookup patterns were adapted from [Config by atom0s](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/config.lua), copyright © 2025 Ashita Development Team. See also the [visual settings](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L80-L86) and [filter documentation](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L288-L310).
- The menu reader follows [XIris](https://github.com/KraturLabs/XIris) by KraturLabs and uses window identifiers from [RaraProjects/metrics](https://github.com/RaraProjects/metrics/blob/3c36097be9cd9567f939418f48cc7a169eee040d/windows/menu.lua#L26-L30).
- [XI:HQ](https://github.com/NaturalGhast/xihq/blob/a82e04c6e807eef981c17fab0e5d5e60fc3369ab/addon/xihq/modules/ui/gameconfig.lua) provided another example of accessing FFXI configuration. [FrameTamer by AlgarDude](https://github.com/AlgarDude/FrameTamer/blob/main/src/windower.cpp) served as a reference for loading an x86 module with LuaCore.

[GPL-3.0-or-later](LICENSE), without warranty. This repository includes no FFXI, Windower, XIris or Ashita binaries.
