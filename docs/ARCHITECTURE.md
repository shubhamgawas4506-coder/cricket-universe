# Cricket Universe — Software Architecture & Technical Design

## 1. Environment Evaluation & Engine Selection

### Technology Stack Decision
- **Preferred Stack Requested:** Unity 6 LTS (C#, URP, IL2CPP ARM64).
- **Environment Limitation:** Unity Hub and Unity Editor are not installed in this Linux headless build environment, and Unity batchmode Android compilation requires an authenticated Unity license (`.ulf`) and Unity Android/IL2CPP/NDK modules that cannot be activated without interactive Unity account credentials.
- **Evaluated Alternative:** **Godot Engine 4.8.stable** (`Godot_v4.8-stable_linux.x86_64`) paired with official Android export templates (`4.8.stable`), Android SDK (API 34/35/36, Build-Tools 35.0.0), OpenJDK 21, and `apksigner`.
- **Why Godot 4.8 Meets All Non-Negotiable Requirements:**
  - Compiles **native standalone Android ARM64 APKs** (`arm64-v8a`) with zero internet/network/storage permissions.
  - Supports **real-time 3D PBR rendering** (Vulkan Mobile with automatic OpenGL ES 3.0 fallback), dynamic shadows, custom shaders, procedural/skeleton-driven 3D animations, and 120 Hz fixed physics timestep.
  - Runs the exact same pure simulation code in headless CLI automated tests (`godot4 --headless`) and on Android hardware.
  - **Zero downgrade:** Full native 3D game engine — not a 2D game, website, PWA, or WebView wrapper.

---

## 2. Coordinate System & Scale (World Space)

All 3D gameplay uses real-world cricket metric dimensions (`1 unit = 1 meter`):

- **Origin `(0, 0, 0)`:** Center of the 22-yard cricket pitch at ground level.
- **Pitch Axis (`Z`):**
  - Striker's stumps: `z = +10.06 m`
  - Striker's popping crease: `z = +8.84 m` (1.22 m in front of stumps)
  - Bowling crease (striker end): `z = +10.06 m`
  - Bowler's stumps: `z = -10.06 m`
  - Bowler's popping crease: `z = -8.84 m`
  - Return creases: `x = ±1.32 m`
  - Pitch width: `3.05 m` (`x ∈ [-1.525, +1.525]`), total strip length `22.56 m` (`z ∈ [-11.28, +11.28]`).
- **Stumps (`0.711 m` tall, `0.2286 m` total width):**
  - 3 cylindrical stumps at `x ∈ {-0.095, 0.0, +0.095}`, radius `0.019 m`, height `0.711 m`, topped by 2 wooden bails.
- **Inner Circle (Fielding Restriction Ring):** `27.43 m` (30 yards) radius centered on the two sets of stumps (stadium oval shape).
- **Boundary Rope:** Configurable per stadium (`62 m` to `74 m` radius ellipse/circle).

---

## 3. Modular Layer Separation

```
cricket-universe/
├── src/
│   ├── core/                     # 100% Rendering-Independent Simulation & Data
│   │   ├── data/                 # Data schemas, WorldDatabase, TeamData, PlayerData
│   │   ├── rules/                # CricketRulesEngine, MatchState, MatchFormat, DeliveryEvent
│   │   ├── physics/              # BallPhysicsEngine (120Hz sub-stepped), FieldEngine, PitchConditions
│   │   ├── ai/                   # Utility AI for Batsmen, Bowlers, Captains, Fielders (5 difficulties)
│   │   ├── modes/                # TournamentEngine, AuctionEngine, CareerEngine, MatchSimulator
│   │   ├── storage/              # LocalStorageManager (atomic save, .bak recovery, checksum, schema migration)
│   │   └── audio/                # SoundAndCommentary (PCM WAV synthesis, 5 AudioServer buses, dynamic commentary)
│   ├── scene/                    # 3D Presentation & Interactive Gameplay Layer
│   │   ├── stadium/              # CricketStadium3D, outfield_grass.gdshader, pitch_surface.gdshader
│   │   ├── players/              # CharacterMeshBuilder (SurfaceTool lofted anatomy), CricketPlayer3D
│   │   ├── ball/                 # CricketBall3D, seam rotation, trajectory marker
│   │   ├── camera/               # CricketCameraRig (Front-Facing default, Side Left/Right, Broadcast, Replay, Cinematics)
│   │   ├── match_3d_world.gd     # Orchestrates ball-by-ball loop, physics, animations, slow-mo replays, DRS
│   │   ├── showcase_director.gd  # 8-chapter interactive real-engine Showcase Mode
│   │   └── main_boot.gd          # Boot sequence, Menu music, settings & Android back-button handler
│   └── ui/                       # Touch-First Landscape Mobile UI
│       ├── theme/                # Dark broadcast gold/emerald theme & card primitives
│       ├── menus/                # MenuShell (Live 3D stadium + Hero backdrop), QuickMatchPanel, Career, Tournaments, Auction, Settings
│       └── hud/                  # CricketJoystick (radial wagon wheel), MatchHUD (Broadcast scorebug, pop banners, Replay/Camera modals)
├── data/                         # Bundled team/stadium schemas (72 teams, 10 stadiums)
├── tests/                        # Automated headless GDScript test suites (145 assertions)
├── releases/                     # Versioned release APK artifacts (excluded from .pck via export_presets.cfg)
└── docs/                         # Architecture, Controls, Build Guide, Asset Licenses, Audit Report, Screenshots
```

### Strict Dependency Rule
`src/core/*` NEVER imports or instantiates `Node3D`, `MeshInstance3D`, or UI `Control` classes. Every rules calculation, physics trajectory step, AI decision, tournament schedule, auction round, and save file operation executes deterministically in pure GDScript (`RefCounted` / `Object`), making automated testing fast and verifiable.

---

## 4. Physics & Simulation Design

- **Fixed Timestep:** `120 Hz` (`dt = 1/120 s`), sub-stepped up to `2x` (`240 Hz` effective during bat-zone crossing) with **swept line-segment vs oriented box/capsule intersection** so a 155 km/h delivery (`43 m/s` -> `0.18 m/substep`) can NEVER tunnel through the bat blade (`0.108 m` wide, `0.068 m` thick) or stumps.
- **Aerodynamics:**
  - Gravity: `g = -9.81 m/s²`
  - Quadratic aerodynamic drag (`F_d = -0.5 * rho * Cd * A * |v| * v`), scaling with air density and wind vector.
  - Swing (lateral aerodynamic force before bounce): conventional swing (condition-dependent + shiny-side orientation) + reverse swing at older ball wear (`overs > 25`) + speed window.
  - Magnus Force (drift & dip): `F_m = k_m * (omega × v)` giving real drift in flight and sharp dip on top-spinners / slower balls!
- **Pitch Interaction:**
  - Restitution (`e`), surface friction (`mu`), seam deviation jitter, and spin turn torque depend on **Pitch Type** (Flat, Green, Dusty/Spin, Hard/Bouncy, Damp/Wet), **Pitch Wear** (increases over innings/days), and **Ball Age** (hard new seam vs soft scuffed ball).
- **Bat-Ball Collision:**
  - Computes impact offset on bat face (sweet spot, toe, top-edge, outside/inside edge), relative velocity in bat local frame, bat swing plane impulse, restitution scaled by timing quality and player `power`/`batting_technique`, and realistic edge deflection angles toward slips/keeper!

---

## 5. Local Offline Storage Architecture

- Root save location: `user://saves/` (on Android: `/data/data/com.cricketuniverse.game/files/saves/`, requiring **zero** Android storage permissions).
- **Atomic Writes:** Write to `<file>.tmp`, compute FNV-1a/SHA-256 checksum header + `schema_version`, flush/close, move existing `<file>.json` to `<file>.bak`, rename `<file>.tmp` to `<file>.json`.
- **Corruption Recovery:** If primary JSON fails checksum or JSON parsing, automatically falls back to `<file>.bak` and logs recovery state; if both fail, repairs cleanly from bundled defaults without crashing.
- **Save Export/Import:** Uses OS file dialog / Android storage access / JSON clipboard-friendly file export inside `user://exports/` and Android `DisplayServer.file_dialog_show` when supported, with clear offline backup notice.
