# Changelog

All notable changes to **Cricket Universe** are documented in this file.

## [2.0.0] — AAA Sports Broadcast Overhaul
### Added
- **Multi-Angle Camera System (`CricketCameraRig`):**
  - **Front-Facing Batter Camera** (new default batting view) positioned on the batter's open side clear of bowler and non-striker occlusion, framing stance, helmet, footwork, and incoming ball trajectory.
  - Complete angle switching across Behind Batter, Left-Side, Right-Side, Bowler View, TV Broadcast, Dynamic Ball Follow, Cinematic Flyover/Walkout/Celebrations/Milestones, 5 Multi-Angle Slow-Motion Replay cameras, and DRS Hawk-Eye orbit.
  - Live user sliders in Match Camera Modal for Height, Distance, and Telephoto Zoom adjustments.
- **Cricket 24-Inspired Mobile Controls (`CricketJoystick`, `MatchHUD`):**
  - Responsive radial wagon-wheel directional joystick with configurable sensitivity, sweep/swipe input support, Left-Handed layout swap, and Classic / Advanced presets.
  - Curved action cluster: **DEFEND**, **PLAY SHOT**, **LOFT SIX**, **SWEEP / SCOOP**, **FRONT / BACK FOOT**, real-time **Timing Meter** with feedback labels (`EARLY`, `GOOD`, `PERFECT`, `LATE`), and contextual **RUN / CANCEL** buttons.
  - Bowling pitch-landing map with quick length chips (`Yrk`, `Full`, `Good`, `Shrt`), **Over / Around Wicket** selector, delivery variations, and pace/accuracy meter.
  - Optional **Manual Fielding** joystick + Switch Fielder + Dive controls.
- **Sculpted Anatomical 3D Players (`CharacterMeshBuilder`, `CricketPlayer3D`):**
  - Smooth lofted anatomical torso, pelvis, limbs, head, facial features, beards/ponytails, spherical deltoid/elbow/knee joints, woven team jersey textures, English willow bat geometry, contoured pads, and multi-bar titanium helmet grill.
- **Procedural Tiered Stadium & Shaders (`CricketStadium3D`, `outfield_grass.gdshader`, `pitch_surface.gdshader`):**
  - Cross-cut mowing turf shader with subtle roller wear and clean 30-yard oval.
  - Smooth bilinear soil clay pitch shader with cracks, creases, and bowler footmarks.
  - Stepped 5-tier open seating bowl, 360-degree cantilevered roof canopy, Members Pavilion, dugouts, dual electronic Jumbotrons, boundary rope ribbons, LED perimeter cushions, and 3,000 non-shadow-casting terraced spectators.
- **AAA Main Menu, Visual Match Setup & Showcase Mode (`MenuShell`, `QuickMatchPanel`, `ShowcaseDirector`):**
  - Real-time 3D Evening Floodlight Stadium + Sculpted Hero Batter menu backdrop with Broadcast card mosaic, **Continue Match**, **Credits**, and Android back-button support.
  - Visual Match Setup with team color crests, BAT/BOWL/OVR cards (defaulting to India vs Australia), format chips, Stadium info preview, Playing XI inspector modal, and center-wicket Coin Toss presentation.
  - Dedicated 8-chapter interactive **Showcase Mode** demonstrating all live game systems.
- **Audio & Storage:**
  - Independent `Master`, `Music`, `SFX`, `Crowd`, and `Commentary` audio buses with shot-specific bat impacts (`SWEET`, `LOFT`, `EDGE`, `DEFEND`), leather glove catch, footsteps, umpire calls, crowd bed loop, and menu synth music.
  - Backward-compatible settings schema migration in `LocalStorageManager`.

### Fixed
- Resolved critical `0/8` collapse bug caused by premature one-substep bat collision locking in `Match3DWorld` and tuned `MatchSimulator` / `BallPhysicsEngine` / `FieldEngine` / `CricketAI` for realistic 5-Over and T20 match scores.
- Fixed non-striker placement and live 3D AI batting/running behaviors.
- Fixed `DeliveryEvent.ball_speed_kmh` binding in post-delivery broadcast banners.

## [1.0.0] — Initial Offline Functional Release
- Core rules engine, 120 Hz sub-stepped ball physics, 72 international & franchise squads, Career Mode, Tournaments, Franchise Auctions, Team Manager, Practice Mode, LocalStorageManager, and first ARM64 Android APK (`cricket-universe-v1.0-arm64.apk`).
