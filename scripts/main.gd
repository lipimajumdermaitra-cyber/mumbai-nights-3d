extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const VehicleScript = preload("res://scripts/vehicle.gd")
const HudScript = preload("res://scripts/hud.gd")
const WetRoadShader = preload("res://shaders/wet_road.gdshader")
const HdriSkyShader = preload("res://shaders/hdri_sky.gdshader")
const VolumetricBeamShader = preload("res://shaders/volumetric_beam.gdshader")
const BuildingPbrShader = preload("res://shaders/building_pbr.gdshader")

var player: CharacterBody3D
var vehicles: Array[CharacterBody3D] = []
var active_vehicle: CharacterBody3D = null
var hud: CanvasLayer
var rain_particles: GPUParticles3D
var splash_particles: GPUParticles3D
var moon_light: DirectionalLight3D
var world_env: Environment
var rain_on: bool = true
var low_gfx: bool = false
var fps_timer: float = 0.0

var cash: int = 0
var mission_stage: int = 0 # 0 = pickup, 1 = dropoff
var pickup_pos := Vector3(-4.0, 0.0, 34.0)
var dropoff_pos := Vector3(4.5, 0.0, -96.0)
var marker_mesh: MeshInstance3D


func _ready() -> void:
	_setup_environment()
	_build_ground_and_sea()
	_build_city_slice()
	_build_sea_link_landmark()
	_build_rain_and_splashes()
	_spawn_vehicles()
	_spawn_player()
	_build_mission_marker()
	_setup_hud()


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = HdriSkyShader
	sky.sky_material = sky_mat
	env.sky = sky

	# Atmospheric bounce + ACES + Cinematic Color Grading
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.78
	env.glow_bloom = 0.26
	env.glow_hdr_threshold = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.12, 0.22)
	env.fog_density = 0.0048
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.18

	var we := WorldEnvironment.new()
	we.environment = env
	world_env = env
	add_child(we)

	# Fast single-split soft moonlight shadow tuned for Snapdragon 680 (Adreno 610)
	moon_light = DirectionalLight3D.new()
	moon_light.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	moon_light.light_color = Color(0.56, 0.72, 1.0)
	moon_light.light_energy = 0.88
	moon_light.shadow_enabled = true
	moon_light.shadow_blur = 1.2
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon_light.directional_shadow_max_distance = 52.0
	add_child(moon_light)

	# Mobile-friendly real-time reflection probe (RT-style wet road & car-paint reflections)
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0.0, 8.0, 0.0)
	probe.size = Vector3(95.0, 48.0, 260.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 1.15
	probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	add_child(probe)


func _load_glb(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is PackedScene:
			return res.instantiate()
	return null


func _make_static_box(pos: Vector3, size: Vector3, mat: Material = null) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	if mat != null:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		sb.add_child(mi)
	add_child(sb)
	return sb


func _build_ground_and_sea() -> void:
	# Expanded 340m Marine Drive wet monsoon avenue with procedural normal/roughness/AO shader
	var road_mat := ShaderMaterial.new()
	road_mat.shader = WetRoadShader
	var road := _make_static_box(Vector3(0, -0.25, 0), Vector3(24.0, 0.5, 340.0), road_mat)
	road.name = "MainRoad"

	# Procedural PBR concrete sidewalks with wet noise, normal bump, roughness & AO seams
	var walk_mat := ShaderMaterial.new()
	walk_mat.shader = BuildingPbrShader
	walk_mat.set_shader_parameter("base_color", Color(0.18, 0.19, 0.21))
	walk_mat.set_shader_parameter("wet_roughness", 0.30)
	_make_static_box(Vector3(19.5, -0.15, 0), Vector3(15.0, 0.7, 340.0), walk_mat)
	_make_static_box(Vector3(-16.0, -0.15, 0), Vector3(8.0, 0.7, 340.0), walk_mat)

	# Marine Drive sea wall
	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = BuildingPbrShader
	wall_mat.set_shader_parameter("base_color", Color(0.22, 0.23, 0.25))
	wall_mat.set_shader_parameter("wet_roughness", 0.42)
	_make_static_box(Vector3(-20.2, 0.65, 0), Vector3(0.8, 1.3, 340.0), wall_mat)

	# Arabian Sea plane
	var sea := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(280.0, 460.0)
	sea.mesh = sp
	sea.position = Vector3(-160.0, -0.95, 0)
	var sea_mat := StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.015, 0.055, 0.11)
	sea_mat.roughness = 0.06
	sea_mat.metallic = 0.72
	sea.material_override = sea_mat
	add_child(sea)


func _add_volumetric_cone(parent_pos: Vector3, color: Color, height: float = 6.2, top_r: float = 0.28, bot_r: float = 3.2, inten: float = 0.18) -> void:
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = 16
	cone.mesh = cm
	cone.position = parent_pos + Vector3(0, -height * 0.5, 0)
	var bm := ShaderMaterial.new()
	bm.shader = VolumetricBeamShader
	bm.set_shader_parameter("beam_color", color)
	bm.set_shader_parameter("intensity", inten)
	cone.material_override = bm
	add_child(cone)


func _build_city_slice() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404

	# East side: Art-Deco heritage & modern glass skyline (emissive neon + windows, zero extra light cost)
	for i in range(14):
		var z := -144.0 + i * 22.0
		var glb_path := "res://assets/models/mumbai_building_a.glb" if i % 2 == 0 else "res://assets/models/mumbai_building_b.glb"
		var bldg := _load_glb(glb_path)
		if bldg != null:
			bldg.position = Vector3(24.0 + rng.randf_range(0.0, 2.0), 0.2, z)
			bldg.rotation_degrees = Vector3(0, -90.0, 0)
			add_child(bldg)
		# Sparse background skyline silhouette for depth
		if i % 3 == 1:
			var bg_t := _load_glb("res://assets/models/mumbai_building_b.glb")
			if bg_t != null:
				bg_t.position = Vector3(45.0 + rng.randf_range(0.0, 5.0), 0.2, z + rng.randf_range(-4.0, 4.0))
				bg_t.scale = Vector3(1.15, rng.randf_range(1.15, 1.55), 1.15)
				bg_t.rotation_degrees = Vector3(0, -90.0, 0)
				add_child(bg_t)

	# BEST bus stops along east sidewalk
	for z in [-84.0, -12.0, 60.0]:
		var stop := _load_glb("res://assets/models/bus_stop.glb")
		if stop != null:
			stop.position = Vector3(14.5, 0.2, z)
			stop.rotation_degrees = Vector3(0, -90.0, 0)
			add_child(stop)

	# Streetlamps + volumetric cones; OmniLights only every 48m for smooth SD680 cluster perf
	for z in range(-144, 150, 24):
		for side in [-1, 1]:
			var lamp := _load_glb("res://assets/models/street_lamp.glb")
			var lx := -12.6 if side == -1 else 12.6
			if lamp != null:
				lamp.position = Vector3(lx, 0.15, float(z))
				lamp.rotation_degrees = Vector3(0, 90.0 if side == -1 else -90.0, 0)
				add_child(lamp)
			var light_pos := Vector3(lx + (1.4 if side == -1 else -1.4), 5.85, float(z))
			if abs(z) % 48 == 0:
				var ol := OmniLight3D.new()
				ol.position = light_pos
				ol.light_color = Color(1.0, 0.72, 0.28)
				ol.light_energy = 4.0
				ol.omni_range = 24.0
				add_child(ol)
			_add_volumetric_cone(light_pos, Color(1.0, 0.72, 0.30), 5.8, 0.26, 3.0, 0.14)

	# Marine Drive promenade railings & tetrapods (spaced for smooth mobile draw calls)
	for z in range(-144, 148, 12):
		var rail := _load_glb("res://assets/models/sea_railing.glb")
		if rail != null:
			rail.position = Vector3(-19.5, 0.2, float(z))
			rail.rotation_degrees = Vector3(0, 90.0, 0)
			add_child(rail)

	for i in range(24):
		var tp := _load_glb("res://assets/models/tetrapod.glb")
		if tp != null:
			tp.position = Vector3(-22.2 - rng.randf_range(0.0, 2.2), -0.4, -145.0 + i * 12.5)
			tp.rotation_degrees = Vector3(rng.randf_range(-18, 18), rng.randf_range(0, 360), rng.randf_range(-18, 18))
			add_child(tp)

	# Coastal palm trees along the promenade
	for z in range(-136, 140, 28):
		var palm := _load_glb("res://assets/models/palm_tree.glb")
		if palm != null:
			palm.position = Vector3(-16.2, 0.2, float(z))
			palm.rotation_degrees = Vector3(0, rng.randf_range(0, 360), 0)
			add_child(palm)


func _build_sea_link_landmark() -> void:
	# Distant iconic Bandra-Worli Sea Link silhouette & glowing Queen's Necklace bay curve
	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.26, 0.28, 0.34)
	pylon_mat.roughness = 0.55

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.88, 0.92, 1.0)
	cable_mat.emission_enabled = true
	cable_mat.emission = Color(0.75, 0.88, 1.0)
	cable_mat.emission_energy_multiplier = 3.2

	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(8.0, 1.4, 260.0)
	deck.mesh = dm
	deck.position = Vector3(-92.0, 7.5, -35.0)
	deck.material_override = pylon_mat
	add_child(deck)

	for pz in [-85.0, 15.0]:
		var pylon := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(3.2, 46.0, 4.2)
		pylon.mesh = pm
		pylon.position = Vector3(-92.0, 22.0, pz)
		pylon.material_override = pylon_mat
		add_child(pylon)
		for side in [-1, 1]:
			var cable := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.28, 0.28, 42.0)
			cable.mesh = cm
			cable.position = Vector3(-92.0, 24.0, pz + side * 20.0)
			cable.rotation_degrees = Vector3(side * 42.0, 0.0, 0.0)
			cable.material_override = cable_mat
			add_child(cable)

	# Glowing Queen's Necklace curve of distant amber beads along the northern bay
	var bead_mat := StandardMaterial3D.new()
	bead_mat.emission_enabled = true
	bead_mat.emission = Color(1.0, 0.72, 0.24)
	bead_mat.emission_energy_multiplier = 6.5
	for i in range(18):
		var t := float(i) / 17.0
		var ang := lerpf(0.0, 1.15, t)
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.85
		sm.height = 1.7
		b.mesh = sm
		b.position = Vector3(-18.0 - sin(ang) * 95.0, 2.8, -162.0 - (1.0 - cos(ang)) * 38.0)
		b.material_override = bead_mat
		add_child(b)


func _build_rain_and_splashes() -> void:
	# Mobile-tuned monsoon rain streaks (450 crisp streaks, 4x less overdraw)
	rain_particles = GPUParticles3D.new()
	rain_particles.amount = 450
	rain_particles.lifetime = 0.85
	rain_particles.preprocess = 0.8
	rain_particles.visibility_aabb = AABB(Vector3(-28, -15, -28), Vector3(56, 34, 56))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22.0, 1.0, 22.0)
	pm.direction = Vector3(0.10, -1.0, 0.0)
	pm.spread = 4.0
	pm.initial_velocity_min = 26.0
	pm.initial_velocity_max = 32.0
	rain_particles.process_material = pm

	var streak := BoxMesh.new()
	streak.size = Vector3(0.026, 1.15, 0.026)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.76, 0.86, 1.0, 0.42)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = sm
	rain_particles.draw_pass_1 = streak
	rain_particles.position = Vector3(0, 18.0, 0)
	add_child(rain_particles)

	# Lightweight ground rain splash particles
	splash_particles = GPUParticles3D.new()
	splash_particles.amount = 110
	splash_particles.lifetime = 0.40
	splash_particles.visibility_aabb = AABB(Vector3(-22, -2, -22), Vector3(44, 6, 44))
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(18.0, 0.2, 18.0)
	spm.direction = Vector3(0, 1, 0)
	spm.spread = 55.0
	spm.initial_velocity_min = 1.2
	spm.initial_velocity_max = 2.6
	spm.gravity = Vector3(0, -6.5, 0)
	splash_particles.process_material = spm

	var drop := BoxMesh.new()
	drop.size = Vector3(0.07, 0.07, 0.07)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.85, 0.92, 1.0, 0.36)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dm
	splash_particles.draw_pass_1 = drop
	splash_particles.position = Vector3(0, 0.12, 0)
	add_child(splash_particles)


func _spawn_vehicle_unit(glb_path: String, vname: String, pos: Vector3, max_spd: float, col_size: Vector3) -> CharacterBody3D:
	var v := VehicleScript.new()
	v.vehicle_name = vname
	v.max_speed = max_spd
	v.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = col_size
	cs.shape = bs
	cs.position = Vector3(0, col_size.y * 0.5, 0)
	v.add_child(cs)

	var model := _load_glb(glb_path)
	if model != null:
		model.rotation_degrees = Vector3(0, 180.0, 0)
		v.add_child(model)

	# Dual headlight SpotLight3Ds + soft volumetric headlight cones
	for sx in [-0.58, 0.58]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(sx, 0.78, col_size.z * 0.5 + 0.1)
		spot.rotation_degrees = Vector3(-8.0, 180.0, 0.0)
		spot.light_color = Color(1.0, 0.90, 0.66)
		spot.light_energy = 8.5
		spot.spot_range = 38.0
		spot.spot_angle = 36.0
		v.add_child(spot)

	add_child(v)
	vehicles.append(v)
	return v


func _spawn_vehicles() -> void:
	_spawn_vehicle_unit("res://assets/models/kaali_peeli_taxi.glb", "Kaali-Peeli Taxi", Vector3(-4.0, 0.2, 6.0), 28.0, Vector3(1.8, 1.6, 4.2))
	_spawn_vehicle_unit("res://assets/models/auto_rickshaw.glb", "Auto-Rickshaw", Vector3(4.5, 0.2, 12.0), 20.0, Vector3(1.4, 1.7, 2.5))


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.position = Vector3(0.0, 0.2, 0.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0, 0.85, 0)
	player.add_child(cs)
	add_child(player)


func _build_mission_marker() -> void:
	marker_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.8
	cyl.bottom_radius = 1.8
	cyl.height = 7.0
	marker_mesh.mesh = cyl
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1.0, 0.72, 0.14, 0.32)
	mm.emission_enabled = true
	mm.emission = Color(1.0, 0.70, 0.10)
	mm.emission_energy_multiplier = 3.0
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	marker_mesh.material_override = mm
	marker_mesh.position = pickup_pos + Vector3(0, 3.5, 0)
	add_child(marker_mesh)


func _setup_hud() -> void:
	hud = HudScript.new()
	hud.on_look_delta = func(dx, dy): player.rotate_camera(dx, dy)
	hud.enter_exit_pressed.connect(_on_enter_exit)
	hud.rain_toggle_pressed.connect(_on_toggle_rain)
	hud.gfx_toggle_pressed.connect(_on_toggle_gfx)
	hud.sprint_changed.connect(func(a): player.sprint_active = a)
	add_child(hud)
	hud.set_cash(cash)


func _on_toggle_gfx() -> void:
	low_gfx = not low_gfx
	get_viewport().scaling_3d_scale = 0.56 if low_gfx else 0.72
	moon_light.shadow_enabled = not low_gfx
	world_env.glow_enabled = not low_gfx
	splash_particles.emitting = rain_on and (not low_gfx)
	hud.set_gfx_label("LOW" if low_gfx else "MED")


func _on_toggle_rain() -> void:
	rain_on = not rain_on
	rain_particles.emitting = rain_on
	splash_particles.emitting = rain_on and (not low_gfx)
	hud.set_rain_label(rain_on)


func _on_enter_exit() -> void:
	if active_vehicle != null:
		player.global_position = active_vehicle.get_exit_position()
		active_vehicle.set_driven(false)
		active_vehicle = null
		player.set_active(true)
		hud.set_driving_mode(false)
		return

	var nearest := _find_nearest_vehicle(4.2)
	if nearest != null:
		active_vehicle = nearest
		player.set_active(false)
		active_vehicle.set_driven(true)
		hud.set_driving_mode(true)


func _find_nearest_vehicle(max_dist: float) -> CharacterBody3D:
	var best: CharacterBody3D = null
	var best_d := max_dist
	for v in vehicles:
		var d := player.global_position.distance_to(v.global_position)
		if d < best_d:
			best_d = d
			best = v
	return best


func _process(delta: float) -> void:
	fps_timer += delta
	if fps_timer >= 0.4:
		fps_timer = 0.0
		hud.set_fps(int(Engine.get_frames_per_second()))

	var focus_pos: Vector3 = active_vehicle.global_position if active_vehicle != null else player.global_position
	rain_particles.global_position = Vector3(focus_pos.x, 18.0, focus_pos.z)
	splash_particles.global_position = Vector3(focus_pos.x, 0.12, focus_pos.z)

	if active_vehicle != null:
		var throttle := (1.0 if hud.gas_pressed or Input.is_key_pressed(KEY_W) else 0.0) - (0.6 if Input.is_key_pressed(KEY_S) else 0.0)
		var steer := (1.0 if hud.right_pressed or Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if hud.left_pressed or Input.is_key_pressed(KEY_A) else 0.0)
		active_vehicle.throttle_input = throttle
		active_vehicle.steer_input = steer
		active_vehicle.brake_input = hud.brake_pressed or Input.is_key_pressed(KEY_SPACE)
		hud.set_speed(int(abs(active_vehicle.current_speed) * 3.6), true)
	else:
		var kv := Vector2(
			(1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0),
			(1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
		)
		player.move_input = hud.joy_vec if hud.joy_vec.length() > 0.05 else kv
		var near := _find_nearest_vehicle(4.2)
		hud.set_enter_prompt(near != null, "DRIVE " + (near.vehicle_name.split(" ")[0].to_upper() if near != null else ""))
		hud.set_speed(0, false)

	var target := pickup_pos if mission_stage == 0 else dropoff_pos
	var dist := focus_pos.distance_to(target)
	if mission_stage == 0:
		hud.set_mission_text("Pick up parcel (%dm)" % int(dist))
		if dist < 4.5:
			mission_stage = 1
			marker_mesh.position = dropoff_pos + Vector3(0, 3.5, 0)
			(marker_mesh.material_override as StandardMaterial3D).albedo_color = Color(0.18, 0.96, 0.62, 0.32)
			(marker_mesh.material_override as StandardMaterial3D).emission = Color(0.18, 0.96, 0.62)
	else:
		hud.set_mission_text("Deliver to Colaba (%dm)" % int(dist))
		if dist < 5.2:
			cash += 500
			hud.set_cash(cash)
			mission_stage = 0
			marker_mesh.position = pickup_pos + Vector3(0, 3.5, 0)
			(marker_mesh.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.72, 0.14, 0.32)
			(marker_mesh.material_override as StandardMaterial3D).emission = Color(1.0, 0.70, 0.10)
