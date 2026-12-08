extends Node

signal room_changed(room_index: int, entry_side: int, spawn_position: Vector2)
signal level_completed
signal narrative_event(event_id: String)

@export var room_scene: PackedScene
@export var second_room_scene: PackedScene
@export var extra_room_scenes: Array[PackedScene] = []
@export_range(1, 32, 1) var room_count: int = 1
@export var room_container_path: NodePath

var current_room_index: int = -1
var current_room: Node = null
var has_return_key: bool = false
var _switch_pending: bool = false
var _pending_room_index: int = 0
var _pending_entry_side: int = 1


func _ready() -> void:
	call_deferred("_bind_player_death")


func _bind_player_death() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_signal("player_died") and not player.player_died.is_connected(_on_player_died):
		player.player_died.connect(_on_player_died)


func _on_player_died() -> void:
	has_return_key = false


func start(start_room_index: int = 0) -> void:
	switch_room(start_room_index, 1)


func switch_room(target_room_index: int, entry_side: int = 1) -> void:
	if room_scene == null:
		push_error("Level3RoomManager requires room_scene.")
		return

	target_room_index = clampi(target_room_index, 0, room_count - 1)
	if target_room_index == current_room_index and is_instance_valid(current_room):
		return

	if is_instance_valid(current_room):
		current_room.visible = false
		current_room.queue_free()
		current_room = null

	var container := get_node_or_null(room_container_path) as Node
	if container == null:
		push_error("Level3RoomManager could not resolve room_container_path.")
		return

	var scene_to_use := _scene_for_index(target_room_index)
	var room := scene_to_use.instantiate()
	room.room_index = target_room_index
	container.add_child(room)

	current_room = room
	current_room_index = target_room_index
	room.exit_requested.connect(_on_room_exit_requested)
	room.level_completed.connect(_on_room_level_completed)
	room.narrative_event.connect(_on_room_narrative_event)

	var spawn_position: Vector2 = room.get_entry_position(entry_side)
	room_changed.emit(current_room_index, entry_side, spawn_position)
	_arm_room_after_teleport(room)


func _scene_for_index(index: int) -> PackedScene:
	if index <= 0:
		return room_scene
	if index == 1 and second_room_scene != null:
		return second_room_scene
	var extra_index := index - (2 if second_room_scene != null else 1)
	if extra_index >= 0 and extra_index < extra_room_scenes.size():
		var extra := extra_room_scenes[extra_index]
		if extra != null:
			return extra
	return room_scene


func _arm_room_after_teleport(room: Node) -> void:
	await get_tree().physics_frame
	if is_instance_valid(room) and room == current_room:
		room.arm_triggers()


func request_room(target_room_index: int, entry_side: int = 1) -> void:
	if _switch_pending:
		return
	_switch_pending = true
	_pending_room_index = target_room_index
	_pending_entry_side = entry_side
	call_deferred(&"_complete_requested_room")


func _complete_requested_room() -> void:
	_switch_pending = false
	switch_room(_pending_room_index, _pending_entry_side)


func _on_room_exit_requested() -> void:
	if _switch_pending or current_room_index >= room_count - 1:
		return
	_switch_pending = true
	call_deferred(&"_complete_room_switch")


func _complete_room_switch() -> void:
	_switch_pending = false
	if current_room_index < room_count - 1:
		switch_room(current_room_index + 1, 1)


func _on_room_level_completed() -> void:
	level_completed.emit()


func _on_room_narrative_event(event_id: String) -> void:
	narrative_event.emit(event_id)
