extends CharacterBody3D

@export var move_speed: float = 6.2
@export var sprint_speed: float = 10.5

var move_input: Vector2 = Vector2.ZERO
var sprint_active: bool = false
var cam_yaw: float = 0.0
var cam_pitch: float = -16.0
var in_vehicle: bool = false

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var cam_pivot: Node3D
var camera: Camera3D
var body_mesh: Node3D
var walk_phase: float = 0.0


func _ready() -> void:
	# Stylized articulated character mesh (jacket + jeans + head)
	body_mesh = Node3D.new()
	add_child(body_mesh)

	var jacket_mat := StandardMaterial3D.new()
	jacket_mat.albedo_color = Color(0.92, 0.36, 0.14)
	jacket_mat.roughness = 0.55

	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.10, 0.14, 0.22)
	pants_mat.roughness = 0.72

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.68, 0.46, 0.32)
	skin_mat.roughness = 0.60

	var torso := MeshInstance3D.new()
	var t_box := BoxMesh.new()
	t_box.size = Vector3(0.56, 0.72, 0.30)
	torso.mesh = t_box
	torso.material_override = jacket_mat
	torso.position = Vector3(0, 1.18, 0)
	body_mesh.add_child(torso)

	var head := MeshInstance3D.new()
	var h_sph := SphereMesh.new()
	h_sph.radius = 0.19
	h_sph.height = 0.38
	head.mesh = h_sph
	head.material_override = skin_mat
	head.position = Vector3(0, 1.76, 0)
	body_mesh.add_child(head)

	for sx in [-0.15, 0.15]:
		var leg := MeshInstance3D.new()
		var l_box := BoxMesh.new()
		l_box.size = Vector3(0.20, 0.78, 0.22)
		leg.mesh = l_box
		leg.material_override = pants_mat
		leg.position = Vector3(sx, 0.42, 0)
		body_mesh.add_child(leg)

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0, 1.65, 0)
	add_child(cam_pivot)

	camera = Camera3D.new()
	camera.fov = 66.0
	camera.far = 360.0
	camera.position = Vector3(0, 1.25, -4.6)
	camera.rotation_degrees = Vector3(-12.0, 180.0, 0.0)
	cam_pivot.add_child(camera)
	camera.current = true


func set_active(active: bool) -> void:
	in_vehicle = not active
	visible = active
	$CollisionShape3D.disabled = not active if has_node("CollisionShape3D") else false
	if active:
		camera.current = true


func rotate_camera(dx: float, dy: float) -> void:
	cam_yaw -= dx * 0.28
	cam_pitch = clampf(cam_pitch - dy * 0.18, -36.0, 14.0)
	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)


func _physics_process(delta: float) -> void:
	if in_vehicle:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var basis := Basis(Vector3.UP, deg_to_rad(cam_yaw))
	var forward := basis.z
	var right := -basis.x
	var wish := (forward * (-move_input.y) + right * move_input.x)
	if wish.length() > 1.0:
		wish = wish.normalized()

	var spd := sprint_speed if sprint_active else move_speed
	velocity.x = lerpf(velocity.x, wish.x * spd, 10.0 * delta)
	velocity.z = lerpf(velocity.z, wish.z * spd, 10.0 * delta)

	if wish.length() > 0.12:
		var target_yaw := atan2(wish.x, wish.z)
		body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, target_yaw, 10.0 * delta)
		walk_phase += delta * (12.0 if sprint_active else 8.0)
		body_mesh.position.y = abs(sin(walk_phase)) * 0.06
	else:
		body_mesh.position.y = lerpf(body_mesh.position.y, 0.0, 10.0 * delta)

	move_and_slide()
	global_position.x = clampf(global_position.x, -42.0, 42.0)
	global_position.z = clampf(global_position.z, -110.0, 110.0)
