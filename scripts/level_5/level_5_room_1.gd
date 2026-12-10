extends Node2D

signal exit_requested
signal level_completed
signal narrative_event(event_id: String)
signal mechanism_triggered

@export var room_index: int = 0
@export var arm_triggered: bool = false
@export var portal_returned: bool = false

const COIN_START_POSITION := Vector2(500.0, 400.0)
const COIN_DROP_POSITION := Vector2(80.0, 400.0)
const ARM_GRAB_POSITION_Y := 76.0
const ARM_CARRY_POSITION_Y := 58.0
const ARM_HIDDEN_POSITION_Y := -330.0

@onready var mechanical_arm: Node2D = $MechanicalArm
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
	mechanical_arm.visible = false
	mechanical_arm.position = Vector2.ZERO
	arm_hand.position = Vector2(COIN_START_POSITION.x, ARM_HIDDEN_POSITION_Y)
	coin.visible = true
	if arm_triggered:
		coin.position = COIN_DROP_POSITION
	else:
		coin.position = COIN_START_POSITION


func _on_arm_trigger_body_entered(body: Node) -> void:
	if _arm_animating or arm_triggered or not body.is_in_group("player"):
		return
	_arm_animating = true
	arm_trigger.set_deferred("monitoring", false)
	arm_triggered = true
	mechanism_triggered.emit()
	await _play_arm_sequence()
	_arm_animating = false
	exit_area.monitoring = true


func _play_arm_sequence() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	mechanical_arm.visible = true
	mechanical_arm.position = Vector2.ZERO
	coin.visible = true
	coin.position = COIN_START_POSITION
	arm_hand.position = Vector2(COIN_START_POSITION.x, ARM_HIDDEN_POSITION_Y)

	var extend_tween := create_tween()
	extend_tween.set_trans(Tween.TRANS_QUAD)
	extend_tween.set_ease(Tween.EASE_OUT)
	extend_tween.tween_property(
		arm_hand,
		"position:y",
		ARM_GRAB_POSITION_Y,
		0.42
	)
	await extend_tween.finished
	if audio != null:
		audio.play_sfx(&"key_pickup", -3.0, 0.92)
	narrative_event.emit("arm_grabbed_goal")

	var lift_tween := create_tween()
	lift_tween.set_parallel(true)
	lift_tween.set_trans(Tween.TRANS_QUAD)
	lift_tween.set_ease(Tween.EASE_IN_OUT)
	lift_tween.tween_property(
		arm_hand,
		"position:y",
		ARM_CARRY_POSITION_Y,
		0.18
	)
	lift_tween.tween_property(
		coin,
		"position:y",
		COIN_START_POSITION.y - (ARM_GRAB_POSITION_Y - ARM_CARRY_POSITION_Y),
		0.18
	)
	await lift_tween.finished

	var carry_tween := create_tween()
	carry_tween.set_parallel(true)
	carry_tween.set_trans(Tween.TRANS_QUAD)
	carry_tween.set_ease(Tween.EASE_IN_OUT)
	carry_tween.tween_property(
		arm_hand,
		"position:x",
		COIN_DROP_POSITION.x,
		0.65
	)
	carry_tween.tween_property(
		coin,
		"position:x",
		COIN_DROP_POSITION.x,
		0.65
	)
	await carry_tween.finished

	var lower_tween := create_tween()
	lower_tween.set_parallel(true)
	lower_tween.set_trans(Tween.TRANS_QUAD)
	lower_tween.set_ease(Tween.EASE_IN)
	lower_tween.tween_property(
		arm_hand,
		"position:y",
		ARM_GRAB_POSITION_Y,
		0.2
	)
	lower_tween.tween_property(coin, "position", COIN_DROP_POSITION, 0.2)
	await lower_tween.finished

	coin.position = COIN_DROP_POSITION
	coin.visible = true
	if audio != null:
		audio.play_sfx(&"key_pickup", -6.0, 0.78)
	var retract_tween := create_tween()
	retract_tween.set_trans(Tween.TRANS_QUAD)
	retract_tween.set_ease(Tween.EASE_IN)
	retract_tween.tween_property(
		arm_hand,
		"position:y",
		ARM_HIDDEN_POSITION_Y,
		0.38
	)
	await retract_tween.finished
	mechanical_arm.visible = false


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
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"key_pickup", 1.0, 1.18)
	level_completed.emit()
