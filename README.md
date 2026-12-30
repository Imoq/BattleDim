# BattleDim · Work in progress

> [!WARNING]
> **Experimental Windower 4 proof of concept for Final Fantasy XI.** We started building BattleDim on December 29, 2026 and tested 0.2.1 in Sortie that same day. We will keep testing and adjusting it over the next few days. **CPU savings remain unproven.** This uses a native DLL inside the client. A crash or a settings save during an override can leave temporary filters in place. Read [Recovery](#recovery) before trying it.

When I switch between FFXI windows, I want to see the spell or weapon skill on the character I'm playing. I also want to know whether the other clients can spend less time processing effects I won't see. BattleDim changes FFXI's own **Config → Effects** filters as each window gains or loses focus. It runs independently of XIris and leaves frame limits alone.

**Current source · 0.2.3** keeps switching while you type or use ordinary menus. It waits while Config → Effects is focused or an open menu cannot be identified. Upgrading from 0.2.1 or 0.2.2 requires both the Lua file and the new x86 module. Preserve the data directory. See [field observations](TESTING.md).

**Windows · Windower 4 x86 · one tested FFXI client build.** No Ashita support or XIris integration yet. See [field observations and the test plan](TESTING.md) and [XIris issue #395](https://github.com/KraturLabs/XIris/issues/395).

## What changes

By default, loading the addon leaves it idle. `//bdim auto` takes a snapshot of the current character's filters and starts watching that window for this session. An individual filter set to **On** hides the corresponding effects.

| Window state | All effects during battle | 16 individual filters | Screen shaking |
| --- | --- | --- | --- |
| In front | Off | Off, show effects | Original |
| In the background | Off | On, hide effects | Original |
| Stopped or unloaded normally | Original | Original | Original |

Even if you usually hide effects, **auto shows them in front**. Stop auto before editing your preferences. Showing effects again applies to new actions. Animations that started while hidden may be missed.

Windower and Windows must agree on focus. BattleDim waits for roughly 750 ms of stable background focus before filtering. Returning to the foreground has no intentional delay. The Effects editor, an unidentified menu, zoning and a busy client can delay either change. The addon attempts to restore the snapshot when leaving a zone and resumes after arrival. Logout ends the session.

## Build and install

This is a source distribution. Use 64-bit Windows with PowerShell 5.1 or later, Visual Studio 2022 **Build Tools** in its default location, the MSVC x86/x64 C++ tools and a Windows 10 SDK. From the repository root, adjust the Windower path and run the following command.

```powershell
.\Build.ps1 -Windower 'C:\Windower4' -OutDir "$env:TEMP\BattleDim-build"
```

The script builds the 32-bit module and runs [offline tests](TESTING.md#offline-tests). The Windower path must contain `plugins\LuaCore.dll`. Omitting `-Windower` builds the module and runs only the native tests. Nothing is installed automatically.

1. Back up your current addon directory if upgrading. Stop and unload any running copy first. Keep its entire `data` directory.
2. Create `Windower4\addons\BattleDim\` with writable `data\` and `libs\` subdirectories. Copy `BattleDim.lua` into the addon directory and the built `_battledim023.dll` into `libs\`. Keep the build and test output outside Windower.
3. Note or screenshot your current **Config → Effects** settings. Start with one logged-in character in town, menus closed. Run `//lua load BattleDim` and look for **READY**. A nonzero mask is fine. If you see **BLOCKED** or **PENDING**, stop here and see [Recovery](#recovery).
4. Run `//bdim auto`. Switch away for a few seconds and return. Check `//bdim status` and the [local diagnostic log](TESTING.md#local-diagnostics).
5. Run `//bdim stop`, confirm your original settings, then `//lua unload BattleDim` when finished.

### Optional automatic start

To opt in, create a local 'data/autostart.txt' with the single word 'auto' on its first line, then load the addon through Windower. Once login is stable, BattleDim starts auto on that client. A reload while logged in also checks this file. Remove the file to opt out of future starts. Stop the current session separately. A matching 0.2.1-style journal can resume after login if the character and current mask match. A mismatch requires manual recovery.

### Commands

| Command | Purpose |
| --- | --- |
| `//bdim status` | Check the current state, mask and any pending recovery. |
| `//bdim auto` | Enable automatic switching. Repeating it reports status. |
| `//bdim stop` | Stop and attempt to restore the original settings. |
| `//bdim restore` | Recover a pending snapshot on the same character. Stops an active session first. |
| `//bdim menus` | Log menu class and menu/chat flags for 30 seconds. Repeat to stop. Chat text is never recorded. |
| `//bdim focus` | Observe one focus cycle while idle without changing filters. |
| `//bdim test` | While idle, filter one background cycle and restore the original settings on return. |

For multiple clients, Windower's **Send** addon is optional. `@all` reaches every local client receiving Send, including characters outside your party. Run one command at a time. Check each window's own status after loading and after stopping.

```text
//send @all lua load BattleDim
//send @all bdim auto
//send @all bdim status
//send @all bdim stop
//send @all lua unload BattleDim
```

## Recovery

Before the first temporary change, BattleDim writes and checks a recovery journal for that character. A journal marked `pending` is normal while auto is active. An in-game **PENDING** warning means restoration needs attention.

- Keep `data\` intact. On the same character, return to the foreground after zoning, close menus, load the addon if needed and run `//bdim status`. If pending, run `//bdim restore`. Check both status and **Config → Effects**.
- If another tool or a player changed the filters, BattleDim can refuse to overwrite them. To recover the original manually when shown **Original On rows**, count rows 1–18 from the top, starting with **All effects during battle** and ending with **Screen shaking**. Turn on only the listed rows, close the menu and repeat `//bdim restore` to verify.
- **BLOCKED** can indicate a missing or mismatched DLL, an unreadable journal or a game update. The native module checks the client build, layout and configuration entry 146. An unfamiliar build can produce `other-build`. Leave the checks in place. If recovery cannot be verified, use your saved settings as a reference and report the error without posting identifying files.

## Credits and license

Imoq designed the use case and ran the multibox field tests. Teo (ChatGPT) developed the Lua addon, C++ helper and offline tests with Imoq and helped analyze the logs. SkyDive assisted with controlled visual and focus tests.

- The C++ configuration interface, entry layout and lookup patterns were adapted from [Config by atom0s](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/config.lua), copyright © 2025 Ashita Development Team. See also the [filter documentation](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L288-L310).
- The menu reader follows [XIris](https://github.com/KraturLabs/XIris) by KraturLabs and uses the Effects window identifier documented by [RaraProjects/metrics](https://github.com/RaraProjects/metrics).
- [XI:HQ](https://github.com/NaturalGhast/xihq/blob/a82e04c6e807eef981c17fab0e5d5e60fc3369ab/addon/xihq/modules/ui/gameconfig.lua) provided another example of accessing FFXI configuration. [FrameTamer by AlgarDude](https://github.com/AlgarDude/FrameTamer/blob/main/src/windower.cpp) served as a reference for loading an x86 module with LuaCore.

[GPL-3.0-or-later](LICENSE), without warranty. This repository includes no FFXI, Windower, XIris or Ashita binaries.
