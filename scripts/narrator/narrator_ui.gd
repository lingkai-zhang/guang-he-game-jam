extends CanvasLayer

@onready var root: Control = $Root
@onready var speaker_label: Label = $Root/PanelContent/SpeakerLabel
@onready var body_label: Label = $Root/PanelContent/BodyLabel

var _fade_tween: Tween = null
var _style_tween: Tween = null
var _body_base_position: Vector2


func _ready() -> void:
	_body_base_position = body_label.position
	root.visible = false
	root.modulate.a = 0.0


func show_line(text: String, style: String = "normal", speaker: String = "叙述者") -> void:
	_kill_tweens()
	root.visible = true
	speaker_label.text = speaker
	body_label.text = text
	_apply_style(style)

	root.modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(root, "modulate:a", 1.0, 0.12)
	await _fade_tween.finished

	if style == "shout":
		_play_shout_motion()


func hide_line() -> void:
	_kill_tweens()
	_fade_tween = create_tween()
	_fade_tween.tween_property(root, "modulate:a", 0.0, 0.16)
	await _fade_tween.finished
	root.visible = false


func get_visible_text() -> String:
	if not root.visible:
		return ""
	return body_label.text.strip_edges()


func _apply_style(style: String) -> void:
	match style:
		"shout":
			body_label.add_theme_color_override("font_color", Color("#FDBA74"))
			speaker_label.add_theme_color_override("font_color", Color("#F97316"))
		"soft":
			body_label.add_theme_color_override("font_color", Color("#CBD5E1"))
			speaker_label.add_theme_color_override("font_color", Color("#94A3B8"))
		_:
			body_label.add_theme_color_override("font_color", Color("#F8FAFC"))
			speaker_label.add_theme_color_override("font_color", Color("#FBBF24"))


func _play_shout_motion() -> void:
	body_label.position = _body_base_position
	_style_tween = create_tween()
	_style_tween.tween_property(body_label, "position:x", _body_base_position.x + 5.0, 0.035)
	_style_tween.tween_property(body_label, "position:x", _body_base_position.x - 4.0, 0.045)
	_style_tween.tween_property(body_label, "position:x", _body_base_position.x + 3.0, 0.045)
	_style_tween.tween_property(body_label, "position:x", _body_base_position.x, 0.06)


func _kill_tweens() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _style_tween != null and _style_tween.is_valid():
		_style_tween.kill()
	body_label.position = _body_base_position
