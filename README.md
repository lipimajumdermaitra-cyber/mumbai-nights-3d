# Mumbai Open World — Mumbai Nights 3D

A playable **Godot 4.3 Mobile** Android open-world 3D game set in Mumbai, optimized for **Snapdragon 680 / Adreno 610**, featuring **Blender 4.2**-generated PBR `.glb` assets, dynamic time-of-day, monsoon weather, animated Arabian Sea waves, AI traffic, ambient NPCs, and procedural audio.

## Districts & Landmarks
- **Marine Drive & Queen's Necklace** — Wet monsoon arterial, promenade railings, tetrapods, coastal palms, streetlamps & BEST bus stops
- **Colaba & Gateway of India** — Indo-Saracenic arch landmark, plaza, heritage buildings & street stalls
- **Fort / CST Heritage District** — Victorian Gothic sandstone blocks with colonnades & domes
- **Bandra-Worli Sea Link** — Cable-stayed bridge landmark with A-frame pylons & fanned stay cables
- **Worli Commercial District** — Luxury high-rises with glass balconies & office towers
- **Dharavi-Inspired Market Lane** — Narrow chawl buildings, tin awnings & roadside chai stalls
- **Juhu Beach** — Golden sand shoreline with palm groves & animated ocean surf

## Asset Pipeline (`assets/build_mumbai_assets.py`)
Generates **18 `.glb` PBR models** via Blender 4.2 headless:
- **Vehicles**: `kaali_peeli_taxi.glb`, `auto_rickshaw.glb`, `best_bus.glb`, `motorcycle.glb`
- **Architecture & Landmarks**: `mumbai_building_a..e.glb`, `gateway_of_india.glb`
- **Street Furniture & Nature**: `street_lamp.glb`, `tetrapod.glb`, `palm_tree.glb`, `roadside_tree.glb`, `bus_stop.glb`, `sea_railing.glb`, `street_stall.glb`, `traffic_signal.glb`

## Core Systems (`scripts/`)
- `world_builder.gd` — Multi-district deterministic chunk streaming & distance culling
- `player.gd` — Articulated rigged human character (Idle/Walk/Run/Sprint/Jump/Fall/Land/Crouch/Interact) + `SpringArm3D` collision-avoiding camera + cinematic mode
- `vehicle.gd` — Drivable Taxi, Auto-Rickshaw & Commuter Bike with `SpringArm3D` chase cam & speed FOV
- `time_weather.gd` — 6-phase Time of Day (Sunrise/Morning/Afternoon/Golden/Dusk/Night) + 4-level Weather (Clear/Drizzle/Monsoon/Storm)
- `traffic_ai.gd` — Ambient lane-following traffic yielding at signals & to the player
- `npc_manager.gd` — Distance-simulated pedestrians, vendors & traffic police
- `audio_manager.gd` — Procedural rain, ocean surf, engine hum, footsteps, horn & chimes
- `save_manager.gd` — JSON save/load (`user://mumbai_save.json`)
- `hud.gd` — Responsive Android touch UI, joystick, Run/Jump/Crouch/Act/Horn, Pause & Settings menu (`LOW`/`MED`/`HIGH` presets, sensitivity, camera distance)

## Shaders (`shaders/`)
- `wet_road.gdshader` — Dynamic wetness puddles, animated rain ripples, lane markings & curb AO
- `hdri_sky.gdshader` — Dynamic day/dusk/night sky with storm clouds, sun & moon
- `ocean_water.gdshader` — Animated Arabian Sea waves & shoreline foam
- `wind_foliage.gdshader` — Lightweight vertex wind sway
- `building_pbr.gdshader` & `volumetric_beam.gdshader`

## Build Instructions (Automated APK)
Push to `main` (or trigger manually in GitHub Actions) to run `.github/workflows/build-apk.yml`:
1. Blender 4.2.3 generates all 18 `.glb` assets into `assets/models/`.
2. Godot 4.3 headless imports the project and exports `build/MumbaiNights.apk` (`arm64-v8a`, Mobile renderer).
