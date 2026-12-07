extends Node

signal room_changed(room_index: int, entry_side: int, spawn_position: Vector2)
signal level_completed
signal narrative_event(event_id: String)

@export var room_one_scene: PackedScene
@export var room_two_scene: PackedScene
@export_range(2, 2, 1) var room_count: int = 2
@export var room_container_path: NodePath

var current_room_index: int = -1
var current_room: Node = null
var arm_triggered: bool = false
var portal_returned: bool = false
var _switch_pending: bool = false
var _portal_pending: bool = false


func start(start_room_index: int = 0) -> void:
	switch_room(start_room_index, 1)


func switch_room(target_room_index: int, entry_side: int = 1) -> void:
	target_room_index = clampi(target_room_index, 0, room_count - 1)
	if target_room_index == current_room_index and is_instance_valid(current_room):
		return

	if is_instance_valid(current_room):
		current_room.visible = false
		current_room.queue_free()
		current_room = null

	var container := get_node_or_null(room_container_path) as Node
	if container == null:
		push_error("Level5RoomManager could not resolve room_container_path.")
		return

	var room_scene := room_one_scene if target_room_index == 0 else room_two_scene
	var room := room_scene.instantiate()
	room.room_index = target_room_index
	if target_room_index == 0:
		room.arm_triggered = arm_triggered
		room.portal_returned = portal_returned
	container.add_child(room)

	current_room = room
	current_room_index = target_room_index
	_connect_room(room)

	var spawn_position: Vector2 = room.get_entry_position(entry_side)
	room_changed.emit(current_room_index, entry_side, spawn_position)
	_arm_room_after_teleport(room)


func _connect_room(room: Node) -> void:
	if room.has_signal("mechanism_triggered"):
		room.mechanism_triggered.connect(func() -> void: arm_triggered = true)
	if room.has_signal("exit_requested"):
		room.exit_requested.connect(_on_exit_requested)
	if room.has_signal("portal_entered"):
		room.portal_entered.connect(_on_portal_entered)
	if room.has_signal("level_completed"):
		room.level_completed.connect(func() -> void: level_completed.emit())
	if room.has_signal("narrative_event"):
		room.narrative_event.connect(func(event_id: String) -> void: narrative_event.emit(event_id))


func _arm_room_after_teleport(room: Node) -> void:
	await get_tree().physics_frame
	if is_instance_valid(room) and room == current_room:
		room.arm_triggers()


func _on_exit_requested() -> void:
	if _switch_pending or current_room_index >= room_count - 1:
		return
	_switch_pending = true
	call_deferred(&"_complete_exit_switch")


func _complete_exit_switch() -> void:
	_switch_pending = false
	switch_room(current_room_index + 1, 1)


func _on_portal_entered() -> void:
	if _portal_pending:
		return
	_portal_pending = true
	call_deferred(&"_complete_portal_return")


func _complete_portal_return() -> void:
	_portal_pending = false
	portal_returned = true
	narrative_event.emit("portal_returned")
	switch_room(0, 1)
