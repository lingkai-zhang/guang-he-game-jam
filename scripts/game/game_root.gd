extends Node2D

@export var room_manager_path: NodePath
@export var player_path: NodePath
@export var checkpoint_manager_path: NodePath
@export var hud_path: NodePath
@export var transition_manager_path: NodePath
@export var narrator_manager_path: NodePath

@onready var room_manager: Node = get_node(room_manager_path)
@onready var player: CharacterBody2D = get_node(player_path) as CharacterBody2D
@onready var checkpoint_manager: Node = get_node(checkpoint_manager_path)
@onready var hud: CanvasLayer = get_node(hud_path) as CanvasLayer
@onready var transition_manager: Node = get_node(transition_manager_path)
@onready var narrator_manager: Node = get_node(narrator_manager_path)

var _initialized: bool = false
var _level_completion_handled: bool = false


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
	if _level_completion_handled:
		return
	_level_completion_handled = true
	print("LEVEL COMPLETED")
	player.set_control_enabled(false)
	hud.show_level_complete()

	var achievements := get_node_or_null("/root/AchievementManager")
	if achievements != null and achievements.has_method("unlock_for_completed_scene"):
		achievements.unlock_for_completed_scene(scene_file_path)

	transition_manager.advance_after_level(scene_file_path, narrator_manager, hud)
