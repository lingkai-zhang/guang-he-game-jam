extends Node2D

signal narrative_event(event_id: String)

@export var room_index: int = 2

@onready var fall_hazard: Area2D = $FallHazard
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right
@onready var player: CharacterBody2D = get_tree().get_first_node_in_group("player") as CharacterBody2D


func _ready() -> void:
	fall_hazard.monitoring = false
	fall_hazard.body_entered.connect(_on_fall_body_entered)


func _physics_process(_delta: float) -> void:
	if player == null or player.is_dead:
		return
	if player.position.y > 510.0 or player.position.x < -20.0 or player.position.x > 980.0:
		player.die()


func arm_triggers() -> void:
	fall_hazard.monitoring = true


func get_entry_position(entry_side: int) -> Vector2:
	if room_index == 2 and entry_side >= 0:
		return Vector2(80.0, 430.0)
	if entry_side < 0:
		return entry_right.global_position
	return entry_left.global_position


func _on_fall_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("die"):
		body.die()
