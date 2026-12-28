extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const VehicleScript = preload("res://scripts/vehicle.gd")
const HudScript = preload("res://scripts/hud.gd")
const WorldBuilderScript = preload("res://scripts/world_builder.gd")
const TimeWeatherScript = preload("res://scripts/time_weather.gd")
const TrafficAiScript = preload("res://scripts/traffic_ai.gd")
const NpcManagerScript = preload("res://scripts/npc_manager.gd")
const AudioManagerScript = preload("res://scripts/audio_manager.gd")
const SaveManagerScript = preload("res://scripts/save_manager.gd")

const WetRoadShader = preload("res://shaders/wet_road.gdshader")
const HdriSkyShader = preload("res://shaders/hdri_sky.gdshader")

var player: CharacterBody3D
var vehicles: Array[CharacterBody3D] = []
var active_vehicle: CharacterBody3D = null
var hud: CanvasLayer
var world_builder: Node3D
var time_weather: Node
var traffic_ai: Node3D
var npc_manager: Node3D
var audio_mgr: Node

var rain_particles: GPUParticles3D
var splash_particles: GPUParticles3D
var sun_light: DirectionalLight3D
var world_env: Environment
var sky_mat: ShaderMaterial
var road_mat: ShaderMaterial
var sea_mat: ShaderMaterial

var gfx_level: int = 1 # 0 = LOW, 1 = MED, 2 = HIGH
const GFX_NAMES := ["LOW", "MED", "HIGH"]
var fps_timer: float = 0.0
var footstep_acc: float = 0.0

# Gameplay: Cash, Multi-District Missions & Collectibles
var cash: int = 0
var mission_index: int = 0
var missions := [
	{ "label": "Pick up parcel at Marine Drive", "pos": Vector3(-4.0, 0.0, 34.0), "reward": 200 },
	{ "label": "Deliver to Gateway of India (Colaba)", "pos": Vector3(-4.0, 0.0, -168.0), "reward": 600 },
	{ "label": "Heritage dispatch: Fort / CST", "pos": Vector3(64.0, 0.0, -92.0), "reward": 750 },
	{ "label": "Tower courier: Worli CBD", "pos": Vector3(64.0, 0.0, 14.0), "reward": 800 },
	{ "label": "Evening drop: Juhu Beach", "pos": Vector3(-24.0, 0.0, 166.0), "reward": 900 },
]
var marker_mesh: MeshInstance3D
var collectibles: Array[MeshInstance3D] = []
var collected_count: int = 0


func _ready() -> void:
	_setup_environment()
	_build_rain_and_splashes()

	time_weather = TimeWeatherScript.new()
	add_child(time_weather)

	road_mat = ShaderMaterial.new()
	road_mat.shader = WetRoadShader

	world_builder = WorldBuilderScript.new()
	add_child(world_builder)
	sea_mat = world_builder.build_world(road_mat, time_weather)

	time_weather.setup(sun_light, world_env, sky_mat, road_mat, sea_mat, rain_particles, splash_particles)

	traffic_ai = TrafficAiScript.new()
	add_child(traffic_ai)
	traffic_ai.spawn_traffic()

	npc_manager = NpcManagerScript.new()
	add_child(npc_manager)
	npc_manager.spawn_npcs()

	audio_mgr = AudioManagerScript.new()
	add_child(audio_mgr)

	_spawn_vehicles()
	_spawn_player()
	_build_mission_marker()
	_spawn_collectibles()
	_setup_hud()
	_apply_gfx_preset(1)


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = HdriSkyShader
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.72
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.94
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.12, 0.22)
	env.fog_density = 0.0046
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.14

	var we := WorldEnvironment.new()
	we.environment = env
	world_env = env
	add_child(we)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	sun_light.light_color = Color(0.56, 0.72, 1.0)
	sun_light.light_energy = 0.88
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.2
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun_light.directional_shadow_max_distance = 58.0
	add_child(sun_light)

	var probe := ReflectionProbe.new()
	probe.position = Vector3(0.0, 10.0, 0.0)
	probe.size = Vector3(140.0, 56.0, 360.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 1.05
	probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	add_child(probe)


func _load_glb(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is PackedScene:
			return res.instantiate()
	return null


func _build_rain_and_splashes() -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.amount = 460
	rain_particles.lifetime = 0.85
	rain_particles.preprocess = 0.6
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
	streak.size = Vector3(0.024, 1.15, 0.024)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.76, 0.86, 1.0, 0.42)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = sm
	rain_particles.draw_pass_1 = streak
	rain_particles.position = Vector3(0, 18.0, 0)
	add_child(rain_particles)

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

	for sx in [-0.55, 0.55]:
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
	_spawn_vehicle_unit("res://assets/models/kaali_peeli_taxi.glb", "Kaali-Peeli Taxi", Vector3(-4.0, 0.2, 6.0), 28.0, Vector3(1.8, 1.6, 4.2))
	_spawn_vehicle_unit("res://assets/models/auto_rickshaw.glb", "Auto-Rickshaw", Vector3(4.5, 0.2, 12.0), 20.0, Vector3(1.4, 1.7, 2.5))
	_spawn_vehicle_unit("res://assets/models/motorcycle.glb", "Commuter Bike", Vector3(8.0, 0.2, -16.0), 31.0, Vector3(0.9, 1.3, 2.0))


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.position = Vector3(0.0, 0.2, 0.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.72
	cs.shape = cap
	cs.position = Vector3(0, 0.86, 0)
	player.add_child(cs)
	add_child(player)


func _build_mission_marker() -> void:
	marker_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.8
	cyl.bottom_radius = 1.8
	cyl.height = 7.5
	marker_mesh.mesh = cyl
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1.0, 0.72, 0.14, 0.32)
	mm.emission_enabled = true
	mm.emission = Color(1.0, 0.70, 0.10)
	mm.emission_energy_multiplier = 3.0
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	marker_mesh.material_override = mm
	marker_mesh.position = missions[0]["pos"] + Vector3(0, 3.75, 0)
	add_child(marker_mesh)


func _spawn_collectibles() -> void:
	var spots := [
		Vector3(-15.5, 1.1, -24.0), Vector3(16.0, 1.1, 48.0),
		Vector3(-15.5, 1.1, -110.0), Vector3(58.0, 1.1, 12.0),
		Vector3(-24.0, 1.1, 150.0), Vector3(12.0, 1.1, -162.0),
	]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.84, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.18)
	mat.emission_energy_multiplier = 3.2
	for sp in spots:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.42
		sm.height = 0.84
		m.mesh = sm
		m.material_override = mat
		m.position = sp
		add_child(m)
		collectibles.append(m)


func _setup_hud() -> void:
	hud = HudScript.new()
	hud.on_look_delta = func(dx, dy): player.rotate_camera(dx, dy)
	hud.enter_exit_pressed.connect(_on_enter_exit)
	hud.rain_toggle_pressed.connect(_on_cycle_weather)
	hud.time_cycle_pressed.connect(_on_cycle_time)
	hud.gfx_toggle_pressed.connect(_on_cycle_gfx)
	hud.sprint_changed.connect(func(a): player.sprint_active = a)
	hud.jump_pressed.connect(func(): player.trigger_jump())
	hud.crouch_pressed.connect(func(): player.crouch_active = not player.crouch_active)
	hud.interact_pressed.connect(_on_interact)
	hud.horn_pressed.connect(func(): audio_mgr.play_horn())
	hud.cine_toggle_pressed.connect(_on_toggle_cine)
	hud.audio_toggle_pressed.connect(_on_toggle_audio)
	hud.save_pressed.connect(_on_save_game)
	hud.load_pressed.connect(_on_load_game)
	hud.sensitivity_changed.connect(func(v): player.cam_sensitivity = v)
	hud.cam_dist_changed.connect(func(v): player.set_camera_distance(v))
	add_child(hud)
	hud.set_cash(cash)
	hud.set_weather_label(time_weather.get_weather_name())
	hud.set_time_label(time_weather.get_time_name())
	hud.set_gfx_label(GFX_NAMES[gfx_level])


func _apply_gfx_preset(level: int) -> void:
	gfx_level = level
	match level:
		0: # LOW (max battery/FPS on SD680)
			get_viewport().scaling_3d_scale = 0.56
			sun_light.shadow_enabled = false
			world_env.glow_enabled = false
			world_builder.active_draw_dist = 120.0
			npc_manager.sim_dist = 65.0
		1: # MEDIUM (balanced SD680 target)
			get_viewport().scaling_3d_scale = 0.72
			sun_light.shadow_enabled = true
			world_env.glow_enabled = true
			world_builder.active_draw_dist = 185.0
			npc_manager.sim_dist = 110.0
		2: # HIGH (best visual fidelity)
			get_viewport().scaling_3d_scale = 0.90
			sun_light.shadow_enabled = true
			world_env.glow_enabled = true
			world_builder.active_draw_dist = 270.0
			npc_manager.sim_dist = 155.0
	if hud != null:
		hud.set_gfx_label(GFX_NAMES[level])


func _on_cycle_gfx() -> void:
	_apply_gfx_preset((gfx_level + 1) % 3)
	hud.show_toast("Graphics: " + GFX_NAMES[gfx_level])


func _on_cycle_weather() -> void:
	var w: String = time_weather.cycle_weather()
	hud.set_weather_label(w)
	audio_mgr.rain_level = time_weather.current_wetness
	hud.show_toast("Weather: " + w)


func _on_cycle_time() -> void:
	var t: String = time_weather.cycle_time()
	hud.set_time_label(t)
	hud.show_toast("Time: " + t)


func _on_toggle_audio() -> void:
	audio_mgr.set_muted(not audio_mgr.muted)
	hud.set_audio_label(not audio_mgr.muted)


func _on_toggle_cine() -> void:
	var on: bool = player.toggle_cinematic()
	hud.set_cine_label(on)


func _on_interact() -> void:
	player.trigger_interact()
	hud.show_toast("Greeted the Mumbai crowd!")


func _on_save_game() -> void:
	var pos: Vector3 = active_vehicle.global_position if active_vehicle != null else player.global_position
	var ok: bool = SaveManagerScript.save_game({
		"cash": cash,
		"mission_index": mission_index,
		"collected": collected_count,
		"pos": [pos.x, pos.y, pos.z],
		"time_index": time_weather.time_index,
		"weather_index": time_weather.weather_index,
		"gfx_level": gfx_level,
	})
	hud.show_toast("Game Saved!" if ok else "Save Failed")


func _on_load_game() -> void:
	var d: Dictionary = SaveManagerScript.load_game()
	if d.is_empty():
		hud.show_toast("No save found")
		return
	cash = int(d.get("cash", 0))
	mission_index = clampi(int(d.get("mission_index", 0)), 0, missions.size() - 1)
	collected_count = int(d.get("collected", 0))
	var p = d.get("pos", [0.0, 0.2, 0.0])
	if p is Array and p.size() == 3:
		player.global_position = Vector3(p[0], p[1], p[2])
	time_weather.set_time(int(d.get("time_index", 5)))
	time_weather.set_weather(int(d.get("weather_index", 2)))
	_apply_gfx_preset(int(d.get("gfx_level", 1)))
	marker_mesh.position = missions[mission_index]["pos"] + Vector3(0, 3.75, 0)
	hud.set_cash(cash)
	hud.set_time_label(time_weather.get_time_name())
	hud.set_weather_label(time_weather.get_weather_name())
	hud.show_toast("Game Loaded!")


func _on_enter_exit() -> void:
	if active_vehicle != null:
		player.global_position = active_vehicle.get_exit_position()
		active_vehicle.set_driven(false)
		active_vehicle = null
		player.set_active(true)
		hud.set_driving_mode(false)
		audio_mgr.driving = false
		return

	var nearest := _find_nearest_vehicle(4.4)
	if nearest != null:
		active_vehicle = nearest
		player.set_active(false)
		active_vehicle.set_driven(true)
		hud.set_driving_mode(true)
		audio_mgr.driving = true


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
	if get_tree().paused:
		return

	fps_timer += delta
	if fps_timer >= 0.4:
		fps_timer = 0.0
		hud.set_fps(int(Engine.get_frames_per_second()))

	var focus_pos: Vector3 = active_vehicle.global_position if active_vehicle != null else player.global_position
	rain_particles.global_position = Vector3(focus_pos.x, 18.0, focus_pos.z)
	splash_particles.global_position = Vector3(focus_pos.x, 0.12, focus_pos.z)

	world_builder.update_streaming(focus_pos, delta)
	traffic_ai.update_traffic(delta, focus_pos)
	npc_manager.update_npcs(delta, focus_pos)
	hud.set_district(world_builder.get_district_name(focus_pos))

	# Rotate & collect glowing tokens
	for col in collectibles:
		if not col.visible:
			continue
		col.rotate_y(delta * 2.2)
		if focus_pos.distance_to(col.global_position) < 2.2:
			col.visible = false
			collected_count += 1
			cash += 150
			hud.set_cash(cash)
			audio_mgr.play_chime()
			hud.show_toast("Mumbai Token +₹150 (%d/6)" % collected_count)

	if active_vehicle != null:
		var throttle := (1.0 if hud.gas_pressed or Input.is_key_pressed(KEY_W) else 0.0) - (0.6 if Input.is_key_pressed(KEY_S) else 0.0)
		var steer := (1.0 if hud.right_pressed or Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if hud.left_pressed or Input.is_key_pressed(KEY_A) else 0.0)
		active_vehicle.throttle_input = throttle
		active_vehicle.steer_input = steer
		active_vehicle.brake_input = hud.brake_pressed or Input.is_key_pressed(KEY_SPACE)
		var kmh := int(abs(active_vehicle.current_speed) * 3.6)
		hud.set_speed(kmh, true)
		audio_mgr.engine_pitch = clampf(abs(active_vehicle.current_speed) / active_vehicle.max_speed, 0.0, 1.0)
	else:
		var kv := Vector2(
			(1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0),
			(1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
		)
		player.move_input = hud.joy_vec if hud.joy_vec.length() > 0.05 else kv
		hud.set_stamina(player.stamina)
		if player.move_input.length() > 0.2 and player.is_on_floor():
			footstep_acc += delta * (1.8 if player.sprint_active else 1.0)
			if footstep_acc > 0.42:
				footstep_acc = 0.0
				audio_mgr.play_footstep()
		var near := _find_nearest_vehicle(4.4)
		hud.set_enter_prompt(near != null, "DRIVE " + (near.vehicle_name.split(" ")[0].to_upper() if near != null else ""))
		hud.set_speed(0, false)

	# Multi-district mission progression
	var m: Dictionary = missions[mission_index]
	var target: Vector3 = m["pos"]
	var dist := focus_pos.distance_to(target)
	hud.set_mission_text("%s (%dm)" % [m["label"], int(dist)])
	if dist < 5.5:
		cash += int(m["reward"])
		hud.set_cash(cash)
		audio_mgr.play_chime()
		hud.show_toast("Mission Complete! +₹%d" % int(m["reward"]))
		mission_index = (mission_index + 1) % missions.size()
		marker_mesh.position = missions[mission_index]["pos"] + Vector3(0, 3.75, 0)
