extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)
signal mechanism_triggered

@export var room_index: int = 0
@export var arm_triggered: bool = false
@export var portal_returned: bool = false

@onready var arm_hand: Node2D = $MechanicalArm/ArmHand
@onready var arm_trigger: Area2D = $ArmTrigger
@onready var exit_area: Area2D = $ExitArea
@onready var coin: Node2D = $Coin
@onready var coin_pickup: Area2D = $CoinPickup
@onready var entry_left: Marker2D = $EntryPoints/Left
@onready var entry_right: Marker2D = $EntryPoints/Right

var _arm_animating: bool = false


func _ready() -> void:
	arm_trigger.monitoring = false
	exit_area.monitoring = false
	coin_pickup.monitoring = false
	arm_trigger.body_entered.connect(_on_arm_trigger_body_entered)
	exit_area.body_entered.connect(_on_exit_body_entered)
	coin_pickup.body_entered.connect(_on_coin_body_entered)
	_apply_state()


func arm_triggers() -> void:
	arm_trigger.monitoring = not arm_triggered
	exit_area.monitoring = arm_triggered and not portal_returned
	coin_pickup.monitoring = portal_returned


func get_entry_position(entry_side: int) -> Vector2:
	if room_index == 0 and portal_returned:
		return Vector2(20.0, 430.0)
	if entry_side < 0:
		return entry_right.global_position
	return entry_left.global_position


func _apply_state() -> void:
	if arm_triggered:
		arm_hand.position = Vector2(80.0, 60.0)
		coin.position = Vector2(80.0, 400.0)
	else:
		arm_hand.position = Vector2(500.0, 60.0)
		coin.position = Vector2(500.0, 400.0)
	coin.visible = true


func _on_arm_trigger_body_entered(body: Node) -> void:
	if _arm_animating or arm_triggered or not body.is_in_group("player"):
		return
	_arm_animating = true
	arm_trigger.set_deferred("monitoring", false)
	arm_triggered = true
	mechanism_triggered.emit()
	narrative_event.emit("arm_grabbed_goal")
	await _play_arm_sequence()
	_arm_animating = false
	exit_area.monitoring = true


func _play_arm_sequence() -> void:
	var drop_tween := create_tween()
	drop_tween.set_trans(Tween.TRANS_QUAD)
	drop_tween.set_ease(Tween.EASE_IN_OUT)
	drop_tween.tween_property(arm_hand, "position", Vector2(500.0, 380.0), 0.35)
	await drop_tween.finished

	coin.visible = false
	var carry_tween := create_tween()
	carry_tween.set_parallel(true)
	carry_tween.set_trans(Tween.TRANS_QUAD)
	carry_tween.set_ease(Tween.EASE_IN_OUT)
	carry_tween.tween_property(arm_hand, "position", Vector2(80.0, 380.0), 0.6)
	carry_tween.tween_property(coin, "position", Vector2(80.0, 400.0), 0.6)
	await carry_tween.finished
	coin.visible = true

	var lift_tween := create_tween()
	lift_tween.set_trans(Tween.TRANS_QUAD)
	lift_tween.set_ease(Tween.EASE_IN_OUT)
	lift_tween.tween_property(arm_hand, "position", Vector2(80.0, 60.0), 0.3)
	await lift_tween.finished


func _on_exit_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	exit_area.set_deferred("monitoring", false)
	exit_requested.emit()


func _on_coin_body_entered(body: Node) -> void:
	if not portal_returned or not body.is_in_group("player"):
		return
	coin_pickup.set_deferred("monitoring", false)
	coin.visible = false
	level_completed.emit()
