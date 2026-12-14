class_name Player
extends CharacterBody3D

const WALK_SPEED := 5.0
const RUN_SPEED := 8.5
const MOUSE_SENSITIVITY := 0.0022
const GRAVITY := 22.0
const PITCH_LIMIT := 1.43

var camera: Camera3D
var pitch := 0.0
var _camera_base := Vector3(0.0, 1.62, 0.0)
var _shake_time := 0.0
var _shake_power := 0.0
var _step_timer := 0.0


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.75

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = capsule
	collision.position.y = 0.875
	add_child(collision)

	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.position = Vector3(0.0, 1.62, 0.0)
	camera.fov = 70.0
	camera.current = true
	add_child(camera)
	_camera_base = camera.position

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if camera == null:
		return
	if _shake_time > 0.0:
		_shake_time -= delta
		var ratio := clampf(_shake_time / 0.25, 0.0, 1.0)
		camera.position = _camera_base + Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			0.0
		) * _shake_power * ratio
	else:
		camera.position = _camera_base


func add_shake(power: float, duration: float) -> void:
	_shake_power = maxf(_shake_power, power)
	_shake_time = maxf(_shake_time, duration)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENSITIVITY, -PITCH_LIMIT, PITCH_LIMIT)
		camera.rotation.x = pitch
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		pass


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var input := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		input.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		input.y += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		input.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		input.x += 1.0

	var direction := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var speed := RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()

	if is_on_floor() and direction.length() > 0.1:
		_step_timer -= delta
		if _step_timer <= 0.0:
			AudioManager.play_sfx("step", randf_range(0.85, 1.15), -12.0)
			_step_timer = 0.34 if speed > 7.0 else 0.46
	else:
		_step_timer = 0.0
