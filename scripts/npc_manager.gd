extends Node3D

# Distance-simulated ambient Mumbai NPCs (pedestrians, commuters, vendors, traffic police).

var npcs: Array[Dictionary] = []
var sim_dist: float = 110.0


func spawn_npcs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var shirt_cols := [
		Color(0.86, 0.24, 0.22), Color(0.18, 0.56, 0.84), Color(0.92, 0.72, 0.18),
		Color(0.24, 0.68, 0.42), Color(0.76, 0.76, 0.82), Color(0.62, 0.34, 0.72),
	]
	for i in range(18):
		var is_west := i % 2 == 0
		var nx := (-15.2 + rng.randf_range(-1.4, 1.2)) if is_west else (15.4 + rng.randf_range(-1.2, 2.0))
		var nz := -140.0 + i * 16.5 + rng.randf_range(-4.0, 4.0)
		var spd := rng.randf_range(1.1, 2.1) if i % 5 != 0 else 0.0 # Vendors/guards stand idle
		var dir := 1.0 if i % 3 == 0 else -1.0
		var rig := _build_npc_mesh(shirt_cols[i % shirt_cols.size()], i % 5 == 0)
		rig["root"].position = Vector3(nx, 0.2, nz)
		rig["root"].rotation.y = 0.0 if dir > 0.0 else PI
		add_child(rig["root"])
		npcs.append({
			"root": rig["root"],
			"leg_l": rig["leg_l"],
			"leg_r": rig["leg_r"],
			"arm_l": rig["arm_l"],
			"arm_r": rig["arm_r"],
			"speed": spd,
			"dir": dir,
			"phase": rng.randf_range(0.0, TAU),
		})


func _build_npc_mesh(shirt_col: Color, is_guard: bool) -> Dictionary:
	var root := Node3D.new()
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.92, 0.88, 0.76) if is_guard else shirt_col
	s_mat.roughness = 0.68

	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.32, 0.26, 0.18) if is_guard else Color(0.12, 0.14, 0.20)
	p_mat.roughness = 0.78

	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.62, 0.42, 0.28)
	skin.roughness = 0.62

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.38, 0.56, 0.22)
	body.mesh = bm
	body.material_override = s_mat
	body.position = Vector3(0, 1.12, 0)
	root.add_child(body)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.125
	hm.height = 0.25
	head.mesh = hm
	head.material_override = skin
	head.position = Vector3(0, 1.56, 0)
	root.add_child(head)

	var leg_m := BoxMesh.new()
	leg_m.size = Vector3(0.13, 0.76, 0.15)
	var leg_l := MeshInstance3D.new()
	leg_l.mesh = leg_m
	leg_l.material_override = p_mat
	leg_l.position = Vector3(-0.10, 0.44, 0)
	root.add_child(leg_l)
	var leg_r := MeshInstance3D.new()
	leg_r.mesh = leg_m
	leg_r.material_override = p_mat
	leg_r.position = Vector3(0.10, 0.44, 0)
	root.add_child(leg_r)

	var arm_m := BoxMesh.new()
	arm_m.size = Vector3(0.09, 0.52, 0.10)
	var arm_l := MeshInstance3D.new()
	arm_l.mesh = arm_m
	arm_l.material_override = s_mat
	arm_l.position = Vector3(-0.25, 1.10, 0)
	root.add_child(arm_l)
	var arm_r := MeshInstance3D.new()
	arm_r.mesh = arm_m
	arm_r.material_override = s_mat
	arm_r.position = Vector3(0.25, 1.10, 0)
	root.add_child(arm_r)

	return { "root": root, "leg_l": leg_l, "leg_r": leg_r, "arm_l": arm_l, "arm_r": arm_r }


func update_npcs(delta: float, focus_pos: Vector3) -> void:
	for n in npcs:
		var root: Node3D = n["root"]
		var dist := root.global_position.distance_to(focus_pos)
		if dist > sim_dist:
			root.visible = false
			continue
		root.visible = true
		var spd: float = n["speed"]
		if spd > 0.05:
			var d: float = n["dir"]
			root.position.z += spd * d * delta
			if root.position.z > 165.0:
				n["dir"] = -1.0
				root.rotation.y = PI
			elif root.position.z < -165.0:
				n["dir"] = 1.0
				root.rotation.y = 0.0
			n["phase"] = float(n["phase"]) + delta * spd * 4.2
			var sw: float = sin(float(n["phase"])) * 0.45
			n["leg_l"].rotation.x = sw
			n["leg_r"].rotation.x = -sw
			n["arm_l"].rotation.x = -sw * 0.7
			n["arm_r"].rotation.x = sw * 0.7
