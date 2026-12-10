extends Node

@export var back_action: StringName = &"back_action"
@export var left_move_action: StringName = &"move_left"
@export_range(8.0, 16.0, 1.0) var step_distance: float = 12.0
@export_range(0.05, 0.3, 0.01) var step_duration: float = 0.12

@onready var player: CharacterBody2D = get_parent() as CharacterBody2D

var _sequence_running: bool = false


func _ready() -> void:
	player.respawned.connect(_on_player_respawned)


func _unhandled_input(event: InputEvent) -> void:
	# Mirrored, A / Left move right, and that rightward input is the back-death.
	var is_back_input := (
		event.is_action_pressed(back_action)
		or event.is_action_pressed(left_move_action)
	)
	if is_back_input and not _sequence_running and player.can_accept_back_action():
		get_viewport().set_input_as_handled()
		_run_back_sequence()


func trigger_back_sequence() -> void:
	if not _sequence_running:
		_run_back_sequence()


func _run_back_sequence() -> void:
	_sequence_running = true
	player.back_action_started.emit()
	player.begin_back_step()

	var back_direction: int = -player.forward_direction
	player.face_direction(back_direction)
	if player.visual.has_method("play_down"):
		player.visual.play_down()

	await get_tree().create_timer(0.04).timeout

	var step_target: float = player.position.x + (float(back_direction) * step_distance)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(player, "position:x", step_target, step_duration)
	await tween.finished

	var sprite: AnimatedSprite2D = player.visual
	if sprite.animation == &"down" and sprite.is_playing():
		await sprite.animation_finished

	player.die(&"self")


func _on_player_respawned() -> void:
	_sequence_running = false
