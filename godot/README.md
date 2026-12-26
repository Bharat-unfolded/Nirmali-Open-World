# Nirmali — From Zero to Empire (Godot)

Godot 4.3 foundation build. This is Phase 2's first playable slice,
not a finished GTA-level game.

## Run (PC)
1. Install Godot 4.3+ (free): https://godotengine.org/download
2. Open Godot → Import → select `project.godot` in this folder.
3. Press F5 / Play.

## Controls
- WASD / arrows: walk, Shift: run, Space: jump/brake
- Mouse: camera (Esc releases mouse)
- E: enter/exit car, WASD drives when seated
- T: skip time 3 hours (day/night demo)

## What is in this slice
- Third-person human-proportioned character, procedural walk/run swing
- Nirmali bazaar street: 10 Hindi-sign shops, houses, temple, school,
  hospital, police thana, pond/Chhath ghat, fields, trees, street lights
- Drivable car (enter with E), headlights, speed in HUD
- 14 walking NPCs, full day/night cycle with moving sun + shadows
- Hindi HUD (Noto Sans Devanagari, OFL)

## Honest limits
- Character/world are primitives, not realistic models or textures yet
- Map is inspired layout, not GIS-accurate yet (see ../docs/locations.json)
- No interiors, missions, traffic AI, voice, or save system yet
- Windows .exe export needs Godot export templates (~1 GB download),
  not downloaded yet

## Update 2026-12-26 (v2)
- Blender character model `assets/character.glb` (+ `character.blend` source): face, hair, shirt with collar/buttons/pocket, jeans, belt, shoes with laces, watch, fingers. Knee/elbow pivots for walk/run animation.
- Real OpenStreetMap roads of Nirmali in `data/roads.json` (ODbL, centre 26.307N 86.574E, 1 unit = 20 m) drawn in game + railway line.
- Chapter 1 missions: 1) किराये का कमरा ढूँढो — yellow marker, F to talk, rent ₹200. 2) चाय दुकान वाले से मिलो — earn ₹100. Hindi HUD + dialogue.
- Controls add: F = बात करो.
