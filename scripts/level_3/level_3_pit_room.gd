extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)

@export var room_index: int = 2

@onready var pit_portal: Area2D = $PitPortal
@onready var npc: Node2D = $Character1
@onready var mirror_item: ColorRect = $Character1/MirrorItem
@onready var dialogue: Label = $Dialogue

var _fell: bool = false
var _npc_started: bool = false
var _mirror_offered: bool = false
var _mirror_used: bool = false


func _ready() -> void:
	pit_portal.monitoring = false
	npc.visible = false
	mirror_item.visible = false
	dialogue.visible = false
	pit_portal.body_entered.connect(_on_pit_body_entered)


func arm_triggers() -> void:
	pit_portal.monitoring = not _fell


func _physics_process(_delta: float) -> void:
	if _npc_started or _fell:
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player == null or player.is_dead:
		return
	if player.is_on_floor() and player.position.x < 470.0 and player.position.y <= 431.0:
		_npc_started = true
		_drop_npc()


func get_entry_position(_entry_side: int) -> Vector2:
	return Vector2(820.0, 430.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _mirror_offered or _mirror_used or not event.is_action_pressed(&"use_mirror"):
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("set_mirror_controls"):
		return
	get_viewport().set_input_as_handled()
	_mirror_used = true
	mirror_item.visible = false
	dialogue.visible = false
	await _flash_screen()
	if is_instance_valid(player):
		player.set_mirror_controls(not player.reverse_movement_enabled)


func _on_pit_body_entered(body: Node) -> void:
	if _fell or not body.is_in_group("player"):
		return
	_fell = true
	pit_portal.set_deferred("monitoring", false)
	exit_requested.emit()


func _drop_npc() -> void:
	var rest_y := npc.position.y
	npc.position.y = -90.0
	npc.visible = true
	var tween := create_tween()
	tween.tween_property(npc, "position:y", rest_y, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	if not is_inside_tree():
		return
	dialogue.text = "敢倒着走，你的胆子真是肥嘟嘟的"
	dialogue.visible = true
	await get_tree().create_timer(2.4).timeout
	if not is_inside_tree() or _fell:
		return
	dialogue.text = "‘Character1’递给你一面镜子\n按下 F 使用镜子"
	mirror_item.visible = true
	_mirror_offered = true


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
