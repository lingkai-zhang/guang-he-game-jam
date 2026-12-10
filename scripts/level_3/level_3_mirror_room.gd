extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)

@export var room_index: int = 1

@onready var mirror_area: Area2D = $Mirror
@onready var return_area: Area2D = $ReturnArea

var _mirrored: bool = false
var _returned: bool = false


func _ready() -> void:
	mirror_area.monitoring = false
	return_area.monitoring = false
	mirror_area.body_entered.connect(_on_mirror_body_entered)
	return_area.body_entered.connect(_on_return_body_entered)


func arm_triggers() -> void:
	mirror_area.monitoring = not _mirrored
	return_area.monitoring = _mirrored and not _returned


func get_entry_position(_entry_side: int) -> Vector2:
	return Vector2(340.0, 430.0)


func _on_mirror_body_entered(body: Node) -> void:
	if _mirrored or not body.is_in_group("player"):
		return
	_mirrored = true
	mirror_area.set_deferred("monitoring", false)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"portal_ready")
	narrative_event.emit("mirror_crossed")
	await _flash_screen()
	if not is_instance_valid(body) or not body.has_method("set_mirror_controls"):
		return
	body.set_mirror_controls(true)
	if not _returned:
		return_area.monitoring = true


func _on_return_body_entered(body: Node) -> void:
	if not _mirrored or _returned or not body.is_in_group("player"):
		return
	_returned = true
	return_area.set_deferred("monitoring", false)
	var manager := _room_manager()
	if manager != null and manager.has_method("request_room"):
		manager.request_room(0, 1)


func _room_manager() -> Node:
	var container := get_parent()
	if container == null or container.get_parent() == null:
		return null
	return container.get_parent().get_node_or_null("RoomManager")


func _flash_screen() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	var rect := ColorRect.new()
	rect.color = Color(1, 1, 1, 0.92)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	add_child(layer)
	var tween := create_tween()
	tween.tween_property(rect, "color:a", 0.0, 0.28)
	await tween.finished
	if is_instance_valid(layer):
		layer.queue_free()
