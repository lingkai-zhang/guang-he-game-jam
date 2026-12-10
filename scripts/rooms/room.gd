extends Node2D

signal exit_requested
signal door_entered

@export var room_index: int = 0
@export var exit_enabled: bool = true
@export var has_door: bool = false

@onready var door: Area2D = $Door
@onready var exit_zone: Area2D = $ExitZone
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right

var _exit_triggered: bool = false
var _door_triggered: bool = false


func _ready() -> void:
	door.visible = has_door
	door.monitoring = false
	exit_zone.monitoring = false
	exit_zone.body_entered.connect(_on_exit_body_entered)
	door.body_entered.connect(_on_door_body_entered)


func arm_triggers() -> void:
	exit_zone.monitoring = exit_enabled
	door.monitoring = has_door


func get_entry_position(entry_side: int) -> Vector2:
	if entry_side < 0:
		return entry_right.global_position
	return entry_left.global_position


func _on_exit_body_entered(body: Node) -> void:
	if _exit_triggered or not exit_enabled:
		return
	if body.is_in_group("player"):
		_exit_triggered = true
		exit_requested.emit()


func _on_door_body_entered(body: Node) -> void:
	if _door_triggered or not has_door:
		return
	if body.is_in_group("player"):
		_door_triggered = true
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"door_open")
		door_entered.emit()
