# Mumbai Nights 3D (Phase 1 Vertical Slice)

A playable **Godot 4.3 Mobile** Android prototype of a **Mumbai Monsoon Night** open-world 3D RPG, with **Blender 4.2**-generated PBR `.glb` assets and a custom animated wet-asphalt puddle shader.

## Included in Phase 1
- **Wet Monsoon Road Shader** (`shaders/wet_road.gdshader`): procedural puddles, animated rain ripples, lane markings & specular neon/headlight reflections
- **Blender 4.2 Procedural PBR Assets** (`assets/build_mumbai_assets.py`):
  - `kaali_peeli_taxi.glb` (iconic Mumbai black & yellow taxi)
  - `auto_rickshaw.glb` (3-wheeler auto-rickshaw)
  - `mumbai_building_a.glb` (Art-Deco heritage building + neon shopfront)
  - `mumbai_building_b.glb` (modern glass tower + rooftop crown neon)
  - `street_lamp.glb` (sodium promenade lamp post)
  - `tetrapod.glb` (Marine Drive wave breaker)
  - `palm_tree.glb`
- **Mobile Touch Controls**: virtual joystick, sprint, drag-to-orbit camera, enter/exit vehicle (`DRIVE TAXI` / `DRIVE AUTO` / `EXIT`), gas/brake/steer buttons, rain toggle
- **Playable Delivery Mission**: Pickup parcel → deliver to Colaba drop-off (`₹500` reward loop)
- **Automated APK Build**: GitHub Actions runs Blender → exports `.glb` → builds `MumbaiNights.apk` via Godot 4.3 headless
