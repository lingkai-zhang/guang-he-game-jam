extends Node

@export var move_speed: float = 150.0
@export var ground_acceleration: float = 1450.0
@export var ground_friction: float = 1900.0
@export var gravity: float = 1750.0
@export var jump_velocity: float = -520.0
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12
@export_range(0.1, 1.0, 0.05) var jump_release_multiplier: float = 0.5
@export var max_fall_speed: float = 900.0

@onready var body: CharacterBody2D = get_parent() as CharacterBody2D

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0


func physics_tick(delta: float) -> void:
	if body == null:
		return

	if Input.is_action_just_pressed(&"jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	if body.is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		body.velocity.y += gravity * delta

	var direction := Input.get_axis(&"move_left", &"move_right")
	if absf(direction) > 0.01:
		body.velocity.x = move_toward(body.velocity.x, direction * move_speed, ground_acceleration * delta)
		body.face_direction(signi(int(sign(direction))))
	else:
		body.velocity.x = move_toward(body.velocity.x, 0.0, ground_friction * delta)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		body.velocity.y = jump_velocity
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0

	if Input.is_action_just_released(&"jump") and body.velocity.y < 0.0:
		body.velocity.y *= jump_release_multiplier

	body.velocity.y = minf(body.velocity.y, max_fall_speed)
	body.move_and_slide()
