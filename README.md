# BattleDim

BattleDim is a Windower 4 addon built for **multiboxing in Final Fantasy XI**. Enjoy full battle effects and detailed shadows in the window you're playing. By default, BattleDim filters out battle effects, turns off shadows and lowers the character display limit in your other windows.

When you switch windows, your foreground profile follows you. If you keep several clients visible side by side or on a second monitor, you can also [choose what stays visible in the background](#choose-a-background-profile).

**Playing solo?** BattleDim works with a single client, too. Drop to Medium or Low during a busy fight and switch back to High with one command.

**[Download BattleDim 0.4.2 for Windower 4](https://github.com/Imoq/BattleDim/raw/refs/heads/downloads/BattleDim-0.4.2.zip)** · [SHA-256](https://github.com/Imoq/BattleDim/raw/refs/heads/downloads/BattleDim-0.4.2.zip.sha256) · [12-client field test](TESTING.md#apollyon-sw3)

Windows · Windower 4 (x86) · Experimental pre-release · Works with or without XIris

The ZIP includes the matching Lua addon and DLL. GitHub's source archives require a [build](TESTING.md#build-from-source). Still using [0.4.1](https://github.com/Imoq/BattleDim/releases/tag/v0.4.1)? Upgrade to 0.4.2 to choose a background profile.

![BattleDim profiles in Western Altepa Desert. High shows detailed shadows and a bright glow around Carbuncle. Medium keeps normal shadows without the extra glow. Low turns both off.](docs/profiles.png)

*Compare Carbuncle's glow and the shadows underfoot. All three shots use XIris and HD textures.*

## Get started

1. [Upgrading?](#upgrading) Stop and back up the previous version first. Extract the BattleDim folder from the ZIP into `Windower4\addons\`. Check for `BattleDim\BattleDim.lua` and `BattleDim\libs\_battledim042.dll`.
2. Log in, close the game's settings menus and run `//lua load BattleDim`. Look for **READY**. The addon starts idle on a fresh install.
3. Run `//bdim auto` in each window you want to manage. **AUTO READY** starts you in High. [Using several clients?](#multiple-clients)

Switch away for a couple of seconds, then come back. **`//bdim stop` restores this character's original settings.** Stop before changing those settings by hand.

## Pick a profile

Type a profile command **once in one window**, without Send. All local BattleDim clients in automatic mode follow it, even outside your party.

| Command | What you'll see in the active window |
| --- | --- |
| `//bdim high` | **High** is the default. See everyone's battle effects, high shadows and avatar auras. |
| `//bdim medium` | **Medium** keeps your actions, monster actions and effects aimed at you. Fewer characters and effects compete for your attention. |
| `//bdim low` | **Low** uses the same minimum settings in every window, including the one you're playing. |

A fresh session starts in High with Low in the background. Choices last across zone changes.

### Choose a background profile

**New in 0.4.2.** If you play with several windows visible, you may want to watch your healer cast on a second monitor while you control your tank. Use `//bdim bg effects` to see the animations without turning up shadows or model count. Use `//bdim bg high` if you want the full view everywhere.

Enter one command in any participating window. It sets the background profile for all local clients in automatic mode and leaves the foreground profile alone.

| Command | Background settings |
| --- | --- |
| `//bdim bg high` | Full High, including all battle effects, shadows and avatar auras. |
| `//bdim bg medium` | Medium visuals and selected battle effects. |
| `//bdim bg effects` | All battle effects with the other six options at Low. |
| `//bdim bg low` | **Default.** Filter battle effects and minimize the other six settings in background windows. |

When you switch to another app, all game windows use the background profile. BattleDim leaves XIris and FPS limits alone. At one rendered frame per second you can miss brief effects even on High. Check `//bdim status` for the foreground profile (`level`), background profile (`bg`) and current local settings.

### Switching profiles mid-battle

- **Keep the active window looking good** with `//bdim bg low`. Only your background windows drop to Low.
- **Reduce everything at once** with `//bdim low`. This resets both profiles to Low, even if the foreground was already on Low.
- **Go back to normal** after that with `//bdim high`. You'll have High in front and Low behind. To bring back a custom background, select it again.

Both `//bdim high` and `//bdim medium` keep your current background choice. Reloading the addon starts a new session with the defaults.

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

Medium hides six categories of actions by other players, inside and outside your party, aimed at monsters or at players other than you. If you want to see a teammate's weapon skill animation, use High. A spell that started while hidden may be over by the time you switch back.

In **Config → Effects**, On means the effect is hidden. BattleDim keeps *All effects during battle* off and preserves *Screen shaking*. The aura setting is FFXI's `/localsettings blureffect`. The animation slider is separate from FPS limits. Weather, textures, colors and XIris settings stay as you set them.

</details>

## Multiple clients

If you use Windower's Send addon, run these two commands separately. Wait for **READY** before the second one. `@all` includes every local client receiving Send.

```text
//send @all lua load BattleDim
//send @all bdim auto
```

After that, use profile commands directly. A single command reaches clients in automatic mode and those waiting for automatic startup. A stopped client ignores remote changes. You can start it again with `//bdim auto`. Repeat the profile command to include a late arrival.

Use `//send @all bdim stop` to restore settings in every participating window. You can then unload with `//send @all lua unload BattleDim`.

<details>
<summary>Start automatically at login</summary>

Add `lua load BattleDim` to `Windower4\scripts\init.txt`. Create `Windower4\addons\BattleDim\data\autostart.txt` with just `auto` on its first line. The addon waits for a stable login. To return to manual activation, replace `auto` with `off` and stop any active session.

</details>

## Upgrading

Stop and unload the old version on all clients. Resolve any **PENDING** warning first. Back up the existing BattleDim folder and keep its entire `data` folder. Copy the new files over the existing installation, keeping the matching Lua and DLL together. Use the same version in every window, then [load the addon](#get-started).

## If something looks wrong

- **Check one window** with `//bdim`. It shows the local state and, while automatic mode is active, the current settings. A profile message confirms sending. Check another window to confirm delivery.
- **Waiting for a switch?** Close Config → Effects, Misc. and Misc. 2. BattleDim also waits for an unidentified menu or a zone transition. Background switching normally takes about a second.
- **BLOCKED or PENDING?** Keep the `data` folder intact and follow [recovery and troubleshooting](TESTING.md#recovery). The DLL supports the FFXI client build tested in December 2026 and January 2027. A game update can require a new build of BattleDim.

[Report a problem](https://github.com/Imoq/BattleDim/issues/new) with your version, client count, profile and what happened when you switched. Logs and recovery files contain character identifiers. Share only [redacted excerpts](TESTING.md#local-diagnostics).

[Build from source](TESTING.md#build-from-source) · [Diagnostic commands](TESTING.md#diagnostic-commands) · [What we've tested](TESTING.md)

## Credits and license

Imoq designed the use case and ran the multibox field tests. Teo (ChatGPT) developed the Lua addon, C++ helper and offline tests with Imoq and helped analyze the logs. SkyDive assisted with controlled visual and focus tests. Thanks to Retroraider for suggesting that avatar auras switch with the active profile.

- The C++ configuration interface, entry layout and lookup patterns were adapted from [Config by atom0s](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/config.lua), copyright © 2025 Ashita Development Team. See also the [visual settings](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L80-L86) and [filter documentation](https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L288-L310).
- The menu reader follows [XIris](https://github.com/KraturLabs/XIris) by KraturLabs and uses window identifiers from [RaraProjects/metrics](https://github.com/RaraProjects/metrics/blob/3c36097be9cd9567f939418f48cc7a169eee040d/windows/menu.lua#L26-L30).
- [XI:HQ](https://github.com/NaturalGhast/xihq/blob/a82e04c6e807eef981c17fab0e5d5e60fc3369ab/addon/xihq/modules/ui/gameconfig.lua) provided another example of accessing FFXI configuration. [FrameTamer by AlgarDude](https://github.com/AlgarDude/FrameTamer/blob/main/src/windower.cpp) served as a reference for loading an x86 module with LuaCore.

[GPL-3.0-or-later](LICENSE), without warranty. This repository includes no FFXI, Windower, XIris or Ashita binaries.
