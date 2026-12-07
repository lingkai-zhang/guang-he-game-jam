extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)

@export var room_index: int = 1

@onready var normal_view: Node2D = $NormalView
@onready var mirror_view: Node2D = $MirrorView
@onready var mirror_area: Area2D = $NormalView/MirrorArea
@onready var front_key: Area2D = $MirrorView/FrontKey
@onready var pit_key: Area2D = $MirrorView/PitKey
@onready var pit_hazard_left: Area2D = $MirrorView/PitHazardLeft
@onready var pit_hazard_right: Area2D = $MirrorView/PitHazardRight
@onready var true_gate: Node2D = $MirrorView/TrueGate
@onready var gate_area: Area2D = $MirrorView/TrueGate/GateArea
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right

var _player: CharacterBody2D
var _mirror_active: bool = false
var _keys_collected: int = 0
var _level_completed: bool = false
var _forward_death_announced: bool = false


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	_set_view_active(normal_view, true)
	_set_view_active(mirror_view, false)
	mirror_view.visible = false
	true_gate.visible = false
	mirror_area.monitoring = false
	front_key.monitoring = false
	pit_key.monitoring = false
	pit_hazard_left.monitoring = false
	pit_hazard_right.monitoring = false
	gate_area.monitoring = false

	mirror_area.body_entered.connect(_on_mirror_body_entered)
	front_key.body_entered.connect(_on_front_key_body_entered)
	pit_key.body_entered.connect(_on_pit_key_body_entered)
	pit_hazard_left.body_entered.connect(_on_pit_body_entered)
	pit_hazard_right.body_entered.connect(_on_pit_body_entered)
	gate_area.body_entered.connect(_on_gate_body_entered)
	if _player != null:
		_player.player_died.connect(_on_player_died)


func arm_triggers() -> void:
	mirror_area.monitoring = not _mirror_active
	if _mirror_active:
		front_key.monitoring = true
		pit_key.monitoring = true
		pit_hazard_left.monitoring = true
		pit_hazard_right.monitoring = true
		gate_area.monitoring = true_gate.visible


func _physics_process(_delta: float) -> void:
	if not _mirror_active or _level_completed or _player == null or not is_instance_valid(_player):
		return
	if not _player.is_dead and Input.is_action_pressed(&"move_right"):
		if not _forward_death_announced:
			_forward_death_announced = true
			narrative_event.emit("mirror_forward_death")
		_player.die()


func get_entry_position(entry_side: int) -> Vector2:
	if room_index == 1 and entry_side >= 0:
		return Vector2(170.0, 430.0)
	if entry_side < 0:
		return entry_right.global_position
	return entry_left.global_position


func _on_mirror_body_entered(body: Node) -> void:
	if _mirror_active or not body.is_in_group("player"):
		return
	_mirror_active = true
	mirror_area.set_deferred("monitoring", false)
	_set_view_active(normal_view, false)
	normal_view.visible = false
	mirror_view.visible = true
	_set_view_active(mirror_view, true)
	body.place_at(Vector2(880.0, 430.0))
	body.set_mirror_controls(true)
	front_key.set_deferred("monitoring", true)
	pit_key.set_deferred("monitoring", true)
	pit_hazard_left.set_deferred("monitoring", true)
	pit_hazard_right.set_deferred("monitoring", true)
	narrative_event.emit("mirror_crossed")


func _on_front_key_body_entered(body: Node) -> void:
	_collect_key(body, front_key, $MirrorView/FrontKey/KeyVisual)


func _on_pit_key_body_entered(body: Node) -> void:
	_collect_key(body, pit_key, $MirrorView/PitKey/KeyVisual)


func _collect_key(body: Node, key_area: Area2D, key_visual: Node) -> void:
	if not body.is_in_group("player") or not body.has_method("place_at"):
		return
	if not key_area.monitoring:
		return
	key_area.set_deferred("monitoring", false)
	key_visual.visible = false
	_keys_collected += 1
	if _keys_collected >= 2:
		true_gate.visible = true
		gate_area.monitoring = true
		narrative_event.emit("mirror_keys_collected")


func _on_pit_body_entered(body: Node) -> void:
	if _level_completed or not body.is_in_group("player"):
		return
	if body.has_method("die"):
		body.die()


func _on_player_died() -> void:
	if _player != null:
		_player.set_mirror_controls(false)


func _on_gate_body_entered(body: Node) -> void:
	if _level_completed or not body.is_in_group("player") or _keys_collected < 2:
		return
	_level_completed = true
	gate_area.set_deferred("monitoring", false)
	level_completed.emit()


func _set_view_active(view: Node, active: bool) -> void:
	for node in view.find_children("*", "CollisionShape2D", true, false):
		(node as CollisionShape2D).set_deferred("disabled", not active)
