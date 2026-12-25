# Cricket Universe — Offline 3D Android Cricket Simulation (v2.0.0 AAA Overhaul)

## Direct Android APK Download (v2.0.0)
- **Direct 1-Tap APK Download (26 MB, ARM64):** [Download cricket-universe-v2.0-arm64.apk](https://github.com/shubhamgawas4506-coder/cricket-universe/raw/v2.0.0/releases/cricket-universe-v2.0-arm64.apk)
- **Browse Release Package on GitHub:** [releases/cricket-universe-v2.0-arm64.apk](https://github.com/shubhamgawas4506-coder/cricket-universe/blob/v2.0.0/releases/cricket-universe-v2.0-arm64.apk)
- **Install Steps:** Tap download on Android (`arm64-v8a`, Android 7.0+ / API 24+), allow unknown-app install from your browser/Files app, and launch — 100% offline, zero ads, zero logins, and zero network permissions.

---

## Live Rendered Screenshots (`1280×720` OpenGL3)

| AAA 3D Main Menu | Visual Match Setup |
|---|---|
| ![Main Menu](docs/screenshots/01_aaa_main_menu.png) | ![Match Setup](docs/screenshots/02_visual_match_setup.png) |
| **Front-Facing Batter Cam + Cricket 24 Controls** | **Floodlight Night Stadium Showcase** |
| ![Gameplay HUD](docs/screenshots/03_front_batter_controls_hud.png) | ![Night Stadium](docs/screenshots/04_night_stadium_showcase.png) |

---

## Highlights Overhauled in v2.0.0
- **Multi-Angle Broadcast Camera System (`CricketCameraRig`):** Unobstructed **Front-Facing Batter Camera** (default batting view showing batter stance, footwork, helmet, and incoming ball trajectory), Behind Batter, Left-Side, Right-Side, Bowler View, TV Broadcast, Dynamic Ball Follow, Cinematic Flyover/Celebrations, 5-angle Slow-Motion Replays, and live Height/Distance/Zoom sliders.
- **Cricket 24-Inspired Mobile Touch Controls (`CricketJoystick`, `MatchHUD`):** Radial wagon-wheel directional joystick + full-screen swipe zone, curved shot buttons (**DEFEND**, **PLAY SHOT**, **LOFT SIX**, **SWEEP/SCOOP**), Footwork (`FRONT`/`BACK`), contextual `RUN`/`CANCEL`, pitch spot map + **Over/Around Wicket**, manual/auto fielding controls, Left-Handed mirror layout, Classic/Advanced presets, and adjustable sensitivity.
- **Sculpted 3D Players & Tiered Stadiums (`CharacterMeshBuilder`, `CricketStadium3D`):** Lofted anatomical meshes with spherical deltoid/elbow/knee joints, team jersey knit weave, English willow bat profile, titanium helmet grill, cross-cut mowed turf shader, smooth bilinear clay pitch shader, stepped 5-tier open bowl, pavilion, dugouts, dual Jumbotrons, Day/Evening/Night skies, and 3,000 terraced spectators.
- **Broadcast UI, Showcase Mode & Audio:** Live 3D Evening Stadium Menu backdrop, Visual Team Setup cards (`IND` vs `AUS` default, Playing XI inspector, Coin Toss modal), animated TV broadcast banners (`FOUR`, `SIX`, `WICKET`, `NO BALL`, `HALF CENTURY`, `CENTURY`, `HAT-TRICK`), 8-chapter real-engine **Showcase Mode**, and 5 independent `AudioServer` buses (`Master`, `Music`, `SFX`, `Crowd`, `Commentary`).
- **Offline Simulation & Complete Modes:** 72 teams (Men's & Women's 24 international nations + 24 global franchises across 8 leagues), Career Mode, Tournaments, Franchise Mega Auction, Team Manager, Practice Arena, Statistics, Custom Kits, and checksum-protected atomic local saves with schema migration (`user://saves/`).

---

## Verification & Documentation
- [Controls Guide](docs/CONTROLS.md)
- [Software Architecture](docs/ARCHITECTURE.md)
- [Android APK Build Guide](docs/BUILD_ANDROID.md)
- [Asset Licenses Ledger](docs/ASSET_LICENSES.md)
- [Changelog](CHANGELOG.md) | [Development Progress Tracker](PROGRESS.md) | [Audit Report](docs/AUDIT_REPORT.md)

### Run Automated Tests (`145/145` Assertions Verified)
```bash
godot4 --headless --import --path . --quit
godot4 --headless --path . -s res://tests/run_tests.gd
```
