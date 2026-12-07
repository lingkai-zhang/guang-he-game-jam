extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)

@export var room_index: int = 1

@onready var endpoint_area: Area2D = $EndpointArea
@onready var right_exit: Area2D = $RightExit
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right
@onready var player: CharacterBody2D = get_tree().get_first_node_in_group("player") as CharacterBody2D

var _completed: bool = false


func _ready() -> void:
	endpoint_area.monitoring = false
	right_exit.monitoring = false
	endpoint_area.body_entered.connect(_on_endpoint_body_entered)
	right_exit.body_entered.connect(_on_right_exit_body_entered)


func _physics_process(_delta: float) -> void:
	if _completed or player == null:
		return
	if player.is_on_floor() and player.position.x < 155.0:
		_complete_endpoint()


func arm_triggers() -> void:
	endpoint_area.monitoring = not _completed
	right_exit.monitoring = true


func get_entry_position(entry_side: int) -> Vector2:
	if room_index == 1 and entry_side >= 0:
		return Vector2(270.0, 300.0)
	if entry_side < 0:
		return entry_right.global_position
	return entry_left.global_position


func _on_endpoint_body_entered(body: Node) -> void:
	if _completed or not body.is_in_group("player"):
		return
	if body.position.x >= 155.0:
		return
	_complete_endpoint()


func _complete_endpoint() -> void:
	if _completed:
		return
	_completed = true
	endpoint_area.set_deferred("monitoring", false)
	level_completed.emit()


func _on_right_exit_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	right_exit.set_deferred("monitoring", false)
	exit_requested.emit()
