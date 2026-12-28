extends Node

# Time-of-day presets: Morning, Afternoon, Golden Hour, Dusk, Night, Sunrise
const TIME_NAMES := ["SUNRISE", "MORNING", "AFTERNOON", "GOLDEN", "DUSK", "NIGHT"]
const WEATHER_NAMES := ["CLEAR", "DRIZZLE", "MONSOON", "STORM"]

var time_index: int = 5 # Default: Night (preserves original Mumbai Nights feel)
var weather_index: int = 2 # Default: Monsoon
var auto_cycle: bool = false
var cycle_timer: float = 0.0

var sun_light: DirectionalLight3D
var world_env: Environment
var sky_mat: ShaderMaterial
var road_mat: ShaderMaterial
var sea_mat: ShaderMaterial
var rain_particles: GPUParticles3D
var splash_particles: GPUParticles3D
var street_lights: Array[OmniLight3D] = []
var beam_nodes: Array[MeshInstance3D] = []

var current_wetness: float = 0.85
var current_wind: float = 0.55
var night_factor: float = 1.0


func setup(
	p_sun: DirectionalLight3D,
	p_env: Environment,
	p_sky: ShaderMaterial,
	p_road: ShaderMaterial,
	p_sea: ShaderMaterial,
	p_rain: GPUParticles3D,
	p_splash: GPUParticles3D
) -> void:
	sun_light = p_sun
	world_env = p_env
	sky_mat = p_sky
	road_mat = p_road
	sea_mat = p_sea
	rain_particles = p_rain
	splash_particles = p_splash
	apply_state()


func register_street_light(ol: OmniLight3D) -> void:
	street_lights.append(ol)


func register_beam(mi: MeshInstance3D) -> void:
	beam_nodes.append(mi)


func cycle_time() -> String:
	time_index = (time_index + 1) % TIME_NAMES.size()
	apply_state()
	return TIME_NAMES[time_index]


func set_time(idx: int) -> void:
	time_index = clampi(idx, 0, TIME_NAMES.size() - 1)
	apply_state()


func cycle_weather() -> String:
	weather_index = (weather_index + 1) % WEATHER_NAMES.size()
	apply_state()
	return WEATHER_NAMES[weather_index]


func set_weather(idx: int) -> void:
	weather_index = clampi(idx, 0, WEATHER_NAMES.size() - 1)
	apply_state()


func get_time_name() -> String:
	return TIME_NAMES[time_index]


func get_weather_name() -> String:
	return WEATHER_NAMES[weather_index]


func _process(delta: float) -> void:
	if not auto_cycle:
		return
	cycle_timer += delta
	if cycle_timer >= 45.0:
		cycle_timer = 0.0
		cycle_time()


func apply_state() -> void:
	if sun_light == null or world_env == null or sky_mat == null:
		return

	var zenith := Color(0.018, 0.032, 0.075)
	var horizon := Color(0.11, 0.13, 0.22)
	var sun_col := Color(0.56, 0.72, 1.0)
	var fog_col := Color(0.08, 0.12, 0.22)
	var light_rot := Vector3(-38.0, -32.0, 0.0)
	var light_energy := 0.88
	var amb_energy := 0.65
	var exposure := 1.06
	var day_f := 0.0
	var dusk_f := 0.0
	var base_fog := 0.0042

	match time_index:
		0: # SUNRISE
			zenith = Color(0.18, 0.28, 0.56)
			horizon = Color(0.95, 0.56, 0.34)
			sun_col = Color(1.0, 0.68, 0.40)
			fog_col = Color(0.76, 0.56, 0.48)
			light_rot = Vector3(-16.0, 68.0, 0.0)
			light_energy = 1.65
			amb_energy = 0.92
			exposure = 1.0
			day_f = 0.45
			dusk_f = 0.72
			night_factor = 0.25
		1: # MORNING
			zenith = Color(0.20, 0.48, 0.88)
			horizon = Color(0.68, 0.80, 0.94)
			sun_col = Color(1.0, 0.94, 0.82)
			fog_col = Color(0.66, 0.76, 0.88)
			light_rot = Vector3(-42.0, 52.0, 0.0)
			light_energy = 2.1
			amb_energy = 1.05
			exposure = 0.95
			day_f = 0.95
			dusk_f = 0.0
			night_factor = 0.0
			base_fog = 0.0018
		2: # AFTERNOON
			zenith = Color(0.16, 0.44, 0.86)
			horizon = Color(0.64, 0.78, 0.92)
			sun_col = Color(1.0, 0.97, 0.90)
			fog_col = Color(0.64, 0.74, 0.86)
			light_rot = Vector3(-68.0, -24.0, 0.0)
			light_energy = 2.4
			amb_energy = 1.1
			exposure = 0.92
			day_f = 1.0
			dusk_f = 0.0
			night_factor = 0.0
			base_fog = 0.0015
		3: # GOLDEN HOUR
			zenith = Color(0.24, 0.36, 0.68)
			horizon = Color(0.98, 0.62, 0.32)
			sun_col = Color(1.0, 0.74, 0.40)
			fog_col = Color(0.84, 0.58, 0.38)
			light_rot = Vector3(-20.0, -68.0, 0.0)
			light_energy = 1.85
			amb_energy = 0.95
			exposure = 0.98
			day_f = 0.62
			dusk_f = 0.65
			night_factor = 0.15
			base_fog = 0.0026
		4: # DUSK
			zenith = Color(0.06, 0.10, 0.28)
			horizon = Color(0.82, 0.38, 0.22)
			sun_col = Color(1.0, 0.54, 0.26)
			fog_col = Color(0.32, 0.22, 0.30)
			light_rot = Vector3(-10.0, -78.0, 0.0)
			light_energy = 1.05
			amb_energy = 0.72
			exposure = 1.05
			day_f = 0.15
			dusk_f = 0.95
			night_factor = 0.72
			base_fog = 0.0038
		5: # NIGHT
			zenith = Color(0.018, 0.032, 0.075)
			horizon = Color(0.11, 0.13, 0.22)
			sun_col = Color(0.56, 0.72, 1.0)
			fog_col = Color(0.08, 0.12, 0.22)
			light_rot = Vector3(-38.0, -32.0, 0.0)
			light_energy = 0.88
			amb_energy = 0.65
			exposure = 1.08
			day_f = 0.0
			dusk_f = 0.0
			night_factor = 1.0
			base_fog = 0.0046

	# Weather modifiers
	var cloud_d := 0.22
	var fog_mult := 1.0
	var rain_emit := false
	var splash_emit := false
	var rain_amt := 380
	var wave_s := 0.42

	match weather_index:
		0: # CLEAR
			current_wetness = 0.0
			current_wind = 0.18
			cloud_d = 0.18
			fog_mult = 0.72
			rain_emit = false
			splash_emit = false
			wave_s = 0.35
		1: # DRIZZLE
			current_wetness = 0.48
			current_wind = 0.38
			cloud_d = 0.56
			fog_mult = 1.15
			rain_emit = true
			splash_emit = true
			rain_amt = 240
			wave_s = 0.58
			light_energy *= 0.82
		2: # MONSOON
			current_wetness = 0.88
			current_wind = 0.68
			cloud_d = 0.78
			fog_mult = 1.38
			rain_emit = true
			splash_emit = true
			rain_amt = 460
			wave_s = 0.86
			light_energy *= 0.68
		3: # STORM
			current_wetness = 1.0
			current_wind = 1.15
			cloud_d = 0.94
			fog_mult = 1.75
			rain_emit = true
			splash_emit = true
			rain_amt = 720
			wave_s = 1.25
			light_energy *= 0.52

	sun_light.rotation_degrees = light_rot
	sun_light.light_color = sun_col
	sun_light.light_energy = light_energy

	world_env.ambient_light_energy = amb_energy
	world_env.tonemap_exposure = exposure
	world_env.fog_light_color = fog_col
	world_env.fog_density = base_fog * fog_mult

	sky_mat.set_shader_parameter("zenith_color", zenith)
	sky_mat.set_shader_parameter("horizon_color", horizon)
	sky_mat.set_shader_parameter("sun_color", sun_col)
	sky_mat.set_shader_parameter("day_factor", day_f)
	sky_mat.set_shader_parameter("dusk_factor", dusk_f)
	sky_mat.set_shader_parameter("cloud_density", cloud_d)
	var sd := Basis.from_euler(sun_light.rotation).z
	sky_mat.set_shader_parameter("sun_dir", -sd)

	if road_mat != null:
		road_mat.set_shader_parameter("wetness", current_wetness)
		road_mat.set_shader_parameter("rain_speed", 1.2 + current_wetness * 2.4)

	if sea_mat != null:
		sea_mat.set_shader_parameter("wave_strength", wave_s)
		sea_mat.set_shader_parameter("wave_speed", 0.85 + current_wind * 0.85)

	if rain_particles != null:
		if rain_particles.amount != rain_amt:
			rain_particles.amount = rain_amt
		rain_particles.emitting = rain_emit
	if splash_particles != null:
		splash_particles.emitting = splash_emit

	# Fade streetlamps & volumetric cones smoothly between day and night
	for ol in street_lights:
		if is_instance_valid(ol):
			ol.visible = night_factor > 0.12
			ol.light_energy = 4.0 * night_factor
	for bm in beam_nodes:
		if is_instance_valid(bm):
			bm.visible = night_factor > 0.18
