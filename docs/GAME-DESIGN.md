# NIRMALI — FROM ZERO TO EMPIRE
## Game Design Document (Vikash ka prompt, summary)

Original realistic 3D open-world story + life/business simulation, Nirmali, Supaul, Bihar (PIN 847452).
GTA se inspired feel, lekin original code/assets/story — copy nahi.

## Vision
Ek ladka bahar kiraye ke kamre se Nirmali aata hai, kuch nahi hai. Dheere-dheere:
ghar → chai dukaan → dukaan → dhaba/hotel → car-bike showroom → business empire.
Player choice: achha leader (Nirmali develop karo) ya don (darr se raaj) — 2 endings.

## Map (sabse important)
- Asal geography: OSM roads/railway/river/ponds, Census village list (70 gaon, docs/locations.json)
- Nirmali Nagar Panchayat wards, bazaar, station, bus stand, hospital, clinics, police thana,
  school, mandir, talab/Chhath ghat, khet, har gaon ki basti aur kachchi sadak
- OSM check (26 Dec 2026): 4km mein 85 roads, sirf 2 building footprints, 20km mein 7 named places.
  Data sparse hai — OSM roads + procedural gaon generation + local jaankari milegi.
  Approximate ko exact kabhi nahi kahenge.

## Systems
- Story chapters 1-6: New Beginning, First Shop, Restaurant/Hotel, Vehicle Business,
  Real Estate Empire, Changing City (rivals, police, gangs, choices)
- Player life: walk/run/jump/sit/sleep/eat, health/hunger/stamina, phone, GPS map, wallet/bank, save/load
- Vehicles: cycle, bike, scooter, auto, e-rickshaw, car, SUV, tractor, bus, truck, ambulance,
  police jeep, train — baith kar chalana, horn, headlight, fuel, damage, buy/sell/repair/showroom
- 100,000 NPC simulation (hierarchical: paas wale full animated, door wale event simulation —
  sab ek saath render nahi honge), har NPC ka ghar, parivaar, kaam, schedule, personality, memory
- Hindi/Maithili voice dialogue, bargaining, greetings ("अरे भैया, कहाँ जा रहे हो?")
- Police wanted system, fictional gangs, territory, business management, property
- Day-night 24h cycle, sun/moon shadows, weather (baarish, kohra), festivals (Chhath, Diwali, Holi)
- Enterable interiors: ghar, dukaan, hotel, school, hospital, thana (fictional interiors)

## Tech
- Target: Godot 4.x + Blender (Windows PC), free/open-source tools
- Abhi: browser playable demo (Three.js, index.html) — phone + laptop dono par.
  Machine par Godot installed nahi hai (check 26 Dec 2026), isliye Godot build abhi nahi bana.
- Graphics presets Low/Medium/High/Ultra, chunk streaming, LOD, instancing

## Milestones
- Phase 1: Geo data + world foundation (OSM check ho gaya, locations.json ban gaya)
- Phase 2: Playable Nirmali — player, vehicles (car driving), NPC, day-night, enterable buildings
- Phase 3: Story Chapter 1 + economy (kiraya, chai dukaan, paisa, dialogue)
- Phase 4: Living city — NPC schedules, traffic, hospital, police, hotel/showroom
- Phase 5: Full region — saare 70 gaon, 100k citizen simulation
- Phase 6: Polish + Windows export

## Rules
- Feature tabhi complete jab implement + test ho jaye. Jhoothi claim nahi.
- Real logo ke ghar/interior copy nahi, sab fictional.
- Paid API/subscription bina permission nahi.
