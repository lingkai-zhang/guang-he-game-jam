extends Node2D

signal exit_requested
signal level_completed

@export var room_index: int = 0

@onready var right_platform: StaticBody2D = $RightPlatform
@onready var fake_exit: Node2D = $FakeExit
@onready var pit_visual: Node2D = $PitVisual
@onready var pit_exit_zone: Area2D = $PitExitZone
@onready var spike_trap: Node2D = $SpikeTrap
@onready var spike_trigger: Area2D = $SpikeTrigger
@onready var spike_hazard: Area2D = $SpikeHazard
@onready var left_spikes: Node2D = $SpikeTrap/LeftSpikes
@onready var right_spikes: Node2D = $SpikeTrap/RightSpikes
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right

var _exit_triggered: bool = false
var _spike_triggered: bool = false
var _hazard_triggered: bool = false
var _separation_finished: bool = false
var _level_completed: bool = false
var _player: CharacterBody2D


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	var is_first_room := room_index == 0
	right_platform.visible = is_first_room
	for child in right_platform.get_children():
		if child is CollisionShape2D:
			child.disabled = not is_first_room

	fake_exit.visible = is_first_room
	pit_visual.visible = is_first_room
	spike_trap.visible = not is_first_room

	pit_exit_zone.monitoring = false
	spike_trigger.monitoring = false
	spike_hazard.monitoring = false
	pit_exit_zone.body_entered.connect(_on_pit_body_entered)
	spike_trigger.body_entered.connect(_on_spike_body_entered)
	spike_hazard.body_entered.connect(_on_spike_hazard_body_entered)


func _process(_delta: float) -> void:
	if room_index != 1 or _level_completed or not _separation_finished:
		return
	if _player == null or not is_instance_valid(_player):
		return
	if _player.position.y > 500.0:
		_level_completed = true
		level_completed.emit()


func arm_triggers() -> void:
	if room_index == 0:
		pit_exit_zone.monitoring = not _exit_triggered
	elif room_index == 1:
		spike_trigger.monitoring = not _spike_triggered
		spike_hazard.monitoring = not _separation_finished and not _hazard_triggered


func get_entry_position(entry_side: int) -> Vector2:
	if room_index == 0 and entry_side >= 0:
		return Vector2(170.0, 430.0)
	if entry_side < 0:
		return entry_right.global_position
	return entry_left.global_position


func _on_pit_body_entered(body: Node) -> void:
	if _exit_triggered or room_index != 0:
		return
	if body.is_in_group("player"):
		_exit_triggered = true
		pit_exit_zone.set_deferred("monitoring", false)
		exit_requested.emit()


func _on_spike_hazard_body_entered(body: Node) -> void:
	if _hazard_triggered or _separation_finished or room_index != 1:
		return
	if not body.is_in_group("player"):
		return
	if body.has_method("die"):
		_hazard_triggered = true
		spike_hazard.set_deferred("monitoring", false)
		body.die()


func _on_spike_body_entered(body: Node) -> void:
	if _spike_triggered or room_index != 1:
		return
	if not body.is_in_group("player"):
		return

	_spike_triggered = true
	spike_trigger.set_deferred("monitoring", false)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"break", -5.0, 1.18)
	var left_home := left_spikes.position
	var right_home := right_spikes.position

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(left_spikes, "position", left_home + Vector2(-140.0, 0.0), 0.35)
	tween.tween_property(right_spikes, "position", right_home + Vector2(140.0, 0.0), 0.35)
	await tween.finished
	_separation_finished = true
	spike_hazard.set_deferred("monitoring", false)
