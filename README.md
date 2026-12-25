# Cricket Universe — 3D Offline Android Cricket Simulation

A native 3D offline Android cricket simulation game built in **Godot 4.8** (`arm64-v8a`, Mobile Vulkan + GLES3 fallback).

## Key Features Implemented
- **100% Offline Architecture:** No login, no backend, no ads, no internet or broad storage permissions required. All settings, teams, careers, tournaments, and match saves live locally inside `user://saves/` (`Application.persistentDataPath` equivalent).
- **Realistic 3D Cricket Grounds & Players:** Procedural 3D stadium with mowing-stripe grass shader, 30-yard circle, 22-yard pitch wear & crease shader, boundary cushions, sightscreens, 4 floodlight towers, Day/Evening/Night sky presets, GPU-instanced animated crowd, and articulated 3D cricket players (batting pads, helmet, grill, gloves, willow bat, keeper gear, team kits).
- **120 Hz Sub-Stepped Ball Physics:** Gravity, quadratic aerodynamic drag, wind vector, conventional & reverse swing, Magnus spin drift/dip, pitch surface restitution/friction (Flat, Green, Dusty, Hard, Damp), continuous swept collision detection against bat/stumps/pads, and 3D DRS Hawk-Eye trajectory projection.
- **Complete Cricket Rules Engine:** Test, ODI, T20, T10, 5-Over, 100-Ball, and Custom-Over formats; all dismissals (Bowled, Caught, LBW, Run Out, Stumped, Hit Wicket, Retired); extras (Wide, No-Ball + Free Hit, Bye, Leg-Bye); powerplays; bowler quotas; follow-on & declarations; Super Over tie-breaker; ICC Net Run Rate; full scorecards.
- **48 International Squads + 24 Franchise Teams + 10 Stadiums:** Men's and Women's teams across 24 international nations plus 8 global franchise leagues, with offline Roster Editor & JSON import/export.
- **Game Modes:** Quick Match, Career Mode (3 local save slots, Domestic -> Franchise -> International, training, milestones), Tournaments & Playoffs, Franchise Mega Auction, Team Manager, 3D Practice Drills (Batting/Bowling/Fielding), Statistics & Rankings, Kit Customization, Graphics & Performance Settings.
- **Offline Audio & Commentary:** Procedural PCM sound synthesis (`AudioStreamWAV`) for bat cracks, stump rattles, crowd cheers, and UI clicks, plus dynamic event-based commentary.

## Running Automated Tests
```bash
godot4 --headless --import --path .
godot4 --headless --path . -s res://tests/run_tests.gd
```

## Building the Standalone Android APK
See [docs/BUILD_ANDROID.md](docs/BUILD_ANDROID.md) for complete headless export, signing, and installation commands.
