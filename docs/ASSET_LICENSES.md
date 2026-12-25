# Cricket Universe — Asset License & Provenance Ledger

All visual, 3D, audio, and data assets in **Cricket Universe** are 100% original and created specifically for this project. No copyrighted models, textures, audio clips, branding, or databases from any commercial cricket title are used.

| Asset Category | Source / Method | License | Notes |
|---|---|---|---|
| Launcher Icon (`assets/icon.svg`) | Original SVG authored for project | Project Original | Vector crest with cricket stumps and seam ball |
| Anatomical 3D Player Meshes (`src/scene/players/character_mesh_builder.gd`) | Procedural `SurfaceTool` lofted `ArrayMesh` geometry + procedural jersey weave `ImageTexture` | Project Original | Sculpted torso, pelvis, tapered limbs, spherical joints, head, multi-bar grill helmet, willow bat blade, curved batting pads, shoes |
| Player Rigs & Procedural Animations (`src/scene/players/cricket_player_3d.gd`) | Procedural joint solver (`Node3D` bone hierarchy + smooth damping) | Project Original | LHB/RHB mirroring, idle breathing, bowling pace/spin jump, dive, throw, celebrations |
| 3D Stadium, Stands, Dugouts & Crowd (`src/scene/stadium/cricket_stadium_3d.gd`) | Procedural `SurfaceTool` stepped open-bowl geometry + GPU `MultiMeshInstance3D` | Project Original | Unified 5-tier concrete bowl, 360-deg roof ring, pavilion, dugouts, dual Jumbotrons, floodlights, 3,000 non-shadow-casting terraced spectators, rain particles |
| Turf & Pitch Shaders (`outfield_grass.gdshader`, `pitch_surface.gdshader`) | Original GLSL `.gdshader` files | Project Original | Cross-cut stadium mowing stripes, 30-yard oval, smooth bilinear clay loam grain, roller bands, hairline cracks & creases |
| Audio Engine & SFX (`src/core/audio/sound_and_commentary.gd`) | Procedural PCM waveform synthesis (`AudioStreamWAV`) | Project Original | Sweet-spot/loft/edge/defend bat impacts, stump rattle, glove catch, turf footsteps, umpire chimes, looping crowd ambience & menu synth music |
| UI & HUD Controls (`src/ui/`) | Godot Control theme + custom CanvasItem `_draw()` radial joystick | Project Original | Dark broadcast navy/gold aesthetic, country color crests, Showcase overlay |
| Engine Runtime (`Godot 4.8`) | Godot Engine MIT | MIT License | Standalone native ARM64 Android runtime (`arm64-v8a`) |
