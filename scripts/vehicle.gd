extends CharacterBody3D

@export var vehicle_name: String = "Kaali-Peeli Taxi"
@export var max_speed: float = 24.0
@export var acceleration: float = 16.0
@export var turn_speed: float = 2.1
@export var brake_power: float = 22.0

var is_driven: bool = false
var current_speed: float = 0.0
var throttle_input: float = 0.0
var steer_input: float = 0.0
var brake_input: bool = false
var exit_offset: Vector3 = Vector3(-2.3, 0.2, 0.0)

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var cam_rig: Node3D
var spring_arm: SpringArm3D
var chase_cam: Camera3D


func _ready() -> void:
	cam_rig = Node3D.new()
	cam_rig.name = "CamRig"
	cam_rig.position = Vector3(0.0, 2.2, 0.0)
	add_child(cam_rig)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = 7.2
	spring_arm.margin = 0.35
	spring_arm.rotation_degrees = Vector3(-14.0, 180.0, 0.0)
	cam_rig.add_child(spring_arm)

	chase_cam = Camera3D.new()
	chase_cam.name = "ChaseCam"
	chase_cam.fov = 68.0
	chase_cam.far = 420.0
	spring_arm.add_child(chase_cam)


func set_driven(active: bool) -> void:
	is_driven = active
	if active:
		chase_cam.current = true
	else:
		throttle_input = 0.0
		steer_input = 0.0
		brake_input = false


func get_exit_position() -> Vector3:
	return global_transform * exit_offset


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if is_driven:
		if abs(throttle_input) > 0.05:
			current_speed = move_toward(current_speed, throttle_input * max_speed, acceleration * delta)
		else:
			current_speed = move_toward(current_speed, 0.0, 7.5 * delta)

		if brake_input:
			current_speed = move_toward(current_speed, 0.0, brake_power * delta)

		if abs(current_speed) > 0.35:
			var dir_sign := 1.0 if current_speed >= 0.0 else -1.0
			var speed_factor := clampf(abs(current_speed) / 8.0, 0.35, 1.0)
			rotate_y(-steer_input * turn_speed * speed_factor * dir_sign * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, 10.0 * delta)

	var forward := global_transform.basis.z.normalized()
	velocity.x = forward.x * current_speed
	velocity.z = forward.z * current_speed
	move_and_slide()

	if is_driven and chase_cam != null:
		var target_fov := 68.0 + clampf(abs(current_speed) / max_speed, 0.0, 1.0) * 14.0
		chase_cam.fov = lerpf(chase_cam.fov, target_fov, 6.0 * delta)

	global_position.x = clampf(global_position.x, -120.0, 120.0)
	global_position.z = clampf(global_position.z, -240.0, 240.0)
