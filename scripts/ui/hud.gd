extends CanvasLayer

@onready var fade_overlay: ColorRect = $Overlay/FadeOverlay
@onready var complete_panel: Control = $Overlay/CompletePanel
@onready var death_count_label: Label = $Overlay/DeathCountLabel

var _fade_tween: Tween = null


func _ready() -> void:
	fade_overlay.color.a = 0.0
	complete_panel.visible = false
	death_count_label.text = "死亡次数：0"


func set_death_count(total_deaths: int) -> void:
	death_count_label.text = "死亡次数：%d" % total_deaths


func set_room_label(_current_room: int, _total_rooms: int) -> void:
	pass


func fade_to_black(duration: float = 0.12) -> void:
	await _fade_overlay_to(1.0, duration)


func fade_from_black(duration: float = 0.25) -> void:
	await _fade_overlay_to(0.0, duration)


func flash_page_turn() -> void:
	if fade_overlay.color.a > 0.05:
		return
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"page_turn")
	_kill_fade_tween()

	fade_overlay.color.a = 0.58
	_fade_tween = create_tween()
	_fade_tween.set_trans(Tween.TRANS_QUAD)
	_fade_tween.set_ease(Tween.EASE_OUT)
	_fade_tween.tween_property(fade_overlay, "color:a", 0.0, 0.16)
	await _fade_tween.finished
	_fade_tween = null


func show_level_complete() -> void:
	complete_panel.visible = true


func _fade_overlay_to(alpha: float, duration: float) -> void:
	_kill_fade_tween()
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_overlay, "color:a", alpha, duration)
	await _fade_tween.finished
	_fade_tween = null


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
