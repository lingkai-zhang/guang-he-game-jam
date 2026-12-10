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
@onready var death_counter: Node = get_node_or_null("/root/DeathCounter")
@onready var achievements: Node = get_node_or_null("/root/AchievementManager")

var _initialized: bool = false
var _level_completion_handled: bool = false


func _ready() -> void:
	room_manager.start(checkpoint_manager.checkpoint_room_index)
	player.place_at(checkpoint_manager.checkpoint_position)
	player.set_control_enabled(true)
	hud.set_room_label(checkpoint_manager.checkpoint_room_index + 1, room_manager.room_count)
	if death_counter != null:
		death_counter.track_player(player)
		if not death_counter.count_changed.is_connected(hud.set_death_count):
			death_counter.count_changed.connect(hud.set_death_count)
		hud.set_death_count(death_counter.get_death_count())
	if achievements != null and narrator_manager.has_signal("line_started"):
		narrator_manager.line_started.connect(_on_narration_line_started)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.track_player(player)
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
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"ending" if scene_file_path == "res://levels/level_6.tscn" else &"level_complete")

	if achievements != null and achievements.has_method("unlock_for_completed_scene"):
		achievements.unlock_for_completed_scene(scene_file_path)

	transition_manager.advance_after_level(scene_file_path, narrator_manager, hud)


func _on_narration_line_started(line_id: String) -> void:
	if achievements != null and achievements.has_method("report_narration_line"):
		achievements.report_narration_line(scene_file_path, line_id)
