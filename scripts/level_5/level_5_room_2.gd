extends Node2D

signal portal_entered
signal narrative_event(event_id: String)

@export var room_index: int = 1

@onready var plate_area: Area2D = $PlateArea
@onready var portal: Node2D = $Portal
@onready var portal_area: Area2D = $Portal/PortalArea
@onready var fall_hazard: Area2D = $FallHazard
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right

var _portal_ready: bool = false


func _ready() -> void:
	plate_area.monitoring = false
	portal_area.monitoring = false
	fall_hazard.monitoring = false
	portal.set_active(false)
	plate_area.body_entered.connect(_on_plate_body_entered)
	portal_area.body_entered.connect(_on_portal_body_entered)
	fall_hazard.body_entered.connect(_on_fall_body_entered)


func arm_triggers() -> void:
	plate_area.monitoring = not _portal_ready
	portal_area.monitoring = _portal_ready
	fall_hazard.monitoring = true


func get_entry_position(entry_side: int) -> Vector2:
	if room_index == 1 and entry_side >= 0:
		return Vector2(80.0, 430.0)
	if entry_side < 0:
		return entry_right.global_position
	return entry_left.global_position


func _on_plate_body_entered(body: Node) -> void:
	if _portal_ready or not body.is_in_group("player"):
		return
	_portal_ready = true
	plate_area.set_deferred("monitoring", false)
	portal.set_active(true)
	portal_area.set_deferred("monitoring", true)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"portal_ready")
	narrative_event.emit("parkour_portal_ready")


func _on_portal_body_entered(body: Node) -> void:
	if not _portal_ready or not body.is_in_group("player"):
		return
	portal_area.set_deferred("monitoring", false)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"portal_enter")
	portal_entered.emit()


func _on_fall_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("die"):
		body.die()
