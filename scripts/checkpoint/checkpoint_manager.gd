extends Node

signal checkpoint_changed(room_index: int, respawn_position: Vector2)
signal respawn_completed

@export_group("Initial Checkpoint")
@export var initial_checkpoint_room_index: int = 0
@export var initial_checkpoint_position: Vector2 = Vector2(80.0, 430.0)

@export_group("Scene References")
@export var player_path: NodePath
@export var room_manager_path: NodePath
@export var hud_path: NodePath

var checkpoint_room_index: int = 0
var checkpoint_position: Vector2 = Vector2.ZERO
var is_respawning: bool = false

@onready var player: CharacterBody2D = get_node(player_path) as CharacterBody2D
@onready var room_manager: Node = get_node(room_manager_path)
@onready var hud: CanvasLayer = get_node(hud_path) as CanvasLayer


func _ready() -> void:
	checkpoint_room_index = initial_checkpoint_room_index
	checkpoint_position = initial_checkpoint_position
	player.player_died.connect(_on_player_died)
	checkpoint_changed.emit(checkpoint_room_index, checkpoint_position)


func set_checkpoint(room_index: int, respawn_position: Vector2) -> void:
	checkpoint_room_index = room_index
	checkpoint_position = respawn_position
	checkpoint_changed.emit(checkpoint_room_index, checkpoint_position)


func _on_player_died() -> void:
	if is_respawning:
		return
	is_respawning = true

	await hud.fade_to_black(0.12)

	if room_manager.current_room_index != checkpoint_room_index:
		room_manager.switch_room(checkpoint_room_index, 1)
		await get_tree().process_frame

	hud.set_room_label(checkpoint_room_index + 1, room_manager.room_count)
	await player.respawn_at(checkpoint_position)
	await hud.fade_from_black(0.25)
	is_respawning = false
	respawn_completed.emit()
