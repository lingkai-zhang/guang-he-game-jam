extends Node

signal room_changed(room_index: int, entry_side: int, spawn_position: Vector2)
signal level_completed

@export var room_scene: PackedScene
@export_range(1, 64, 1) var room_count: int = 3
@export var room_container_path: NodePath

var current_room_index: int = -1
var current_room: Node = null
var _room_switch_pending: bool = false


func start(start_room_index: int = 0) -> void:
	switch_room(start_room_index, 1)


func switch_room(target_room_index: int, entry_side: int = 1) -> void:
	if room_scene == null:
		push_error("RoomManager requires room_scene.")
		return
	if room_count <= 0:
		push_error("RoomManager room_count must be at least 1.")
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
		push_error("RoomManager could not resolve room_container_path.")
		return

	var room := room_scene.instantiate()
	room.room_index = target_room_index
	room.exit_enabled = target_room_index < room_count - 1
	room.has_door = target_room_index == room_count - 1
	container.add_child(room)

	current_room = room
	current_room_index = target_room_index
	room.exit_requested.connect(_on_room_exit_requested)
	room.door_entered.connect(_on_room_door_entered)

	var spawn_position: Vector2 = room.get_entry_position(entry_side)
	room_changed.emit(current_room_index, entry_side, spawn_position)
	_arm_room_after_teleport(room)


func _arm_room_after_teleport(room: Node) -> void:
	await get_tree().physics_frame
	if is_instance_valid(room) and room == current_room:
		room.arm_triggers()


func get_room_spawn_position(entry_side: int) -> Vector2:
	if not is_instance_valid(current_room):
		return Vector2.ZERO
	return current_room.get_entry_position(entry_side)


func _on_room_exit_requested() -> void:
	if _room_switch_pending or current_room_index >= room_count - 1:
		return
	_room_switch_pending = true
	call_deferred(&"_complete_deferred_room_switch")


func _complete_deferred_room_switch() -> void:
	_room_switch_pending = false
	if current_room_index >= room_count - 1:
		return
	switch_room(current_room_index + 1, 1)


func _on_room_door_entered() -> void:
	if current_room_index == room_count - 1:
		level_completed.emit()
