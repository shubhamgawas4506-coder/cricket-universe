# Cricket Universe — Phase 1 Technical Audit & Architecture Assessment

## 1. Engine & Build Pipeline Assessment
- **Current Engine:** Godot `4.8.stable` (`mobile` Vulkan with OpenGL ES 3.0 fallback).
- **Android Build:** Verified ARM64 APK export (`build/android/cricket-universe-v1.0-arm64.apk`) using official export templates, `apksigner` v2/v3, and `aapt2`.
- **GitHub Verification:** Remote `origin` points to `https://github.com/shubhamgawas4506-coder/cricket-universe.git`, authenticated via `gh`. Working branch `feat/aaa-overhaul` created from `main` to preserve history.
- **Migration Decision:** Stay on **Godot 4.8.stable**. Unity 6 LTS requires interactive license/account activation unavailable in this environment; Godot 4.8 natively supports procedural PBR `ArrayMesh`/`SurfaceTool` sculpted anatomy, skeletal joint hierarchies, custom GLSL shaders, multi-camera viewports, and direct Android ARM64 builds without sacrificing performance or offline reliability.

---

## 2. Critical Bugs & Gameplay Defects Identified

| ID | Area | Root Cause | Impact |
|---|---|---|---|
| **BUG-01** | `match_3d_world.gd` (`_process_ball_in_flight`) | `bat_checked_this_ball = true` locked on the first substep with `pos.z >= 8.2`, while the bat blade center is around `z = 9.02` (`reach_dist = 0.82 > 0.72`). | **Causes `0/8` after 3.4 overs!** Almost every user swing fails the broad-phase check early, locking out contact and letting the ball strike pads/stumps for Bowled/LBW. |
| **BUG-02** | `match_3d_world.gd` (Bat timing & window) | Timing peak at `z = 7.8` misaligned with bat blade (`z = 9.0`); no continuous swept bat-ball check across the full hitting corridor `[7.8, 9.6]`; no automatic defensive safety on Beginner/Amateur. | Unforgiving miss rate on mobile touchscreens. |
| **BUG-03** | `match_3d_world.gd` (AI running between wickets) | `user_running_requested` was only enabled when `is_user_batting()`, so AI batters in live 3D never ran singles/doubles/triples! | AI could only score 0, 4, or 6 in live play. |
| **BUG-04** | `match_3d_world.gd` (LBW hitbox) | Pad collision box checked `absf(x - striker_x * 0.2) <= 0.20` without checking shot-edge deflection or accurate leg capsule separation. | Excessively frequent LBW dismissals. |
| **BUG-05** | `cricket_stadium_3d.gd` + `outfield_grass.gdshader` | Oversized concentric `fract(length(world_pos.xz) * 0.11)` bullseye grass stripes; 28x3 unbatched `BoxMesh` stadium walls; 1600 unculled capsule crowd meshes. | Artificial prototype look + heavy draw-call & fill-rate overhead on mobile GPUs. |
| **BUG-06** | `cricket_player_3d.gd` | Raw `BoxMesh`/`CapsuleMesh` limbs, featureless `SphereMesh` head, stiff linear pose interpolation, missing facial geometry, jerseys without stripes/collar/number, no smooth running/dive/follow-through arcs. | Unfinished prototype character appearance. |
| **BUG-07** | `cricket_camera_rig.gd` | Single far static `BROADCAST` camera (`z = -22.5`), no **Front-Facing Batter Camera**, no Left/Right side cams, no cinematic walkouts/toss/celebrations, no camera height/distance/zoom tuning. | Distant, unengaging gameplay view. |
| **BUG-08** | `menu_shell.gd` & `match_hud.gd` | Admin-dashboard sidebar + dropdown grid in menus; 3x3 rectangular button grid in gameplay instead of Cricket 24 circular directional joystick + primary/loft/defend controls + pitch targeting & broadcast overlays. | Non-commercial UI feel and awkward mobile ergonomics. |

---

## 3. Preserved Working Systems
- `src/core/rules/` (`CricketRulesEngine`, `MatchFormat`, `InningsState`, `MatchState`, `DeliveryEvent`) — 100% solid laws engine.
- `src/core/physics/` (`BallPhysicsEngine`, `PitchConditions`, `FieldEngine`) — strong 120 Hz ballistic core to extend with fixed contact window & edge/seam polish.
- `src/core/data/` (`WorldDatabase` with 48 international + 24 franchise teams + 10 stadiums) and `src/core/modes/` (`TournamentEngine`, `AuctionEngine`, `CareerEngine`, `MatchSimulator`) and `src/core/storage/` (`LocalStorageManager` atomic + checksum + `.bak`).
