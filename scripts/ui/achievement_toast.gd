extends CanvasLayer

@onready var achievement_manager: Node = get_node("/root/AchievementManager")
@onready var audio: Node = get_node("/root/AudioManager")
@onready var toast_panel: Control = $Root/AchievementToast
@onready var name_label: Label = $Root/AchievementToast/Content/NameLabel
@onready var description_label: Label = $Root/AchievementToast/Content/DescriptionLabel

var _pending_achievements: Array[String] = []
var _showing: bool = false


func _ready() -> void:
	toast_panel.visible = false
	toast_panel.pivot_offset = toast_panel.size * Vector2(1.0, 1.0)
	achievement_manager.achievement_unlocked.connect(_queue_achievement)


func _queue_achievement(achievement_id: String) -> void:
	_pending_achievements.append(achievement_id)
	if not _showing:
		_show_next()


func _show_next() -> void:
	if _showing or _pending_achievements.is_empty():
		return

	_showing = true
	var achievement_id := str(_pending_achievements.pop_front())
	var achievement: Dictionary = achievement_manager.get_achievement(achievement_id)
	if achievement.is_empty():
		_showing = false
		_show_next()
		return

	name_label.text = str(achievement.get("name", achievement_id))
	description_label.text = str(achievement.get("description", ""))
	toast_panel.visible = true
	toast_panel.modulate.a = 0.0
	toast_panel.scale = Vector2(0.94, 0.94)
	audio.play_sfx(&"achievement")

	var enter_tween := create_tween()
	enter_tween.set_parallel(true)
	enter_tween.set_trans(Tween.TRANS_QUAD)
	enter_tween.set_ease(Tween.EASE_OUT)
	enter_tween.tween_property(toast_panel, "modulate:a", 1.0, 0.22)
	enter_tween.tween_property(toast_panel, "scale", Vector2.ONE, 0.26)
	await enter_tween.finished

	await get_tree().create_timer(2.4).timeout

	var exit_tween := create_tween()
	exit_tween.set_trans(Tween.TRANS_QUAD)
	exit_tween.set_ease(Tween.EASE_IN)
	exit_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.28)
	await exit_tween.finished
	toast_panel.visible = false
	_showing = false
	_show_next()
