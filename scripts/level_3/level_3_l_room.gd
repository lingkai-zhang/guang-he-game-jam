extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)

@export var room_index: int = 3

@onready var exit_area: Area2D = $Exit

var _completed: bool = false


func _ready() -> void:
	exit_area.monitoring = false
	exit_area.body_entered.connect(_on_exit_body_entered)


func arm_triggers() -> void:
	exit_area.monitoring = not _completed


func get_entry_position(_entry_side: int) -> Vector2:
	return Vector2(180.0, 48.0)


func _on_exit_body_entered(body: Node) -> void:
	if _completed or not body.is_in_group("player"):
		return
	var manager := _room_manager()
	if manager == null or not manager.has_return_key:
		return
	_completed = true
	exit_area.set_deferred("monitoring", false)
	level_completed.emit()


func _room_manager() -> Node:
	var container := get_parent()
	if container == null or container.get_parent() == null:
		return null
	return container.get_parent().get_node_or_null("RoomManager")
