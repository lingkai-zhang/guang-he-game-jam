extends Node2D

@export var room_manager_path: NodePath
@export var player_path: NodePath
@export var checkpoint_manager_path: NodePath
@export var hud_path: NodePath

@onready var room_manager: Node = get_node(room_manager_path)
@onready var player: CharacterBody2D = get_node(player_path) as CharacterBody2D
@onready var checkpoint_manager: Node = get_node(checkpoint_manager_path)
@onready var hud: CanvasLayer = get_node(hud_path) as CanvasLayer

var _initialized: bool = false


func _ready() -> void:
	room_manager.start(checkpoint_manager.checkpoint_room_index)
	player.place_at(checkpoint_manager.checkpoint_position)
	player.set_control_enabled(true)
	hud.set_room_label(checkpoint_manager.checkpoint_room_index + 1, room_manager.room_count)
	_initialized = true


func _on_room_changed(room_index: int, _entry_side: int, spawn_position: Vector2) -> void:
	player.set_control_enabled(false)
	player.place_at(spawn_position)

	if not _initialized or checkpoint_manager.is_respawning:
		return

	player.set_control_enabled(true)
	hud.set_room_label(room_index + 1, room_manager.room_count)
	hud.flash_page_turn()


func _on_level_completed() -> void:
	print("LEVEL COMPLETED")
	player.set_control_enabled(false)
	hud.show_level_complete()
