extends Node

@export var move_speed: float = 150.0
@export var ground_acceleration: float = 1450.0
@export var ground_friction: float = 1900.0
@export var air_acceleration: float = 900.0
@export var air_friction: float = 500.0
@export var gravity: float = 1750.0
@export var jump_velocity: float = -520.0
@export var double_jump_velocity: float = -580.0
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12
@export_range(0.1, 1.0, 0.05) var jump_release_multiplier: float = 0.5
@export var max_fall_speed: float = 900.0

@onready var body: CharacterBody2D = get_parent() as CharacterBody2D

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _air_jumps_available: int = 0
var _air_launch_speed: float = 0.0


func physics_tick(delta: float) -> void:
	if body == null:
		return

	if Input.is_action_just_pressed(&"jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	var was_on_floor := body.is_on_floor()
	if was_on_floor:
		_coyote_timer = coyote_time
		if body.double_jump_enabled:
			_air_jumps_available = 1
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		body.velocity.y += gravity * delta

	if was_on_floor:
		_air_launch_speed = 0.0

	var raw_direction := Input.get_axis(&"move_left", &"move_right")
	if body.reverse_movement_enabled:
		raw_direction = -raw_direction
	var direction := raw_direction
	if body.reverse_movement_enabled:
		direction = minf(raw_direction, 0.0)
	elif not body.bidirectional_movement_enabled:
		direction = maxf(raw_direction, 0.0)
	if absf(direction) > 0.01:
		var target_speed := move_speed
		if not was_on_floor:
			target_speed = maxf(move_speed, _air_launch_speed)
		var acceleration := ground_acceleration if was_on_floor else air_acceleration
		body.velocity.x = move_toward(body.velocity.x, direction * target_speed, acceleration * delta)
		body.face_direction(signi(int(sign(direction))))
	else:
		var friction := ground_friction if was_on_floor else air_friction
		body.velocity.x = move_toward(body.velocity.x, 0.0, friction * delta)

	var jumped_this_tick := false
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		var platform_speed := absf(body.get_platform_velocity().x) if was_on_floor else 0.0
		_air_launch_speed = clampf(
			maxf(absf(body.velocity.x), move_speed) + platform_speed,
			move_speed,
			move_speed + 180.0
		)
		body.velocity.y = jump_velocity
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		jumped_this_tick = true
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"jump")

	if (
		body.double_jump_enabled
		and not was_on_floor
		and not jumped_this_tick
		and _air_jumps_available > 0
		and Input.is_action_just_pressed(&"jump")
	):
		body.velocity.y = double_jump_velocity
		_air_jumps_available -= 1
		_jump_buffer_timer = 0.0
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"double_jump")

	if Input.is_action_just_released(&"jump") and body.velocity.y < 0.0:
		body.velocity.y *= jump_release_multiplier

	body.velocity.y = minf(body.velocity.y, max_fall_speed)
	body.move_and_slide()
