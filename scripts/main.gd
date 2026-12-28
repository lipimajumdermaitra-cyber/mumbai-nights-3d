extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const VehicleScript = preload("res://scripts/vehicle.gd")
const HudScript = preload("res://scripts/hud.gd")
const WetRoadShader = preload("res://shaders/wet_road.gdshader")

var player: CharacterBody3D
var vehicles: Array[CharacterBody3D] = []
var active_vehicle: CharacterBody3D = null
var hud: CanvasLayer
var rain_particles: GPUParticles3D
var rain_on: bool = true

var cash: int = 0
var mission_stage: int = 0 # 0 = go to pickup, 1 = deliver to dropoff
var pickup_pos := Vector3(-4.0, 0.0, 28.0)
var dropoff_pos := Vector3(4.5, 0.0, -56.0)
var marker_mesh: MeshInstance3D


func _ready() -> void:
	_setup_environment()
	_build_ground_and_sea()
	_build_city_slice()
	_build_rain()
	_spawn_vehicles()
	_spawn_player()
	_build_mission_marker()
	_setup_hud()


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.025, 0.042, 0.095)
	sky_mat.sky_horizon_color = Color(0.11, 0.14, 0.22)
	sky_mat.ground_bottom_color = Color(0.02, 0.025, 0.04)
	sky_mat.ground_horizon_color = Color(0.09, 0.11, 0.16)
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.20, 0.28, 0.44)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.22
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.12, 0.20)
	env.fog_density = 0.0065

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Cool moonlight directional fill
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	moon.light_color = Color(0.58, 0.72, 1.0)
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	add_child(moon)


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
	# Wet monsoon asphalt main avenue (240m long)
	var road_mat := ShaderMaterial.new()
	road_mat.shader = WetRoadShader
	var road := _make_static_box(Vector3(0, -0.25, 0), Vector3(24.0, 0.5, 240.0), road_mat)
	road.name = "MainRoad"

	# Sidewalks (east building promenade + west Marine Drive walkway)
	var walk_mat := StandardMaterial3D.new()
	walk_mat.albedo_color = Color(0.16, 0.165, 0.18)
	walk_mat.roughness = 0.28
	walk_mat.metallic = 0.10
	_make_static_box(Vector3(19.0, -0.15, 0), Vector3(14.0, 0.7, 240.0), walk_mat)
	_make_static_box(Vector3(-16.0, -0.15, 0), Vector3(8.0, 0.7, 240.0), walk_mat)

	# Iconic Marine Drive sea wall
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.22, 0.22, 0.24)
	wall_mat.roughness = 0.65
	_make_static_box(Vector3(-20.2, 0.65, 0), Vector3(0.8, 1.3, 240.0), wall_mat)

	# Arabian Sea plane on the west side
	var sea := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(180.0, 320.0)
	sea.mesh = sp
	sea.position = Vector3(-110.0, -0.9, 0)
	var sea_mat := StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.02, 0.06, 0.11)
	sea_mat.roughness = 0.08
	sea_mat.metallic = 0.65
	sea.material_override = sea_mat
	add_child(sea)


func _build_city_slice() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404

	# East side: Art-Deco heritage & modern high-rise skyline
	for i in range(12):
		var z := -100.0 + i * 18.0
		var glb_path := "res://assets/models/mumbai_building_a.glb" if i % 2 == 0 else "res://assets/models/mumbai_building_b.glb"
		var bldg := _load_glb(glb_path)
		if bldg != null:
			bldg.position = Vector3(23.5 + rng.randf_range(0.0, 3.0), 0.2, z)
			bldg.rotation_degrees = Vector3(0, -90.0, 0)
			add_child(bldg)
		# Neon shopfront light bounce
		var nl := OmniLight3D.new()
		nl.position = Vector3(16.5, 4.2, z)
		nl.omni_range = 14.0
		nl.light_energy = 2.6
		nl.light_color = Color(0.16, 0.92, 0.88) if i % 2 == 0 else Color(1.0, 0.30, 0.60)
		add_child(nl)

	# Streetlamps + warm sodium OmniLights along both sides of Marine Drive
	for z in range(-96, 100, 24):
		for side in [-1, 1]:
			var lamp := _load_glb("res://assets/models/street_lamp.glb")
			var lx := -12.6 if side == -1 else 12.6
			if lamp != null:
				lamp.position = Vector3(lx, 0.15, float(z))
				lamp.rotation_degrees = Vector3(0, 90.0 if side == -1 else -90.0, 0)
				add_child(lamp)
			var ol := OmniLight3D.new()
			ol.position = Vector3(lx + (1.4 if side == -1 else -1.4), 5.8, float(z))
			ol.light_color = Color(1.0, 0.72, 0.30)
			ol.light_energy = 3.8
			ol.omni_range = 20.0
			add_child(ol)

	# Iconic Marine Drive tetrapods along the sea wall
	for i in range(28):
		var tp := _load_glb("res://assets/models/tetrapod.glb")
		if tp != null:
			tp.position = Vector3(-22.2 - rng.randf_range(0.0, 1.8), -0.4, -95.0 + i * 7.0)
			tp.rotation_degrees = Vector3(rng.randf_range(-18, 18), rng.randf_range(0, 360), rng.randf_range(-18, 18))
			add_child(tp)

	# Coastal palm trees along the promenade
	for z in range(-88, 92, 22):
		var palm := _load_glb("res://assets/models/palm_tree.glb")
		if palm != null:
			palm.position = Vector3(-16.2, 0.2, float(z))
			palm.rotation_degrees = Vector3(0, rng.randf_range(0, 360), 0)
			add_child(palm)


func _build_rain() -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.amount = 1400
	rain_particles.lifetime = 1.0
	rain_particles.preprocess = 1.0
	rain_particles.visibility_aabb = AABB(Vector3(-30, -15, -30), Vector3(60, 35, 60))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24.0, 1.0, 24.0)
	pm.direction = Vector3(0.08, -1.0, 0.0)
	pm.spread = 4.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 30.0
	rain_particles.process_material = pm

	var streak := BoxMesh.new()
	streak.size = Vector3(0.018, 0.85, 0.018)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.75, 0.85, 1.0, 0.42)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = sm
	rain_particles.draw_pass_1 = streak
	rain_particles.position = Vector3(0, 18.0, 0)
	add_child(rain_particles)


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
		# Blender exports -Y forward -> +Z in Godot
		model.rotation_degrees = Vector3(0, 180.0, 0)
		v.add_child(model)

	# Dual headlight SpotLight3Ds for wet-road reflections
	for sx in [-0.6, 0.6]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(sx, 0.78, col_size.z * 0.5 + 0.1)
		spot.rotation_degrees = Vector3(-8.0, 180.0, 0.0)
		spot.light_color = Color(1.0, 0.90, 0.66)
		spot.light_energy = 7.5
		spot.spot_range = 34.0
		spot.spot_angle = 36.0
		v.add_child(spot)

	add_child(v)
	vehicles.append(v)
	return v


func _spawn_vehicles() -> void:
	_spawn_vehicle_unit("res://assets/models/kaali_peeli_taxi.glb", "Kaali-Peeli Taxi", Vector3(-4.0, 0.2, 6.0), 25.0, Vector3(1.8, 1.6, 4.2))
	_spawn_vehicle_unit("res://assets/models/auto_rickshaw.glb", "Auto-Rickshaw", Vector3(4.5, 0.2, 12.0), 18.0, Vector3(1.4, 1.7, 2.5))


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
	cyl.height = 6.5
	marker_mesh.mesh = cyl
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1.0, 0.72, 0.14, 0.30)
	mm.emission_enabled = true
	mm.emission = Color(1.0, 0.70, 0.10)
	mm.emission_energy_multiplier = 2.6
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	marker_mesh.material_override = mm
	marker_mesh.position = pickup_pos + Vector3(0, 3.25, 0)
	add_child(marker_mesh)


func _setup_hud() -> void:
	hud = HudScript.new()
	hud.on_look_delta = func(dx, dy): player.rotate_camera(dx, dy)
	hud.enter_exit_pressed.connect(_on_enter_exit)
	hud.rain_toggle_pressed.connect(_on_toggle_rain)
	hud.sprint_changed.connect(func(a): player.sprint_active = a)
	add_child(hud)
	hud.set_cash(cash)


func _on_toggle_rain() -> void:
	rain_on = not rain_on
	rain_particles.emitting = rain_on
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


func _process(_delta: float) -> void:
	var focus_pos: Vector3 = active_vehicle.global_position if active_vehicle != null else player.global_position
	rain_particles.global_position = Vector3(focus_pos.x, 18.0, focus_pos.z)

	# Forward mobile input + keyboard fallback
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

	# Mission loop: Pickup -> Colaba Drop-off -> ₹500 Reward
	var target := pickup_pos if mission_stage == 0 else dropoff_pos
	var dist := focus_pos.distance_to(target)
	if mission_stage == 0:
		hud.set_mission_text("Pick up parcel (%dm)" % int(dist))
		if dist < 4.5:
			mission_stage = 1
			marker_mesh.position = dropoff_pos + Vector3(0, 3.25, 0)
			(marker_mesh.material_override as StandardMaterial3D).albedo_color = Color(0.18, 0.96, 0.62, 0.30)
			(marker_mesh.material_override as StandardMaterial3D).emission = Color(0.18, 0.96, 0.62)
	else:
		hud.set_mission_text("Deliver to Colaba (%dm)" % int(dist))
		if dist < 5.2:
			cash += 500
			hud.set_cash(cash)
			mission_stage = 0
			marker_mesh.position = pickup_pos + Vector3(0, 3.25, 0)
			(marker_mesh.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.72, 0.14, 0.30)
			(marker_mesh.material_override as StandardMaterial3D).emission = Color(1.0, 0.70, 0.10)
