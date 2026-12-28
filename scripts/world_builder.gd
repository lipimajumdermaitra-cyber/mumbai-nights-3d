extends Node3D

# Multi-district streamed Mumbai open-world builder with deterministic generation,
# chunk streaming, and distance-based visibility culling tuned for Snapdragon 680.

const BuildingPbrShader = preload("res://shaders/building_pbr.gdshader")
const VolumetricBeamShader = preload("res://shaders/volumetric_beam.gdshader")
const OceanWaterShader = preload("res://shaders/ocean_water.gdshader")

var chunks: Array[Dictionary] = [] # { center: Vector3, node: Node3D, radius: float }
var road_mat: ShaderMaterial
var sea_mat: ShaderMaterial
var active_draw_dist: float = 185.0
var stream_timer: float = 0.0

var time_weather_ref: Node = null


func build_world(p_road_mat: ShaderMaterial, p_tw: Node) -> ShaderMaterial:
	road_mat = p_road_mat
	time_weather_ref = p_tw

	_build_roads_and_coast()
	_build_marine_drive_district()
	_build_colaba_gateway_district()
	_build_fort_cst_district()
	_build_worli_cbd_district()
	_build_dharavi_market_district()
	_build_juhu_beach_district()
	_build_sea_link_landmark()
	return sea_mat


func get_district_name(pos: Vector3) -> String:
	if pos.z < -130.0:
		return "COLABA & GATEWAY OF INDIA"
	elif pos.z > 130.0:
		if pos.x < -10.0:
			return "JUHU BEACH"
		return "BANDRA / SEA LINK APPROACH"
	elif pos.x > 46.0:
		if pos.z < -20.0:
			return "FORT / CST HERITAGE"
		elif pos.z < 65.0:
			return "WORLI COMMERCIAL DISTRICT"
		else:
			return "DHARAVI MARKET LANE"
	elif pos.x < -18.0:
		return "MARINE DRIVE PROMENADE"
	return "MARINE DRIVE"


func update_streaming(focus_pos: Vector3, delta: float) -> void:
	stream_timer += delta
	if stream_timer < 0.35:
		return
	stream_timer = 0.0
	for c in chunks:
		var n: Node3D = c["node"]
		var d: float = focus_pos.distance_to(c["center"])
		n.visible = d <= (active_draw_dist + c["radius"])


func _register_chunk(chunk_name: String, center: Vector3, radius: float = 65.0) -> Node3D:
	var n := Node3D.new()
	n.name = chunk_name
	add_child(n)
	chunks.append({ "center": center, "node": n, "radius": radius })
	return n


func _add_box_collider(parent: Node3D, local_center: Vector3, box_size: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = local_center
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _attach_building_colliders(node: Node3D, glb_path: String) -> void:
	# Simplified StaticBody3D box colliders matched to Blender build_mumbai_assets.py
	# Blender (w, d, h) Z-up exports to glTF Y-up as Godot (w, h, d).
	match glb_path.get_file():
		"mumbai_building_a.glb":
			_add_box_collider(node, Vector3(0.0, 9.5, 0.0), Vector3(10.5, 19.0, 9.5))
		"mumbai_building_b.glb":
			_add_box_collider(node, Vector3(0.0, 16.0, 0.0), Vector3(11.5, 32.0, 11.0))
			_add_box_collider(node, Vector3(0.0, 2.2, 0.0), Vector3(13.3, 4.4, 12.8))
		"mumbai_building_c.glb":
			_add_box_collider(node, Vector3(0.0, 9.0, 0.0), Vector3(16.0, 18.0, 11.0))
		"mumbai_building_d.glb":
			_add_box_collider(node, Vector3(0.0, 22.0, 0.0), Vector3(13.0, 44.0, 12.0))
		"mumbai_building_e.glb":
			_add_box_collider(node, Vector3(0.0, 5.25, 0.0), Vector3(7.4, 10.5, 7.2))
		"gateway_of_india.glb":
			# Twin side piers keep the central triumphal arch open for walkthrough/driving
			_add_box_collider(node, Vector3(-8.5, 11.2, 0.0), Vector3(8.2, 19.6, 10.6))
			_add_box_collider(node, Vector3(8.5, 11.2, 0.0), Vector3(8.2, 19.6, 10.6))
		"street_stall.glb":
			_add_box_collider(node, Vector3(0.0, 1.0, 0.0), Vector3(2.8, 2.0, 1.15))
		"bus_stop.glb":
			# Back wall collider leaves the front shelter open for player entry
			_add_box_collider(node, Vector3(0.0, 1.45, -0.78), Vector3(4.4, 2.9, 0.45))


func _load_glb(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is PackedScene:
			var inst: Node3D = res.instantiate()
			_attach_building_colliders(inst, path)
			return inst
	return null


func _make_static_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material = null) -> StaticBody3D:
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
	parent.add_child(sb)
	return sb


func _add_volumetric_cone(parent: Node3D, pos: Vector3, color: Color, height: float = 5.8, top_r: float = 0.26, bot_r: float = 3.0, inten: float = 0.14) -> void:
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = 12
	cone.mesh = cm
	cone.position = pos + Vector3(0, -height * 0.5, 0)
	var bm := ShaderMaterial.new()
	bm.shader = VolumetricBeamShader
	bm.set_shader_parameter("beam_color", color)
	bm.set_shader_parameter("intensity", inten)
	cone.material_override = bm
	parent.add_child(cone)
	if time_weather_ref != null and time_weather_ref.has_method("register_beam"):
		time_weather_ref.register_beam(cone)


func _build_roads_and_coast() -> void:
	var base := _register_chunk("BaseInfrastructure", Vector3.ZERO, 300.0)

	# Main Marine Drive north-south arterial (480m)
	_make_static_box(base, Vector3(0, -0.25, 0), Vector3(24.0, 0.5, 480.0), road_mat)

	# Secondary east-west avenue connecting Marine Drive -> Fort/Worli/Dharavi
	var side_road_mat := ShaderMaterial.new()
	side_road_mat.shader = BuildingPbrShader
	side_road_mat.set_shader_parameter("base_color", Color(0.08, 0.085, 0.10))
	side_road_mat.set_shader_parameter("wet_roughness", 0.34)
	for ez in [-92.0, 12.0, 108.0]:
		_make_static_box(base, Vector3(62.0, -0.24, ez), Vector3(106.0, 0.48, 16.0), side_road_mat)

	# Parallel inner commercial boulevard (Fort / Worli / Dharavi spine)
	_make_static_box(base, Vector3(64.0, -0.25, 0), Vector3(18.0, 0.5, 420.0), side_road_mat)

	# Sidewalks & plazas
	var walk_mat := ShaderMaterial.new()
	walk_mat.shader = BuildingPbrShader
	walk_mat.set_shader_parameter("base_color", Color(0.22, 0.23, 0.25))
	walk_mat.set_shader_parameter("wet_roughness", 0.30)
	_make_static_box(base, Vector3(19.5, -0.15, 0), Vector3(15.0, 0.7, 480.0), walk_mat)
	_make_static_box(base, Vector3(-16.0, -0.15, 0), Vector3(8.0, 0.7, 480.0), walk_mat)
	_make_static_box(base, Vector3(86.0, -0.18, 0), Vector3(62.0, 0.64, 420.0), walk_mat)

	# Marine Drive sea wall
	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = BuildingPbrShader
	wall_mat.set_shader_parameter("base_color", Color(0.26, 0.27, 0.29))
	wall_mat.set_shader_parameter("wet_roughness", 0.42)
	_make_static_box(base, Vector3(-20.2, 0.65, -20.0), Vector3(0.8, 1.3, 300.0), wall_mat)

	# Animated Arabian Sea shader plane
	var sea := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(360.0, 620.0)
	sp.subdivide_width = 28
	sp.subdivide_depth = 40
	sea.mesh = sp
	sea.position = Vector3(-198.0, -0.92, 0)
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = OceanWaterShader
	sea.material_override = sea_mat
	base.add_child(sea)


func _build_marine_drive_district() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var md := _register_chunk("District_MarineDrive", Vector3(0, 0, 0), 170.0)

	# Art-Deco heritage & modern towers along Marine Drive east side
	for i in range(13):
		var z := -132.0 + i * 22.0
		if abs(z + 92.0) < 10.0 or abs(z - 12.0) < 10.0 or abs(z - 108.0) < 10.0:
			continue # Keep intersections open!
		var glb_path := "res://assets/models/mumbai_building_a.glb" if i % 2 == 0 else "res://assets/models/mumbai_building_b.glb"
		var bldg := _load_glb(glb_path)
		if bldg != null:
			bldg.position = Vector3(24.0 + rng.randf_range(0.0, 2.0), 0.2, z)
			bldg.rotation_degrees = Vector3(0, -90.0, 0)
			md.add_child(bldg)

	# BEST bus stops & street stalls
	for z in [-68.0, -12.0, 56.0]:
		var stop := _load_glb("res://assets/models/bus_stop.glb")
		if stop != null:
			stop.position = Vector3(14.5, 0.2, z)
			stop.rotation_degrees = Vector3(0, -90.0, 0)
			md.add_child(stop)

	for z in [-36.0, 38.0, 82.0]:
		var stall := _load_glb("res://assets/models/street_stall.glb")
		if stall != null:
			stall.position = Vector3(16.2, 0.2, z)
			stall.rotation_degrees = Vector3(0, -90.0, 0)
			md.add_child(stall)

	# Streetlamps + traffic signals at intersections
	for z in range(-156, 168, 28):
		for side in [-1, 1]:
			var lamp := _load_glb("res://assets/models/street_lamp.glb")
			var lx := -12.6 if side == -1 else 12.6
			if lamp != null:
				lamp.position = Vector3(lx, 0.15, float(z))
				lamp.rotation_degrees = Vector3(0, 90.0 if side == -1 else -90.0, 0)
				md.add_child(lamp)
			var light_pos := Vector3(lx + (1.4 if side == -1 else -1.4), 5.85, float(z))
			if abs(z) % 56 == 0:
				var ol := OmniLight3D.new()
				ol.position = light_pos
				ol.light_color = Color(1.0, 0.72, 0.28)
				ol.light_energy = 4.0
				ol.omni_range = 24.0
				md.add_child(ol)
				if time_weather_ref != null and time_weather_ref.has_method("register_street_light"):
					time_weather_ref.register_street_light(ol)
			_add_volumetric_cone(md, light_pos, Color(1.0, 0.72, 0.30))

	for iz in [-92.0, 12.0, 108.0]:
		var sig := _load_glb("res://assets/models/traffic_signal.glb")
		if sig != null:
			sig.position = Vector3(12.2, 0.15, iz - 8.5)
			sig.rotation_degrees = Vector3(0, 180.0, 0)
			md.add_child(sig)

	# Marine Drive railings, tetrapods & coastal palms
	for z in range(-150, 132, 16):
		var rail := _load_glb("res://assets/models/sea_railing.glb")
		if rail != null:
			rail.position = Vector3(-19.5, 0.2, float(z))
			rail.rotation_degrees = Vector3(0, 90.0, 0)
			md.add_child(rail)

	for i in range(22):
		var tp := _load_glb("res://assets/models/tetrapod.glb")
		if tp != null:
			tp.position = Vector3(-22.2 - rng.randf_range(0.0, 2.2), -0.4, -150.0 + i * 13.0)
			tp.rotation_degrees = Vector3(rng.randf_range(-16, 16), rng.randf_range(0, 360), rng.randf_range(-16, 16))
			md.add_child(tp)

	for z in range(-136, 136, 26):
		var palm := _load_glb("res://assets/models/palm_tree.glb")
		if palm != null:
			palm.position = Vector3(-16.2, 0.2, float(z))
			palm.rotation_degrees = Vector3(0, rng.randf_range(0, 360), 0)
			md.add_child(palm)


func _build_colaba_gateway_district() -> void:
	var c := _register_chunk("District_ColabaGateway", Vector3(-6, 0, -178), 110.0)
	var plaza_mat := ShaderMaterial.new()
	plaza_mat.shader = BuildingPbrShader
	plaza_mat.set_shader_parameter("base_color", Color(0.32, 0.28, 0.24))
	plaza_mat.set_shader_parameter("wet_roughness", 0.36)
	_make_static_box(c, Vector3(-6, -0.1, -182), Vector3(54, 0.6, 52), plaza_mat)

	var gw := _load_glb("res://assets/models/gateway_of_india.glb")
	if gw != null:
		gw.position = Vector3(-14.0, 0.2, -188.0)
		gw.rotation_degrees = Vector3(0, 90.0, 0)
		c.add_child(gw)

	# Heritage Art-Deco flanking Colaba plaza
	for z in [-164.0, -188.0]:
		var b := _load_glb("res://assets/models/mumbai_building_a.glb")
		if b != null:
			b.position = Vector3(24.0, 0.2, z)
			b.rotation_degrees = Vector3(0, -90.0, 0)
			c.add_child(b)

	# Plaza stall & roadside trees
	var stall := _load_glb("res://assets/models/street_stall.glb")
	if stall != null:
		stall.position = Vector3(11.0, 0.2, -168.0)
		stall.rotation_degrees = Vector3(0, -90.0, 0)
		c.add_child(stall)


func _build_fort_cst_district() -> void:
	var c := _register_chunk("District_FortCST", Vector3(78, 0, -92), 115.0)
	for z in [-132.0, -110.0, -68.0, -44.0]:
		var b := _load_glb("res://assets/models/mumbai_building_c.glb")
		if b != null:
			b.position = Vector3(84.0, 0.2, z)
			b.rotation_degrees = Vector3(0, -90.0, 0)
			c.add_child(b)
	for z in [-120.0, -60.0]:
		var tree := _load_glb("res://assets/models/roadside_tree.glb")
		if tree != null:
			tree.position = Vector3(53.0, 0.15, z)
			c.add_child(tree)


func _build_worli_cbd_district() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var c := _register_chunk("District_WorliCBD", Vector3(82, 0, 20), 115.0)
	for i in range(5):
		var z := -24.0 + i * 24.0
		var path := "res://assets/models/mumbai_building_d.glb" if i % 2 == 0 else "res://assets/models/mumbai_building_b.glb"
		var t := _load_glb(path)
		if t != null:
			t.position = Vector3(86.0 + rng.randf_range(0, 4.0), 0.2, z)
			t.rotation_degrees = Vector3(0, -90.0, 0)
			t.scale = Vector3(1.0, rng.randf_range(0.95, 1.3), 1.0)
			c.add_child(t)


func _build_dharavi_market_district() -> void:
	var c := _register_chunk("District_DharaviMarket", Vector3(80, 0, 128), 110.0)
	for i in range(7):
		var z := 84.0 + i * 13.0
		if abs(z - 108.0) < 9.0:
			continue
		var ch := _load_glb("res://assets/models/mumbai_building_e.glb")
		if ch != null:
			ch.position = Vector3(79.0 + (i % 2) * 3.0, 0.2, z)
			ch.rotation_degrees = Vector3(0, -90.0, 0)
			c.add_child(ch)
	for z in [94.0, 128.0, 152.0]:
		var st := _load_glb("res://assets/models/street_stall.glb")
		if st != null:
			st.position = Vector3(72.0, 0.2, z)
			st.rotation_degrees = Vector3(0, -90.0, 0)
			c.add_child(st)


func _build_juhu_beach_district() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var c := _register_chunk("District_JuhuBeach", Vector3(-34, 0, 178), 120.0)
	var sand_mat := StandardMaterial3D.new()
	sand_mat.albedo_color = Color(0.72, 0.60, 0.42)
	sand_mat.roughness = 0.92
	_make_static_box(c, Vector3(-38.0, -0.35, 178.0), Vector3(44.0, 0.5, 92.0), sand_mat)

	for i in range(10):
		var p := _load_glb("res://assets/models/palm_tree.glb")
		if p != null:
			p.position = Vector3(-24.0 - rng.randf_range(0, 20.0), -0.1, 140.0 + i * 8.0)
			p.rotation_degrees = Vector3(0, rng.randf_range(0, 360), 0)
			p.scale = Vector3.ONE * rng.randf_range(0.85, 1.25)
			c.add_child(p)


func _build_sea_link_landmark() -> void:
	var c := _register_chunk("Landmark_SeaLink", Vector3(-92, 0, -25), 260.0)
	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.32, 0.34, 0.40)
	pylon_mat.roughness = 0.52

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.88, 0.92, 1.0)
	cable_mat.emission_enabled = true
	cable_mat.emission = Color(0.75, 0.88, 1.0)
	cable_mat.emission_energy_multiplier = 3.0

	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(11.0, 1.6, 320.0)
	deck.mesh = dm
	deck.position = Vector3(-92.0, 8.5, -25.0)
	deck.material_override = pylon_mat
	c.add_child(deck)

	for pz in [-95.0, 45.0]:
		# A-frame twin legs
		for sx in [-4.2, 4.2]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(2.4, 52.0, 3.6)
			leg.mesh = lm
			leg.position = Vector3(-92.0 + sx * 0.55, 25.0, pz)
			leg.rotation_degrees = Vector3(0, 0, sx * 1.4)
			leg.material_override = pylon_mat
			c.add_child(leg)
		var cross := MeshInstance3D.new()
		var crm := BoxMesh.new()
		crm.size = Vector3(9.5, 2.8, 3.8)
		cross.mesh = crm
		cross.position = Vector3(-92.0, 32.0, pz)
		cross.material_override = pylon_mat
		c.add_child(cross)
		# Fanned stay cables
		for side in [-1, 1]:
			for k in range(4):
				var cable := MeshInstance3D.new()
				var cm := BoxMesh.new()
				cm.size = Vector3(0.24, 0.24, 34.0 + k * 9.0)
				cable.mesh = cm
				cable.position = Vector3(-92.0, 22.0 + k * 3.8, pz + side * (16.0 + k * 6.5))
				cable.rotation_degrees = Vector3(side * (34.0 + k * 4.5), 0.0, 0.0)
				cable.material_override = cable_mat
				c.add_child(cable)

	# Glowing Queen's Necklace bay curve along northern horizon
	var bead_mat := StandardMaterial3D.new()
	bead_mat.emission_enabled = true
	bead_mat.emission = Color(1.0, 0.72, 0.24)
	bead_mat.emission_energy_multiplier = 6.0
	for i in range(20):
		var t := float(i) / 19.0
		var ang := lerpf(0.0, 1.18, t)
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.85
		sm.height = 1.7
		b.mesh = sm
		b.position = Vector3(-18.0 - sin(ang) * 105.0, 2.8, -198.0 - (1.0 - cos(ang)) * 42.0)
		b.material_override = bead_mat
		c.add_child(b)
