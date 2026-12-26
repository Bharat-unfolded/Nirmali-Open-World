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

## Update 26 Dec 2026 (v3)
- Free CC0 models (Mint.gg, see assets/LICENSES.md): realistic young Indian man
  main character, 8 NPC types (sari woman, kurta man, old man/woman, boy, girl,
  police), realistic car (drivable), auto rickshaw, tractor, motorcycle.
  Models are static (no skeleton) — movement uses procedural bobbing/sway.
- Real Nirmali layout from Vikash's map: Madhepur-Majari Road (west),
  Nirmali-Mahua Road (NE diagonal), Kewat Tola lanes, railway station + train
  + Hanuman Temple (south), river (east), ponds, Indian Oil petrol pump,
  Harari High School, Chemistry Adda, real shop names (Bhagya Laxmi Traders,
  Nahar Traders, Sri Ram Hotel, Vansh Family Restaurant, Good Luck, CNG Store).
- Procedural textures (brick/plaster/asphalt/ground/tin/foliage/field),
  procedural sky, glow, SSAO (Forward+), ACES tonemap.

## Update 26 Dec 2026 (v4)
- Traffic: car, 2 auto, bike, tractor bazaar road par chalte hain; player saamne
  aaye to rukte hain aur horn bajate hain.
- Missions Chapter 1-2: 1) kiraye ka kamra ₹200, 2) chai dukaan kaam ₹100,
  3) saaman uthao, 4) station delivery ₹300, 5) ₹700 mein apni dukaan kharido.
- Interiors: chai dukaan aur kiraye ke kamre ke andar F dabakar jana
  (counter/bed/table/almari, light).
- Hindi voice: offline TTS lines (assets/audio/*.mp3, espeak-ng) — NPC paas
  jaane par bolte hain, mission dialogue mein bhi awaaz. Horn sound bhi hai.
- Walk animation procedural behtar: body sway, lean, bobbing (static CC0
  models mein skeleton nahi hai, haath-pair abhi nahi hilte — sach).

## v5 update (26 Dec 2026)
- Haath-pair animation: main character + kuch NPC ab sach mein Walk/Run/Idle
  animation chalate hain (Blender rig, automatic weights).
- 16 gaon naam board + sadak ke saath: Hardi, Bina, Ekma, Baruari, Bairo,
  Laukaha, Sukhpur Solhani, Baspiti, Kariho, Goth Baruari, Chain Singh Patti,
  Malhani, Laurah, Mahuwa, Sakhua, Telwa. Map bada (760x760).
- Chapter 3-4 mission: restaurant ₹2000, hotel ₹5000, bike showroom ₹8000,
  car showroom ₹15000 kharidna; business se har 30 sec aamdani; station
  delivery repeat ₹300.
- Police/gang: traffic takkar par Wanted star, police car chase + jurmana;
  aakhri mission mein gang se mukabala (F dabao).
- Save/Load: F5 save, F9 load (auto-load start par). Bank: petrol pump ATM
  par F. Phone/map: M dabao.
- Mausam: R dabao — saaf / baarish / kohra.
- Janwar: gaay, kutta, bakri ghoomte hain.
