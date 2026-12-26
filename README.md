# ezJioSTB — Jio STB Setup Kit (`JMSD200A`)

A modular, **client-only fork** of `stb-enhance-main` tailored for your Jio STB (`JMSD200A`, Android 11).
All Termux homelab server stacks (**Copyparty NAS**, **PiGallery 2 Server**, **Aria2 / AriaNg**, **Mosquitto MQTT**, **DEX Hub**, **DEX AI Assistant**) are **excluded** from this setup kit.
Standard Debloat installs **CleanYourTV 3.7** + [cleanyourtv_config.json](config/cleanyourtv_config.json) as default `HOME` and disables the **Stock Jio Launcher (`com.iwedia.ui.rjio.launcher.reliance`)** so Home presses never bounce back, while keeping `JioJoin`, `Explore My Remote`, OTT apps, and carrier tools intact. Use `Full_Debloat_&_optimize(Risky).bat` only if you want aggressive removal of carrier tools and system stubs.

---

## Launchers (Windows `.bat` & Linux `.sh`)

All PowerShell (`.ps1`) scripts and shared helpers live cleanly inside [`Fk STB/`](Fk%20STB/), and each `.bat` wrapper targets its script inside `Fk STB\` automatically. Linux users can run the matching `.sh` script for every module directly (`chmod +x *.sh adb_unlock/unlock_adb.sh`).

| Windows Launcher | Linux Launcher | Purpose |
| --- | --- | --- |
| **`UNLOCK_ADB.bat`** | **`UNLOCK_ADB.sh`** | Unlocks ADB over LAN (`:5555`) via TR-069/CWMP on a locked/reset STB + 1st breakthrough installs. |
| **`APPLY_DEBLOAT_OPTIMIZATIONS.bat`** | **`APPLY_DEBLOAT_OPTIMIZATIONS.sh`** | Standard Safe Optimizer: disables Jio ads/OTAs/RAM-killers & unused bloat (`JioGames`, `JioSaavn`, `JioNews`, `JioPhotos`, `JioPC`, `JioSphere`), installs **CleanYourTV 3.7** as default HOME, disables Stock Jio Launcher (`iwedia`), preserves `JioJoin`, `Explore My Remote`, OTT apps & carrier helpers, enables AdGuard Private DNS, `0.5x` animations, and fixes volume lag. |
| **`Install_FStreamingPack.bat`** | **`Install_FStreamingPack.sh`** | Installs **CloudStream**, **VyseTV**, **SkyStream**, **Vyla TV**, **NetMirror**, **TizenTube Cobalt**, **JTV**, and **Castle TV** with all storage/install/audio permissions + optional repo triggers (`config/streaming_repos.txt`). |
| **`FGaming.bat`** | **`FGaming.sh`** | Installs **Beach Buggy Racing** (14-APK split bundle via `install-multiple`), **Lemuroid**, **GBA.emu**, **PPSSPP Gold**, and **Moonlight** + ROM folders and storage/Bluetooth permissions. |
| **`Install_Utility.bat`** | **`Install_Utility.sh`** | Installs & repairs permissions/AppOps/Shizuku (`API_V23`) for **Shizuku** (auto-starts `shizuku_server`), **Jio Installer v1.0.0**, **Jio App Store**, **Orion Store**, **Send Files to TV**, **Next Player**, **TV Bro**, **Termux** + **Termux:Boot**, **CPU Info**, **Aerial Views**, **Lean Keyboard**, **TV Picker**, **PiGallery App**, **Google Cast v1.68 + Switch**, and **SmartRemoteService**. Pass `-PermissionsOnly` / `--permissions-only` to repair missed permissions without reinstalling APKs. |
| **`START_SHIZUKU.bat`** | **`START_SHIZUKU.sh`** | Suggests a detected/saved STB IP or generates a random IP, displays a large **`REMEMBER THIS` + `<STB_IP>`** banner, and starts `libshizuku.so` (UID `2000`). |
| **`Run_Magic.bat`** | **`Run_Magic.sh`** | Interactive all-in-one wizard: generates a random IP (with override prompt) + **`REMEMBER THIS` + `<STB_IP>`** banner, shows disclaimer & time alerts (`~5-9 min` w/ unlock, `~2-4 min` unlocked), and runs per-module prompts in order: Necessary `[1]` ADB Unlock + Jio Installer/SendFilesToTV → `[2]` Debloat (Safe or Risky) → `[3]` Shizuku; Optional `[4]` Utility → `[5]` Streaming → `[6]` Gaming. |
| **`Full_Debloat_&_optimize(Risky).bat`** | **`Full_Debloat_&_optimize(Risky).sh`** | 100% aggressive debloat: removes TR-069, carrier command receiver, TeamViewer, resetservice, RCU updater, CATV, Control Centre, Jio Store, and Stock Jio Launcher (auto-installs CleanYourTV 3.7 as safe fallback HOME) + `0.25x` animations, while keeping JioTV+, Netflix, Prime, Hotstar & Jio Home Remote. |

---

## APK Folder Map (`apks\`)
- `apks\core\`: `CleanYourTV.apk` (3.7), `SmartRemoteService.apk`, `GoogleCast_v1.68.410410_armeabi-v7a.apk`, `CastDiscoverySwitch.apk`, optional `jio_sso_base.apk`, `voiceassist_base.apk`.
- `apks\streaming\`: `CloudStream.apk`, `VyseTV.apk`, `SkyStream.apk`, `VylaTV.apk`, `NetMirror.apk`, `TizenTubeCobalt.apk`, `JTV.apk`, `CastleTV.apk`.
- `apks\gaming\`: `BeachBuggyRacing\` (14 split APKs), `Lemuroid.apk`, `GBAemu.apk`, `PPSSPPGold.apk`, `Moonlight.apk`.
- `apks\utility\`: `Shizuku.apk`, `JioInstaller.apk`, `JioAppStore.apk`, `OrionStore.apk`, `SendFilesToTV.apk`, `NextPlayer.apk`, `TVBro.apk`, `Termux.apk`, `TermuxBoot.apk`, `CPUInfo.apk`, `AerialViews.apk`, `LeanKeyboard.apk`, `TVPicker.apk`, `PiGalleryApp.apk`.
- `apks\extra\`: Drop any extra `.apk` (for example `Fossify Gallery`) here for auto-install.
