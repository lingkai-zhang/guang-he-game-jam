extends Node

signal respawn_completed

@export var initial_checkpoint_room_index: int = 0
@export var initial_checkpoint_position: Vector2 = Vector2(100.0, 430.0)
@export var player_path: NodePath
@export var room_manager_path: NodePath
@export var hud_path: NodePath

var checkpoint_room_index: int = 0
var checkpoint_position: Vector2 = Vector2(100.0, 430.0)
var is_respawning: bool = false

var _has_moved_right: bool = false
var _room_two_start: Vector2 = Vector2(270.0, 430.0)
var _last_safe_position: Vector2 = Vector2(270.0, 430.0)
var _last_x: float = 0.0

@onready var player: CharacterBody2D = get_node(player_path) as CharacterBody2D
@onready var room_manager: Node = get_node(room_manager_path)
@onready var hud: CanvasLayer = get_node(hud_path) as CanvasLayer


func _ready() -> void:
	checkpoint_room_index = initial_checkpoint_room_index
	checkpoint_position = initial_checkpoint_position
	player.player_died.connect(_on_player_died)
	room_manager.room_changed.connect(_on_room_changed)
	_last_x = player.position.x


func _process(_delta: float) -> void:
	if room_manager.current_room_index != 1 or is_respawning:
		return
	if Input.is_action_pressed(&"move_right") or player.position.x > _last_x + 0.1:
		_has_moved_right = true
	_last_x = player.position.x
	if player.is_on_floor():
		_last_safe_position = player.position


func _on_room_changed(room_index: int, _entry_side: int, spawn_position: Vector2) -> void:
	if room_index == 1:
		player.set_bidirectional_controls(false)
		_room_two_start = Vector2(270.0, 430.0)
		_last_safe_position = _room_two_start
		_has_moved_right = false
	elif room_index == 2:
		player.set_bidirectional_controls(false)
	elif room_index == 3:
		player.set_bidirectional_controls(false)
	else:
		player.set_bidirectional_controls(false)
	_last_x = spawn_position.x


func _on_player_died() -> void:
	if is_respawning:
		return
	is_respawning = true

	var current_room: int = room_manager.current_room_index
	var target_room := 0
	var target_position := checkpoint_position

	if current_room == 1:
		target_room = 1
		if not _has_moved_right and player.position.x < _room_two_start.x:
			target_position = _last_safe_position
		else:
			target_position = _room_two_start
	elif current_room == 2:
		target_room = 1
		target_position = _room_two_start
	elif current_room == 3:
		if player.last_death_reason == &"self":
			target_room = 1
			target_position = _room_two_start
		else:
			target_room = 3
			target_position = Vector2(80.0, 430.0)

	await hud.fade_to_black(0.12)
	if room_manager.current_room_index != target_room:
		room_manager.switch_room(target_room, 1)
		await get_tree().process_frame
	await player.respawn_at(target_position)
	_last_x = target_position.x
	_last_safe_position = target_position
	_has_moved_right = false
	await hud.fade_from_black(0.25)
	is_respawning = false
	respawn_completed.emit()
