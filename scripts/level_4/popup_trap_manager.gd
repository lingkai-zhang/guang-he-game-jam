extends Node

signal trap_started
signal trap_cleared
signal yes_choice_death

@export var popup_scene: PackedScene
@export var popup_container_path: NodePath
@export var player_path: NodePath
@export_range(8, 120, 1) var cover_popup_count: int = 48
@export var initial_popup_position: Vector2 = Vector2(330.0, 150.0)

@onready var popup_container: Control = get_node(popup_container_path) as Control
@onready var player: CharacterBody2D = get_node(player_path) as CharacterBody2D

var _popups: Array[Control] = []
var _trap_running: bool = false
var _clearing: bool = false


func _ready() -> void:
	player.player_died.connect(_on_player_died)
	player.respawned.connect(_on_player_respawned)


func start_trap() -> void:
	if _trap_running or _clearing:
		return
	_trap_running = true
	_lock_player()
	_spawn_popup(initial_popup_position, 0.0, Vector2.ONE)
	trap_started.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _trap_running or _clearing:
		return

	if event.is_action_pressed(&"popup_yes"):
		get_viewport().set_input_as_handled()
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"ui_click", -3.0, 0.82)
		_run_yes_sequence()
	elif event.is_action_pressed(&"popup_no"):
		get_viewport().set_input_as_handled()
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"ui_click", -4.0, 1.08)
		var screen_size := get_viewport().get_visible_rect().size
		var random_position := Vector2(
			randf_range(-180.0, screen_size.x - 110.0),
			randf_range(-90.0, screen_size.y - 90.0)
		)
		var random_scale := Vector2.ONE * randf_range(0.82, 1.18)
		_spawn_popup(random_position, 0.0, random_scale)
		if _popups.size() >= cover_popup_count:
			_start_clear_sequence()


func _spawn_popup(position_value: Vector2, rotation_value: float, scale_value: Vector2) -> void:
	if popup_scene == null:
		push_error("PopupTrapManager requires popup_scene.")
		return
	var popup := popup_scene.instantiate() as Control
	popup_container.add_child(popup)
	popup.configure(_popups.size() + 1, _popups.size())
	popup.position = position_value
	popup.rotation = rotation_value
	popup.scale = scale_value
	popup.pivot_offset = popup.size * 0.5
	popup.z_index = _popups.size() + 1
	_popups.append(popup)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(
			&"popup_spawn",
			maxf(-10.0, -2.0 - float(_popups.size()) * 0.08),
			randf_range(0.94, 1.08)
		)


func _run_yes_sequence() -> void:
	_trap_running = false
	_clearing = true
	_lock_player()
	yes_choice_death.emit()

	var back_handler := player.get_node_or_null("BackActionHandler")
	if back_handler != null and back_handler.has_method("trigger_back_sequence"):
		back_handler.trigger_back_sequence()
	else:
		player.die()


func _start_clear_sequence() -> void:
	if _clearing:
		return
	_clearing = true
	_trap_running = false
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"popup_spawn", 2.0, 1.35)
	var snapshot := _popups.duplicate()
	for index in range(snapshot.size()):
		var popup: Control = snapshot[index]
		if not is_instance_valid(popup):
			continue
		popup.dismiss(0.075)
		var delay := maxf(0.015, 0.12 - float(index) * 0.004)
		await get_tree().create_timer(delay).timeout

	_popups.clear()
	_clearing = false
	_unlock_player()
	trap_cleared.emit()


func _lock_player() -> void:
	player.set_control_enabled(false)
	player.back_action_enabled = false


func _unlock_player() -> void:
	player.back_action_enabled = true
	player.set_control_enabled(true)


func _clear_popups_immediately() -> void:
	for popup in _popups:
		if is_instance_valid(popup):
			popup.queue_free()
	_popups.clear()


func _on_player_died() -> void:
	_trap_running = false
	_clearing = false
	_clear_popups_immediately()


func _on_player_respawned() -> void:
	_unlock_player()
