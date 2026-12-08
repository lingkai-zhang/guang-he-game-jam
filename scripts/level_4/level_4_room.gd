extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)
signal popup_trap_started

@export var room_index: int = 0

@onready var popup_trigger: Area2D = $PopupTrigger
@onready var door_area: Area2D = $Door/DoorArea
@onready var door_glow: ColorRect = $Door/Glow
@onready var door_art: TextureRect = $Door/DoorArt

var _player: CharacterBody2D
var _triggered: bool = false
var _level_completed: bool = false


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	popup_trigger.monitoring = false
	door_area.monitoring = false
	popup_trigger.body_entered.connect(_on_popup_trigger_body_entered)
	door_area.body_entered.connect(_on_door_body_entered)
	if _player != null:
		_player.player_died.connect(_on_player_died)
		_player.respawned.connect(_on_player_respawned)


func arm_triggers() -> void:
	popup_trigger.monitoring = not _triggered
	door_area.monitoring = false


func reset_trap() -> void:
	_triggered = false
	popup_trigger.monitoring = true
	door_area.monitoring = false
	_paint_door(true)


func enable_door() -> void:
	door_area.monitoring = true
	_paint_door(false)
	narrative_event.emit("popups_cleared")


func get_entry_position(_entry_side: int) -> Vector2:
	return Vector2(170.0, 430.0)


func _on_popup_trigger_body_entered(body: Node) -> void:
	if _triggered or not body.is_in_group("player"):
		return
	_triggered = true
	popup_trigger.set_deferred("monitoring", false)
	popup_trap_started.emit()


func _on_player_died() -> void:
	_triggered = false
	popup_trigger.set_deferred("monitoring", false)
	door_area.set_deferred("monitoring", false)


func _on_player_respawned() -> void:
	_triggered = false
	popup_trigger.set_deferred("monitoring", true)
	door_area.set_deferred("monitoring", false)
	_paint_door(true)


func _paint_door(locked: bool) -> void:
	if locked:
		door_glow.color = Color("#38BDF8")
		door_art.modulate = Color(0.75, 0.88, 1.0)
	else:
		door_glow.color = Color("#FDE68A")
		door_art.modulate = Color(1.0, 0.95, 0.7)


func _on_door_body_entered(body: Node) -> void:
	if _level_completed or not body.is_in_group("player"):
		return
	_level_completed = true
	door_area.set_deferred("monitoring", false)
	level_completed.emit()
