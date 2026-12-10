extends CharacterBody2D

signal player_died
signal respawned
signal back_action_started

@export var forward_direction: int = 1
@export var respawn_invulnerability: float = 0.35
@export var double_jump_enabled: bool = false
@export var reverse_movement_enabled: bool = false
@export var bidirectional_movement_enabled: bool = false
@export var back_action_enabled: bool = true

@onready var visual: AnimatedSprite2D = $Visual
@onready var motor: Node = $PlayerMotor

var control_enabled: bool = false
var is_dead: bool = false
var facing_direction: int = 1
var last_death_reason: StringName = &"generic"
var _invulnerability_left: float = 0.0


func _physics_process(delta: float) -> void:
	_invulnerability_left = maxf(0.0, _invulnerability_left - delta)
	if control_enabled and not is_dead:
		motor.physics_tick(delta)
	else:
		velocity = Vector2.ZERO


func set_control_enabled(enabled: bool) -> void:
	control_enabled = enabled and not is_dead
	if not control_enabled:
		velocity.x = 0.0


func can_accept_back_action() -> bool:
	return back_action_enabled and control_enabled and not is_dead and _invulnerability_left <= 0.0


func set_mirror_controls(enabled: bool) -> void:
	reverse_movement_enabled = enabled
	bidirectional_movement_enabled = false
	back_action_enabled = true
	forward_direction = -1 if enabled else 1
	face_direction(forward_direction)


func set_bidirectional_controls(enabled: bool) -> void:
	reverse_movement_enabled = false
	bidirectional_movement_enabled = enabled
	back_action_enabled = not enabled


func face_direction(direction: int) -> void:
	if direction == 0:
		return
	facing_direction = signi(direction)
	visual.scale = Vector2(float(facing_direction) * absf(visual.scale.x), absf(visual.scale.y))


func begin_back_step() -> void:
	control_enabled = false
	velocity = Vector2.ZERO


func die(reason: StringName = &"generic") -> void:
	if is_dead:
		return
	is_dead = true
	last_death_reason = reason
	control_enabled = false
	velocity = Vector2.ZERO
	player_died.emit()


func place_at(world_position: Vector2) -> void:
	global_position = world_position
	velocity = Vector2.ZERO


func respawn_at(world_position: Vector2) -> void:
	place_at(world_position)
	is_dead = false
	last_death_reason = &"generic"
	_invulnerability_left = respawn_invulnerability
	control_enabled = false
	if reverse_movement_enabled:
		set_mirror_controls(false)
	if visual.has_method("reset_to_idle"):
		visual.reset_to_idle()
	visual.modulate.a = 0.0
	face_direction(forward_direction)

	var tween := create_tween()
	tween.tween_property(visual, "modulate:a", 1.0, 0.25)
	await tween.finished

	if not is_inside_tree():
		return
	set_control_enabled(true)
	respawned.emit()
