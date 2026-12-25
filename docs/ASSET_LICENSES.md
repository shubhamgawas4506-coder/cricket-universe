# Cricket Universe — Asset License & Provenance Ledger

All visual, 3D, audio, and data assets in **Cricket Universe** are 100% original and created specifically for this project. No copyrighted models, textures, audio clips, or databases from any commercial cricket game are used.

| Asset Category | Source / Method | License | Notes |
|---|---|---|---|
| Launcher Icon (`assets/icon.svg`) | Original SVG authored for project | Project Original (MIT/Proprietary to project) | Vector crest with stumps and leather ball |
| 3D Stadium, Pitch, Outfield, Stands, Floodlights | Procedural `ArrayMesh` / `SurfaceTool` / CSG & custom GLSL shaders | Project Original | Built in `src/scene/stadium/` |
| 3D Articulated Players, Bats, Helmets, Pads, Gloves, Stumps | Procedural skeletal `Node3D` bone hierarchy + mesh primitives + team kit materials | Project Original | Built in `src/scene/players/` |
| 3D Cricket Ball & Seam Textures | Procedural `ShaderMaterial` / PBR materials | Project Original | Supports Red, White, Pink balls + dynamic wear |
| Outfield & Pitch Shaders | Original GLSL `.gdshader` files | Project Original | Mowing stripes, pitch cracks/roughness, crowd animation |
| Audio / Sound Effects | Procedural PCM waveform synthesizer (`AudioStreamWAV`) | Project Original | Bat hit wood crack, leather catch, stump rattle, crowd cheer/roar, umpire whistle/chime |
| Teams, Players, Competitions | Original fictional squads & original league names modeled on global cricket formats | Project Original | Stored in `data/*.json`, editable offline |
