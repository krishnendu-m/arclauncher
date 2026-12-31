<div align="center">

<img alt="Arc Launcher Preview" src="docs/images/home.webp" width="100%" />

# Arc Launcher — Caffeinated Edition

**A performance-tuned, telemetry-free Android TV launcher fork with live CPU & RAM ring gauges, one-click memory cleaning, and built-in Backup & Restore.**

[![Build Release APK](https://github.com/krishnendu-m/arclauncher/actions/workflows/build-apk.yml/badge.svg)](https://github.com/krishnendu-m/arclauncher/actions/workflows/build-apk.yml)
[![Package ID](https://img.shields.io/badge/Package-com.omeda.arc.caffeinated-7C4DFF?style=flat-square)](https://github.com/krishnendu-m/arclauncher)
[![Flutter](https://img.shields.io/badge/Flutter-3.41.9-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20TV%20%2F%20Fire%20TV-3DDC84?style=flat-square&logo=android&logoColor=white)](https://www.android.com/tv/)
[![Upstream](https://img.shields.io/badge/Upstream-meddouribadis%2Farclauncher-181717?style=flat-square&logo=github)](https://github.com/meddouribadis/arclauncher)

</div>

---

## What Makes Caffeinated Different

Built on top of [meddouribadis/arclauncher](https://github.com/meddouribadis/arclauncher), this fork (`com.omeda.arc.caffeinated`) is tailored for low-RAM Android TV hardware:

| Feature | Details |
| :--- | :--- |
| **Live CPU & RAM Ring Gauges** | Two compact `22×22` custom `Canvas` progress rings next to the status bar Wi-Fi icon, color-coded (`<60%` green, `60–85%` amber, `>85%` red). Polls every `2.5s` only while resumed and pauses on `onPause`. |
| **Adaptive Wireframe Icons** | Custom 1-stroke CPU microchip and RAM module icons that sample the top-left wallpaper/gradient luminance and switch automatically between **white** and **black** for crisp contrast. |
| **One-Click RAM Cleaner** | Clicking or pressing Enter on the RAM ring triggers a pulse/spin animation, runs `killBackgroundProcesses` (plus `forceStopPackage` when privileged permission is granted) on non-whitelisted user apps, and shows freed MB in a floating `SnackBar`. |
| **Status Bar Ring Toggles** | Independent toggles in **Settings → Status Bar** for **CPU Usage Ring** and **RAM Usage Ring**. Toggling either off removes it cleanly and reclaims spacing. |
| **In-App Backup & Restore** | **Settings → Backup & Restore** exports and imports `SharedPreferences`, the Drift SQLite database (`db.sqlite`), and custom wallpaper to `arc_launcher_backup.json` in `Downloads`. |
| **Zero Heavy Dependencies** | Drawn with native Flutter `CustomPainter`—no third-party charting libraries added. |
| **GitHub Actions CI Builds** | Automated release APK builds via [`.github/workflows/build-apk.yml`](.github/workflows/build-apk.yml) (`arm64-v8a`, `armeabi-v7a`, universal). |

> [!NOTE]
> **Strict Cleaner Whitelist:** The memory cleaner never touches the launcher itself, `android`, `com.android.systemui`, `com.android.settings`, `com.android.tv.settings`, `com.google.android.gms`, `com.google.android.gsf`, TV/settings/media providers, active IMEs, enabled accessibility services, or foreground apps.

---

## Core Arc Launcher Features

- **Grid & Categories** — Configurable TV app grid, custom sections, Watch Next carousel, and smooth D-pad focus rings.
- **Wallpapers & OLED Protection** — Static, time-based, Reddit/Unsplash/Openverse slideshows, video wallpapers, and burn-in-safe clock screensaver.
- **Zero Ads & Sideload Support** — Displays both Leanback TV and sideloaded mobile apps cleanly.

---

## Installation & Setup

### 1. Download & Sideload APK

Grab the latest **`arc-launcher-release-apk`** artifact from [GitHub Actions](https://github.com/krishnendu-m/arclauncher/actions/workflows/build-apk.yml) (pick `app-armeabi-v7a-github-release.apk` for 32-bit TVs or `app-arm64-v8a-github-release.apk` for 64-bit devices):

```shell
adb install -r app-armeabi-v7a-github-release.apk
```

### 2. Grant Optional Permissions via ADB

For system-wide CPU readings on Android 8.0+ (where SELinux restricts `/proc/stat`) and saving backups to `/sdcard/Download/`:

```shell
adb shell pm grant com.omeda.arc.caffeinated android.permission.DUMP
adb shell pm grant com.omeda.arc.caffeinated android.permission.READ_EXTERNAL_STORAGE
adb shell pm grant com.omeda.arc.caffeinated android.permission.WRITE_EXTERNAL_STORAGE
```

*(If `DUMP` is not granted, the CPU ring gracefully falls back to launcher process CPU usage.)*

### 3. Set as Default Home Launcher

```shell
# Android 8.1 – 9:
adb shell cmd package set-home-activity com.omeda.arc.caffeinated/com.omeda.arc.MainActivity

# Android 10+:
adb shell cmd package set-home-activity com.omeda.arc.caffeinated
```

---

## Building from Source

Requires **Flutter `3.41.9`** and **Java 17**:

```shell
flutter pub get
flutter test
flutter build apk --release --flavor github
```

Output APKs are generated in `build/app/outputs/flutter-apk/`.

---

## License

Licensed under the **GNU General Public License v3.0** — see [LICENSE](LICENSE) for details.
Built as a fork of [meddouribadis/arclauncher](https://github.com/meddouribadis/arclauncher) (originally [LTvLauncher](https://github.com/LeanBitLab/LtvLauncher) / [FLauncher](https://gitlab.com/flauncher/flauncher)).
