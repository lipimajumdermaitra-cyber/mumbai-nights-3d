extends Node3D

# Lightweight ambient Mumbai traffic AI: Kaali-Peeli taxis, Auto-rickshaws, BEST buses, motorcycles.
# Obeys lanes, slows down for the player or vehicles ahead, and recycles seamlessly.

var agents: Array[Dictionary] = []
var signal_timer: float = 0.0
var red_light_active: bool = false


func spawn_traffic() -> void:
	var configs := [
		{ "glb": "res://assets/models/kaali_peeli_taxi.glb", "lane_x": -6.2, "dir": 1.0, "z": -120.0, "speed": 11.5 },
		{ "glb": "res://assets/models/auto_rickshaw.glb", "lane_x": -2.8, "dir": 1.0, "z": -38.0, "speed": 9.2 },
		{ "glb": "res://assets/models/best_bus.glb", "lane_x": 6.2, "dir": -1.0, "z": 68.0, "speed": 8.4 },
		{ "glb": "res://assets/models/kaali_peeli_taxi.glb", "lane_x": 2.8, "dir": -1.0, "z": 135.0, "speed": 12.2 },
		{ "glb": "res://assets/models/motorcycle.glb", "lane_x": -5.6, "dir": 1.0, "z": 52.0, "speed": 14.0 },
		{ "glb": "res://assets/models/auto_rickshaw.glb", "lane_x": 3.0, "dir": -1.0, "z": -64.0, "speed": 9.6 },
	]
	for cfg in configs:
		var node := _load_glb(cfg["glb"])
		if node == null:
			continue
		node.position = Vector3(cfg["lane_x"], 0.2, cfg["z"])
		node.rotation_degrees = Vector3(0, 180.0 if cfg["dir"] > 0.0 else 0.0, 0)
		add_child(node)
		agents.append({
			"node": node,
			"lane_x": cfg["lane_x"],
			"dir": cfg["dir"],
			"base_speed": cfg["speed"],
			"cur_speed": cfg["speed"],
		})


func _load_glb(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is PackedScene:
			return res.instantiate()
	return null


func update_traffic(delta: float, focus_pos: Vector3) -> void:
	signal_timer += delta
	if signal_timer >= 14.0:
		signal_timer = 0.0
		red_light_active = not red_light_active

	for a in agents:
		var n: Node3D = a["node"]
		var d: float = a["dir"]
		var target_spd: float = a["base_speed"]

		# Stop politely at intersection during red phase
		if red_light_active:
			for iz in [-92.0, 12.0, 108.0]:
				var diff: float = (iz - n.position.z) * d
				if diff > 4.0 and diff < 12.0:
					target_spd = 0.0
					break

		# Yield to player or driven vehicle if close ahead
		var to_p := focus_pos - n.position
		if abs(to_p.x) < 2.6 and (to_p.z * d) > 2.0 and (to_p.z * d) < 12.0:
			target_spd = 0.0

		# Keep safe spacing from other traffic in same lane
		for b in agents:
			if b == a or abs(b["lane_x"] - a["lane_x"]) > 1.5:
				continue
			var bn: Node3D = b["node"]
			var gap: float = (bn.position.z - n.position.z) * d
			if gap > 0.5 and gap < 13.0:
				target_spd = minf(target_spd, 0.0 if gap < 7.5 else b["cur_speed"])

		a["cur_speed"] = move_toward(a["cur_speed"], target_spd, 9.0 * delta)
		n.position.z += a["cur_speed"] * d * delta

		# Loop cleanly along Marine Drive
		if n.position.z > 205.0:
			n.position.z = -205.0
		elif n.position.z < -205.0:
			n.position.z = 205.0
