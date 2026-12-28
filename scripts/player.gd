extends CharacterBody3D

# Complete articulated rigged human character with procedural animation blending
# (Idle, Walk, Run, Sprint, Turn lean, Jump, Fall, Land squash, Crouch, Interact)
# plus SpringArm3D collision-avoiding third-person camera & cinematic mode.

@export var move_speed: float = 6.2
@export var sprint_speed: float = 10.6
@export var crouch_speed: float = 3.2
@export var jump_velocity: float = 6.2

var move_input: Vector2 = Vector2.ZERO
var sprint_active: bool = false
var crouch_active: bool = false
var cam_yaw: float = 0.0
var cam_pitch: float = -14.0
var cam_distance: float = 4.6
var cam_sensitivity: float = 1.0
var cinematic_mode: bool = false
var in_vehicle: bool = false
var interact_timer: float = 0.0
var stamina: float = 100.0
var health: float = 100.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 14.5)

var cam_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D

# Articulated rig nodes
var rig_root: Node3D
var pelvis: Node3D
var torso_pivot: Node3D
var head_pivot: Node3D
var arm_l: Node3D
var arm_r: Node3D
var forearm_l: Node3D
var forearm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var calf_l: Node3D
var calf_r: Node3D

var anim_phase: float = 0.0
var was_on_floor: bool = true
var land_squash: float = 0.0


func _ready() -> void:
	_build_articulated_character()
	_setup_camera()


func _make_mat(col: Color, rough: float = 0.62, metal: float = 0.04) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _build_articulated_character() -> void:
	rig_root = Node3D.new()
	add_child(rig_root)

	var jacket_mat := _make_mat(Color(0.88, 0.34, 0.14), 0.56)
	var shirt_mat := _make_mat(Color(0.92, 0.90, 0.86), 0.72)
	var denim_mat := _make_mat(Color(0.11, 0.17, 0.28), 0.78)
	var skin_mat := _make_mat(Color(0.66, 0.44, 0.30), 0.58)
	var hair_mat := _make_mat(Color(0.06, 0.05, 0.04), 0.74)
	var shoe_mat := _make_mat(Color(0.16, 0.16, 0.18), 0.48)
	var sole_mat := _make_mat(Color(0.92, 0.92, 0.90), 0.62)
	var pack_mat := _make_mat(Color(0.14, 0.22, 0.18), 0.76)
	var eye_mat := _make_mat(Color(0.04, 0.04, 0.05), 0.2)

	pelvis = Node3D.new()
	pelvis.position = Vector3(0, 0.88, 0)
	rig_root.add_child(pelvis)

	# Hip block / belt
	var hip_m := BoxMesh.new()
	hip_m.size = Vector3(0.36, 0.18, 0.22)
	_add_part(pelvis, hip_m, denim_mat, Vector3.ZERO)

	# Torso & jacket + inner shirt + backpack
	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0, 0.09, 0)
	pelvis.add_child(torso_pivot)

	var chest_m := BoxMesh.new()
	chest_m.size = Vector3(0.42, 0.52, 0.24)
	_add_part(torso_pivot, chest_m, jacket_mat, Vector3(0, 0.28, 0))

	var shirt_m := BoxMesh.new()
	shirt_m.size = Vector3(0.14, 0.44, 0.04)
	_add_part(torso_pivot, shirt_m, shirt_mat, Vector3(0, 0.29, 0.12))

	var pack_m := BoxMesh.new()
	pack_m.size = Vector3(0.30, 0.38, 0.14)
	_add_part(torso_pivot, pack_m, pack_mat, Vector3(0, 0.28, -0.18))

	# Neck & detailed head (hair, ears, nose, eyes)
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 0.56, 0)
	torso_pivot.add_child(head_pivot)

	var neck_m := CylinderMesh.new()
	neck_m.top_radius = 0.068
	neck_m.bottom_radius = 0.075
	neck_m.height = 0.14
	_add_part(head_pivot, neck_m, skin_mat, Vector3(0, 0.06, 0))

	var head_m := SphereMesh.new()
	head_m.radius = 0.135
	head_m.height = 0.28
	_add_part(head_pivot, head_m, skin_mat, Vector3(0, 0.22, 0))

	var hair_m := SphereMesh.new()
	hair_m.radius = 0.142
	hair_m.height = 0.19
	_add_part(head_pivot, hair_m, hair_mat, Vector3(0, 0.28, -0.02))

	for sx in [-0.045, 0.045]:
		var eye_m := SphereMesh.new()
		eye_m.radius = 0.017
		eye_m.height = 0.034
		_add_part(head_pivot, eye_m, eye_mat, Vector3(sx, 0.24, 0.122))

	var nose_m := BoxMesh.new()
	nose_m.size = Vector3(0.028, 0.055, 0.035)
	_add_part(head_pivot, nose_m, skin_mat, Vector3(0, 0.21, 0.135))

	for sx in [-0.135, 0.135]:
		var ear_m := BoxMesh.new()
		ear_m.size = Vector3(0.026, 0.06, 0.04)
		_add_part(head_pivot, ear_m, skin_mat, Vector3(sx, 0.22, 0))

	# Articulated Arms (upper arm -> forearm -> hand)
	var upper_arm_m := CylinderMesh.new()
	upper_arm_m.top_radius = 0.062
	upper_arm_m.bottom_radius = 0.052
	upper_arm_m.height = 0.30

	var forearm_m := CylinderMesh.new()
	forearm_m.top_radius = 0.05
	forearm_m.bottom_radius = 0.04
	forearm_m.height = 0.28

	var hand_m := BoxMesh.new()
	hand_m.size = Vector3(0.072, 0.10, 0.055)

	arm_l = Node3D.new()
	arm_l.position = Vector3(-0.27, 0.49, 0)
	torso_pivot.add_child(arm_l)
	_add_part(arm_l, upper_arm_m, jacket_mat, Vector3(0, -0.15, 0))
	forearm_l = Node3D.new()
	forearm_l.position = Vector3(0, -0.30, 0)
	arm_l.add_child(forearm_l)
	_add_part(forearm_l, forearm_m, skin_mat, Vector3(0, -0.14, 0))
	_add_part(forearm_l, hand_m, skin_mat, Vector3(0, -0.31, 0.01))

	arm_r = Node3D.new()
	arm_r.position = Vector3(0.27, 0.49, 0)
	torso_pivot.add_child(arm_r)
	_add_part(arm_r, upper_arm_m, jacket_mat, Vector3(0, -0.15, 0))
	forearm_r = Node3D.new()
	forearm_r.position = Vector3(0, -0.30, 0)
	arm_r.add_child(forearm_r)
	_add_part(forearm_r, forearm_m, skin_mat, Vector3(0, -0.14, 0))
	_add_part(forearm_r, hand_m, skin_mat, Vector3(0, -0.31, 0.01))

	# Articulated Legs (thigh -> calf -> sneaker)
	var thigh_m := CylinderMesh.new()
	thigh_m.top_radius = 0.088
	thigh_m.bottom_radius = 0.072
	thigh_m.height = 0.42

	var calf_m := CylinderMesh.new()
	calf_m.top_radius = 0.070
	calf_m.bottom_radius = 0.056
	calf_m.height = 0.40

	var shoe_m := BoxMesh.new()
	shoe_m.size = Vector3(0.125, 0.085, 0.24)
	var sole_m := BoxMesh.new()
	sole_m.size = Vector3(0.132, 0.028, 0.25)

	leg_l = Node3D.new()
	leg_l.position = Vector3(-0.105, -0.05, 0)
	pelvis.add_child(leg_l)
	_add_part(leg_l, thigh_m, denim_mat, Vector3(0, -0.21, 0))
	calf_l = Node3D.new()
	calf_l.position = Vector3(0, -0.42, 0)
	leg_l.add_child(calf_l)
	_add_part(calf_l, calf_m, denim_mat, Vector3(0, -0.20, 0))
	_add_part(calf_l, shoe_m, shoe_mat, Vector3(0, -0.40, 0.05))
	_add_part(calf_l, sole_m, sole_mat, Vector3(0, -0.445, 0.05))

	leg_r = Node3D.new()
	leg_r.position = Vector3(0.105, -0.05, 0)
	pelvis.add_child(leg_r)
	_add_part(leg_r, thigh_m, denim_mat, Vector3(0, -0.21, 0))
	calf_r = Node3D.new()
	calf_r.position = Vector3(0, -0.42, 0)
	leg_r.add_child(calf_r)
	_add_part(calf_r, calf_m, denim_mat, Vector3(0, -0.20, 0))
	_add_part(calf_r, shoe_m, shoe_mat, Vector3(0, -0.40, 0.05))
	_add_part(calf_r, sole_m, sole_mat, Vector3(0, -0.445, 0.05))


func _setup_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0, 1.52, 0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = cam_distance
	spring_arm.margin = 0.25
	spring_arm.rotation_degrees = Vector3(0, 180.0, 0)
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 64.0
	camera.far = 420.0
	spring_arm.add_child(camera)
	camera.current = true


func set_camera_distance(dist: float) -> void:
	cam_distance = clampf(dist, 2.8, 8.0)
	if spring_arm != null:
		spring_arm.spring_length = cam_distance


func toggle_cinematic() -> bool:
	cinematic_mode = not cinematic_mode
	set_camera_distance(6.2 if cinematic_mode else 4.6)
	return cinematic_mode


func trigger_jump() -> void:
	if is_on_floor() and not in_vehicle:
		velocity.y = jump_velocity
		crouch_active = false


func trigger_interact() -> void:
	if not in_vehicle:
		interact_timer = 0.55


func set_active(active: bool) -> void:
	in_vehicle = not active
	visible = active
	if has_node("CollisionShape3D"):
		$CollisionShape3D.disabled = not active
	if active:
		camera.current = true


func rotate_camera(dx: float, dy: float) -> void:
	cam_yaw -= dx * 0.26 * cam_sensitivity
	cam_pitch = clampf(cam_pitch - dy * 0.18 * cam_sensitivity, -40.0, 18.0)
	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)


func _physics_process(delta: float) -> void:
	if in_vehicle:
		return

	if cinematic_mode:
		cam_yaw += delta * 14.0
		cam_pivot.rotation_degrees = Vector3(-12.0, cam_yaw, 0.0)

	var floored := is_on_floor()
	if not floored:
		velocity.y -= gravity * delta
	else:
		if not was_on_floor:
			land_squash = 1.0
		velocity.y = 0.0
	was_on_floor = floored

	var basis := Basis(Vector3.UP, deg_to_rad(cam_yaw))
	var forward := basis.z
	var right := -basis.x
	var wish := forward * (-move_input.y) + right * move_input.x
	var move_mag := clampf(wish.length(), 0.0, 1.0)
	if move_mag > 0.01:
		wish = wish.normalized() * move_mag

	var sprinting := sprint_active and move_mag > 0.15 and not crouch_active and stamina > 4.0
	if sprinting:
		stamina = maxf(0.0, stamina - 18.0 * delta)
	else:
		stamina = minf(100.0, stamina + 14.0 * delta)

	var spd := crouch_speed if crouch_active else (sprint_speed if sprinting else move_speed)
	velocity.x = lerpf(velocity.x, wish.x * spd, 11.0 * delta)
	velocity.z = lerpf(velocity.z, wish.z * spd, 11.0 * delta)

	if move_mag > 0.12:
		var target_yaw := atan2(wish.x, wish.z)
		rig_root.rotation.y = lerp_angle(rig_root.rotation.y, target_yaw, 11.0 * delta)

	move_and_slide()
	global_position.x = clampf(global_position.x, -120.0, 120.0)
	global_position.z = clampf(global_position.z, -240.0, 240.0)

	_animate_rig(delta, move_mag, sprinting, floored)


func _animate_rig(delta: float, move_mag: float, sprinting: bool, floored: bool) -> void:
	land_squash = lerpf(land_squash, 0.0, 10.0 * delta)
	if interact_timer > 0.0:
		interact_timer = maxf(0.0, interact_timer - delta)

	var target_pelvis_y := 0.88 - (0.26 if crouch_active else 0.0) - land_squash * 0.14
	var target_torso_lean := 0.18 if sprinting else (0.28 if crouch_active else 0.05 * move_mag)

	if not floored:
		# Jump / Fall pose
		leg_l.rotation.x = lerpf(leg_l.rotation.x, -0.45, 10.0 * delta)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.35, 10.0 * delta)
		calf_l.rotation.x = lerpf(calf_l.rotation.x, 0.65, 10.0 * delta)
		calf_r.rotation.x = lerpf(calf_r.rotation.x, 0.25, 10.0 * delta)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, -0.85, 10.0 * delta)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, -0.65, 10.0 * delta)
	elif move_mag > 0.12:
		var freq := 13.5 if sprinting else (6.5 if crouch_active else 9.2)
		anim_phase += delta * freq * (0.65 + move_mag * 0.45)
		var amp := 0.82 if sprinting else (0.40 if crouch_active else 0.56)
		var sw := sin(anim_phase) * amp
		leg_l.rotation.x = sw
		leg_r.rotation.x = -sw
		calf_l.rotation.x = maxf(0.0, -cos(anim_phase)) * amp * 0.9
		calf_r.rotation.x = maxf(0.0, cos(anim_phase)) * amp * 0.9
		arm_l.rotation.x = -sw * 0.85
		arm_r.rotation.x = sw * 0.85 if interact_timer <= 0.0 else -1.55
		forearm_l.rotation.x = -0.35 - (0.35 if sprinting else 0.0)
		forearm_r.rotation.x = -0.35 - (0.35 if sprinting else 0.0)
		target_pelvis_y += abs(sin(anim_phase)) * (0.065 if sprinting else 0.035)
		torso_pivot.rotation.y = sin(anim_phase) * 0.08
	else:
		# Subtle idle breathing animation
		anim_phase += delta * 2.2
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, 10.0 * delta)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, 10.0 * delta)
		calf_l.rotation.x = lerpf(calf_l.rotation.x, 0.0, 10.0 * delta)
		calf_r.rotation.x = lerpf(calf_r.rotation.x, 0.0, 10.0 * delta)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, sin(anim_phase) * 0.03, 10.0 * delta)
		var r_target := -1.55 if interact_timer > 0.0 else -sin(anim_phase) * 0.03
		arm_r.rotation.x = lerpf(arm_r.rotation.x, r_target, 12.0 * delta)
		forearm_l.rotation.x = lerpf(forearm_l.rotation.x, -0.14, 10.0 * delta)
		forearm_r.rotation.x = lerpf(forearm_r.rotation.x, -0.45 if interact_timer > 0.0 else -0.14, 12.0 * delta)
		torso_pivot.rotation.y = lerpf(torso_pivot.rotation.y, 0.0, 8.0 * delta)
		target_pelvis_y += sin(anim_phase) * 0.012

	pelvis.position.y = lerpf(pelvis.position.y, target_pelvis_y, 12.0 * delta)
	torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, target_torso_lean, 10.0 * delta)
