extends Node2D

signal exit_requested
signal narrative_event(event_id: String)

@export var room_index: int = 0

@onready var wall: Node2D = $Wall
@onready var wall_area: Area2D = $Wall/WallArea
@onready var wall_visual: ColorRect = $Wall/WallVisual
@onready var magma_hazard: Area2D = $MagmaHazard
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right

var _wall_broken: bool = false


func _ready() -> void:
	wall_area.monitoring = false
	magma_hazard.monitoring = false
	wall_area.body_entered.connect(_on_wall_body_entered)
	magma_hazard.body_entered.connect(_on_magma_body_entered)


func arm_triggers() -> void:
	wall_area.monitoring = true
	magma_hazard.monitoring = true


func get_entry_position(_entry_side: int) -> Vector2:
	return Vector2(110.0, 430.0)


func _on_wall_body_entered(body: Node) -> void:
	if _wall_broken or not body.is_in_group("player"):
		return
	if body.is_on_floor() or body.velocity.x < 50.0:
		return
	_wall_broken = true
	wall_area.set_deferred("monitoring", false)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"break")
	narrative_event.emit("wall_broken")
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(wall_visual, "position:x", wall_visual.position.x + 10.0, 0.08)
	tween.tween_property(wall_visual, "position:x", wall_visual.position.x - 10.0, 0.08)
	tween.tween_property(wall_visual, "position:x", wall_visual.position.x + 8.0, 0.07)
	tween.tween_property(wall_visual, "modulate:a", 0.0, 0.18)
	await tween.finished
	exit_requested.emit()


func _on_magma_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("die"):
		body.die()
