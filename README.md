# ezJioSTB

A modular setup kit for the **Jio JMSD200A running Android 11**. Use it to replace the stock home screen with CleanYourTV, start Shizuku, or install utility, streaming and gaming apps from Windows, Linux or Termux.

[Quick start](#quick-start) · [Modules](#modules) · [Debloat profiles](#debloat-profiles) · [APK layout](#apk-layout) · [Troubleshooting](#troubleshooting) · [Credits](#credits)

> [!IMPORTANT]
> **Want to keep the stock launcher?** Run individual app packs and skip both debloat profiles. Even Standard changes the Home button, disables the stock launcher and affects automatic updates.

This client-only fork of `stb-enhance-main` includes Termux and PiGallery clients as optional apps. It does not deploy NAS, gallery, download, MQTT or AI servers.

## Quick start

These steps assume Android Debug Bridge (ADB) is already enabled and authorized on a device you administer. Keep the box and your setup device on the same trusted local network.

1. Extract the full project. Keep the root launchers alongside `Fk STB/`, `config/` and `apks/`.
2. Check the box’s current IP in its network settings. Use that address when prompted, even if the script suggests a different one.
3. Verify the connection, then run the module you need from the project root.

| Setup device | Requirements | Launcher |
| --- | --- | --- |
| Windows | PowerShell and ADB | Root-level `.bat` wrappers |
| Linux | Bash and ADB | `bash <script>.sh` |
| Android phone | Termux with `pkg install android-tools` | Run the Bash scripts from the Termux home directory |

For Windows and Linux, ADB is available in [Android SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools).

### Verify the connection

Replace `STB_IP` with the address shown on the TV. The examples use port `5555`.

```sh
adb connect STB_IP:5555
adb devices
```

Approve the prompt on the TV if you recognize the computer. Continue when the correct box appears with the status `device`. If you see `unauthorized` or `offline`, see [Troubleshooting](#troubleshooting).

### Choose a starting point

For a guided setup, run the wizard below. It walks through ADB setup, debloat and Shizuku, then offers the utility, streaming and gaming packs. Review each prompt before continuing.

**Windows PowerShell**

```powershell
.\\Run_Magic.bat
```

**Linux or Termux**

```bash
bash Run_Magic.sh
```

For a single task, use the matching launcher directly. For example, to install only the gaming pack, run `.\\FGaming.bat` in PowerShell or `bash FGaming.sh` in Bash.

## Modules

Each name below has a `.bat` and a `.sh` version. Windows wrappers call the PowerShell scripts in `Fk STB/`.

| Launcher | What it does |
| --- | --- |
| `Run_Magic` | Guides you through setup and optional packs. |
| `UNLOCK_ADB` | Separate first-time setup for locked or reset boxes. Skip this if ADB already works. |
| `APPLY_DEBLOAT_OPTIMIZATIONS` | Applies the Standard profile and configures CleanYourTV 3.7. |
| `START_SHIZUKU` | Starts Shizuku with Android shell privileges (UID 2000). Run again after a reboot if needed. |
| `Install_Utility` | Installs utilities and configures app permissions, AppOps and Shizuku access. |
| `Install_FStreamingPack` | Installs streaming apps and reads optional repository entries from `config/streaming_repos.txt`. |
| `FGaming` | Installs games, emulators and Moonlight. Creates `/sdcard/PSP` and `/sdcard/ROMs`. |
| `Full_Debloat_&_optimize(Risky)` | Applies the aggressive profile, including removal of carrier and remote-support components. |

## Debloat profiles

Choose one profile or skip this step. Before changing Home, record your existing launcher and DNS settings and confirm you can reconnect over ADB.

| Change | Standard | Aggressive |
| --- | --- | --- |
| Home screen | Sets CleanYourTV 3.7 as default and disables the stock launcher | Installs CleanYourTV 3.7 and removes the stock launcher |
| Animation scale | 0.5× | 0.25× |
| Carrier services | Keeps carrier helpers, JioJoin and Explore My Remote | Removes components including TR-069, TeamViewer, reset service and the remote updater |
| Other changes | Sets AdGuard Private DNS and disables selected Jio apps, ad services and OTA components | Also targets CATV, Control Centre and Jio Store |

Standard targets apps including JioGames, JioSaavn, JioNews, JioPhotos, JioPC and JioSphere. Both profiles aim to preserve OTT playback. Check Home, remote controls and your usual streaming apps after rebooting.

> [!WARNING]
> Disabling OTA components can prevent updates. Aggressive removal can also affect remote support and recovery. If you depend on these features, skip debloat.

## APK layout

Check filenames before starting a pack. The paths below describe what the scripts expect. Supply any missing APKs from sources you trust and review the permissions each pack grants.

| Path | Expected contents |
| --- | --- |
| `apks/core/` | `CleanYourTV.apk`, `SmartRemoteService.apk`, Google Cast and Cast Discovery Switch |
| `apks/utility/` | Shizuku, Jio Installer, Jio App Store, Orion Store, Send Files to TV, Next Player, TV Bro, Termux, Termux:Boot, CPU Info, Aerial Views, Lean Keyboard, TV Picker and PiGallery |
| `apks/streaming/` | CloudStream, VyseTV, SkyStream, Vyla TV, NetMirror, TizenTube Cobalt, JTV and Castle TV |
| `apks/gaming/` | Lemuroid, GBA.emu, PPSSPP Gold and Moonlight |
| `apks/gaming/BeachBuggyRacing/` | All 14 APKs from the same split bundle, installed together |
| `apks/extra/` | Additional APKs for automatic installation. Leave empty to skip extras. |

Edit `config/cleanyourtv_config.json` to customize the launcher. Review `config/streaming_repos.txt` before running the streaming pack.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| ADB reports `unauthorized` | Look for the authorization prompt on the TV, approve your computer and run `adb devices` again. |
| ADB reports `offline` or cannot connect | Confirm the current IP and port, check that both devices can communicate on the LAN, then reconnect. |
| Termux reports `Permission denied` | Copy the project into your Termux home directory and run the script with `bash`. |
| Shizuku stopped after a reboot | Reconnect ADB and run `START_SHIZUKU`. |
| Gaming installation fails on the split bundle | Check that all 14 files are present in the expected subdirectory and belong to the same release. |

### Repair utility permissions

If the utility apps are installed but permissions were missed, rerun the permissions step without reinstalling the APKs.

**Windows PowerShell**

```powershell
.\\Install_Utility.bat -PermissionsOnly
```

**Linux or Termux**

```bash
bash Install_Utility.sh --permissions-only
```

## Credits

`ezJioSTB` is a client-only fork built on top of open-source community projects. Full credit goes to their original authors and maintainers:

### Core project
- **[Adityaraj3136/stb-enhance](https://github.com/Adityaraj3136/stb-enhance)** — Original Jio STB enhancement suite (`stb-enhance-main`) that this fork is based on.

### Included open-source tools & apps
- **[Gathin23/cleanyourtv](https://github.com/Gathin23/cleanyourtv)** — CleanYourTV 3.7 lightweight TV launcher (`com.gathin.tvhome`).
- **[v0idspace/jio-installer](https://github.com/v0idspace/jio-installer)** — Jio Installer for sideloading APK/APKM/APKS/XAPK packages directly on the STB.
- **[RikkaApps/Shizuku](https://github.com/RikkaApps/Shizuku)** — Shizuku privileged API bridge over ADB shell.
- **[recloudstream/cloudstream](https://github.com/recloudstream/cloudstream)** — CloudStream media player.
- **[reisxd/TizenTubeCobalt](https://github.com/reisxd/TizenTubeCobalt)** — TizenTube Cobalt ad-free YouTube client.
- **[Swordfish90/Lemuroid](https://github.com/Swordfish90/Lemuroid)** — Lemuroid retro emulator frontend.
- **[moonlight-stream/moonlight-android](https://github.com/moonlight-stream/moonlight-android)** — Moonlight PC game streaming client.
- **[theothernt/AerialViews](https://github.com/theothernt/AerialViews)** — Aerial Views Android TV screensaver.
- **[truefedex/tv-bro](https://github.com/truefedex/tv-bro)** — TV Bro web browser for Android TV.
- **[anilbeesetti/nextplayer](https://github.com/anilbeesetti/nextplayer)** — Next Player video player.
- **[termux/termux-app](https://github.com/termux/termux-app)** & **[termux/termux-boot](https://github.com/termux/termux-boot)** — Termux terminal environment and boot plugin.

All other bundled or optional third-party APKs remain the property of their respective developers and maintainers.

## Reporting issues

Include your STB model, firmware build, setup platform, launcher filename and the first error message. Redact device serial numbers, network addresses, tokens and account details before sharing logs.
