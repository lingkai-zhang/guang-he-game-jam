extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)

@export var room_index: int = 0

@onready var key_pickup: Area2D = $TrueKeyPickup
@onready var key_visual: Node2D = $TrueKeyPickup/KeyVisual
@onready var spike_hazard: Area2D = $SpikeHazard
@onready var true_gate: Node2D = $TrueGate
@onready var gate_area: Area2D = $TrueGate/GateArea
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right
@onready var gold_key: Area2D = $GoldKey
@onready var gold_visual: Node2D = $FakeKey
@onready var left_gate: Node2D = $LeftGate
@onready var left_gate_area: Area2D = $LeftGate/GateArea

var _player: CharacterBody2D
var _key_collected: bool = false
var _key_returned: bool = false
var _gate_enabled: bool = false
var _level_completed: bool = false
var _key_fell_announced: bool = false
var _gold_taken: bool = false
var _left_for_pit: bool = false


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	key_pickup.monitoring = false
	spike_hazard.monitoring = false
	gate_area.monitoring = false
	gold_key.monitoring = false
	left_gate_area.monitoring = false
	true_gate.visible = false
	left_gate.visible = false

	key_pickup.body_entered.connect(_on_key_body_entered)
	spike_hazard.body_entered.connect(_on_hazard_body_entered)
	gate_area.body_entered.connect(_on_gate_body_entered)
	gold_key.body_entered.connect(_on_gold_key_body_entered)
	left_gate_area.body_entered.connect(_on_left_gate_body_entered)
	if _player != null:
		_player.player_died.connect(_on_player_died)
		_player.respawned.connect(_on_player_respawned)


func arm_triggers() -> void:
	key_pickup.monitoring = not _key_collected
	spike_hazard.monitoring = true
	gate_area.monitoring = _gate_enabled
	gold_key.monitoring = not _gold_taken
	left_gate_area.monitoring = _gold_taken


func _process(_delta: float) -> void:
	if not _key_collected or _key_returned or _player == null or not is_instance_valid(_player):
		return
	if _player.is_on_floor() and _player.position.y <= 430.5:
		_key_returned = true
		_gate_enabled = true
		true_gate.visible = true
		gate_area.monitoring = true
		narrative_event.emit("key_returned")


func get_entry_position(entry_side: int) -> Vector2:
	if room_index == 0 and entry_side >= 0:
		return Vector2(170.0, 430.0)
	if entry_side < 0:
		return entry_right.global_position
	return entry_left.global_position


func _on_key_body_entered(body: Node) -> void:
	if _key_collected or not body.is_in_group("player"):
		return
	_key_collected = true
	key_visual.visible = false
	key_pickup.set_deferred("monitoring", false)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"key_pickup", 0.0, 1.12)


func _on_hazard_body_entered(body: Node) -> void:
	if _level_completed or not body.is_in_group("player"):
		return
	if _key_collected and not _key_returned and not _key_fell_announced:
		_key_fell_announced = true
		narrative_event.emit("key_fell")
	if body.has_method("die"):
		body.die()


func _on_player_died() -> void:
	_reset_key_state()


func _on_player_respawned() -> void:
	_reset_key_state()


func _reset_key_state() -> void:
	_key_collected = false
	_key_returned = false
	_gate_enabled = false
	_key_fell_announced = false
	_gold_taken = false
	_left_for_pit = false
	key_visual.visible = true
	gold_visual.visible = true
	true_gate.visible = false
	left_gate.visible = false
	key_pickup.set_deferred("monitoring", true)
	gold_key.set_deferred("monitoring", true)
	gate_area.set_deferred("monitoring", false)
	left_gate_area.set_deferred("monitoring", false)


func _on_gold_key_body_entered(body: Node) -> void:
	if _gold_taken or not body.is_in_group("player") or not body.reverse_movement_enabled:
		return
	_gold_taken = true
	gold_visual.visible = false
	gold_key.set_deferred("monitoring", false)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"key_pickup", -2.0, 0.88)
	var manager := _room_manager()
	if manager != null:
		manager.has_return_key = true
	left_gate.visible = true
	left_gate_area.monitoring = true


func _on_left_gate_body_entered(body: Node) -> void:
	if not _gold_taken or _left_for_pit or not body.is_in_group("player"):
		return
	_left_for_pit = true
	left_gate_area.set_deferred("monitoring", false)
	var manager := _room_manager()
	if manager != null and manager.has_method("request_room"):
		manager.request_room(2, 1)


func _room_manager() -> Node:
	var container := get_parent()
	if container == null or container.get_parent() == null:
		return null
	return container.get_parent().get_node_or_null("RoomManager")


func _on_gate_body_entered(body: Node) -> void:
	if _level_completed or not _gate_enabled or not body.is_in_group("player"):
		return
	_level_completed = true
	gate_area.set_deferred("monitoring", false)
	exit_requested.emit()
