extends CanvasLayer

signal start_pressed
signal hint_pressed
signal replay_pressed

var _interface: Control
var _title: Control
var _game: Control
var _complete: Control
var _chapter: Label
var _objective: Label
var _control_hint: Label
var _focus: Label
var _toast: Label
var _hint_button: Button
var _font: Font
var _toast_tween: Tween
var _last_focus_state := false


func _ready() -> void:
	layer = 30
	_font = load("res://assets/fonts/main_font.ttf")


func build() -> void:
	_interface = Control.new()
	_interface.name = "Interface"
	_interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_interface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_interface)
	_build_title()
	_build_game_overlay()
	_build_complete()


func show_title() -> void:
	_title.visible = true
	_game.visible = false
	_complete.visible = false


func begin_game() -> void:
	_title.visible = false
	_game.visible = true
	_complete.visible = false
	_hint_button.visible = true
	var fade := create_tween()
	_control_hint.modulate.a = 1.0
	fade.tween_interval(7.5)
	fade.tween_property(_control_hint, "modulate:a", 0.25, 1.4)


func set_chapter(chapter_text: String, objective_text: String, controls: String = "") -> void:
	_chapter.text = chapter_text
	_objective.text = objective_text
	if controls != "":
		_control_hint.text = controls


func set_resonance(closeness: float, aligned: bool, text: String) -> void:
	var visible_value := closeness > 0.82
	_focus.text = "◇  %s  ◇" % text
	var target_alpha := 0.0
	if aligned:
		target_alpha = 1.0
	elif visible_value:
		target_alpha = clampf((closeness - 0.82) * 1.2, 0.0, 0.22)
	_focus.modulate.a = target_alpha
	_last_focus_state = aligned


func lock_resonance() -> void:
	_focus.modulate.a = 1.0


func release_resonance() -> void:
	_focus.modulate.a = 0.0
	_last_focus_state = false


func show_toast(text: String, seconds := 3.0) -> void:
	_toast.text = text
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast.modulate.a = 0.0
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.22)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func show_complete() -> void:
	_game.visible = false
	_complete.visible = true
	_hint_button.visible = false


func _build_title() -> void:
	_title = Control.new()
	_title.name = "Title"
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_interface.add_child(_title)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.016, 0.035, 0.048, 0.56)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_title.add_child(shade)

	var halo := Panel.new()
	halo.anchor_left = 0.5
	halo.anchor_right = 0.5
	halo.anchor_top = 0.5
	halo.anchor_bottom = 0.5
	halo.offset_left = -290.0
	halo.offset_top = -220.0
	halo.offset_right = 290.0
	halo.offset_bottom = 220.0
	halo.add_theme_stylebox_override("panel", _panel(Color(0.025, 0.07, 0.085, 0.58), 180, Color(0.91, 0.69, 0.39, 0.16)))
	_title.add_child(halo)

	var micro := Label.new()
	micro.text = "A  DREAM  WITH  SIX  FACES"
	micro.anchor_left = 0.5
	micro.anchor_right = 0.5
	micro.offset_left = -220.0
	micro.offset_right = 220.0
	micro.offset_top = 86.0
	micro.offset_bottom = 108.0
	micro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	micro.add_theme_font_override("font", _font)
	micro.add_theme_font_size_override("font_size", 10)
	micro.add_theme_color_override("font_color", Color(0.91, 0.75, 0.53, 0.7))
	halo.add_child(micro)

	var title := Label.new()
	title.text = "折 界"
	title.anchor_left = 0.5
	title.anchor_right = 0.5
	title.offset_left = -230.0
	title.offset_right = 230.0
	title.offset_top = 123.0
	title.offset_bottom = 210.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color("#f6e7cd"))
	title.add_theme_color_override("font_shadow_color", Color(0.58, 0.20, 0.18, 0.38))
	title.add_theme_constant_override("shadow_offset_y", 5)
	halo.add_child(title)

	var line := ColorRect.new()
	line.anchor_left = 0.5
	line.anchor_right = 0.5
	line.offset_left = -56.0
	line.offset_right = 56.0
	line.offset_top = 216.0
	line.offset_bottom = 217.0
	line.color = Color(0.94, 0.68, 0.34, 0.62)
	halo.add_child(line)

	var story := Label.new()
	story.text = "六面都是家，六面都不是归途。\n把世界转到某个刚刚好的角度，门才会承认你。"
	story.anchor_left = 0.5
	story.anchor_right = 0.5
	story.offset_left = -265.0
	story.offset_right = 265.0
	story.offset_top = 239.0
	story.offset_bottom = 296.0
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.add_theme_font_override("font", _font)
	story.add_theme_font_size_override("font_size", 16)
	story.add_theme_color_override("font_color", Color(0.91, 0.87, 0.79, 0.82))
	story.add_theme_constant_override("line_spacing", 8)
	halo.add_child(story)

	var start := _primary_button("转动匣子")
	start.anchor_left = 0.5
	start.anchor_right = 0.5
	start.offset_left = -103.0
	start.offset_right = 103.0
	start.offset_top = 324.0
	start.offset_bottom = 372.0
	start.pressed.connect(func() -> void: start_pressed.emit())
	halo.add_child(start)

	var controls := Label.new()
	controls.text = "拖动旋转  ·  滚轮缩放  ·  点击发光处"
	controls.anchor_left = 0.5
	controls.anchor_right = 0.5
	controls.offset_left = -240.0
	controls.offset_right = 240.0
	controls.offset_top = 387.0
	controls.offset_bottom = 410.0
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_font_override("font", _font)
	controls.add_theme_font_size_override("font_size", 11)
	controls.add_theme_color_override("font_color", Color(0.82, 0.79, 0.71, 0.56))
	halo.add_child(controls)


func _build_game_overlay() -> void:
	_game = Control.new()
	_game.name = "Game"
	_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interface.add_child(_game)

	var brand := Label.new()
	brand.text = "折界"
	brand.position = Vector2(34, 24)
	brand.add_theme_font_override("font", _font)
	brand.add_theme_font_size_override("font_size", 21)
	brand.add_theme_color_override("font_color", Color("#f3e4cc"))
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(brand)

	_chapter = Label.new()
	_chapter.anchor_left = 0.5
	_chapter.anchor_right = 0.5
	_chapter.offset_left = -220.0
	_chapter.offset_right = 220.0
	_chapter.offset_top = 28.0
	_chapter.offset_bottom = 51.0
	_chapter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chapter.add_theme_font_override("font", _font)
	_chapter.add_theme_font_size_override("font_size", 12)
	_chapter.add_theme_color_override("font_color", Color(0.89, 0.74, 0.53, 0.66))
	_chapter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(_chapter)

	_objective = Label.new()
	_objective.anchor_left = 0.5
	_objective.anchor_right = 0.5
	_objective.anchor_top = 1.0
	_objective.anchor_bottom = 1.0
	_objective.offset_left = -390.0
	_objective.offset_right = 390.0
	_objective.offset_top = -78.0
	_objective.offset_bottom = -48.0
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.add_theme_font_override("font", _font)
	_objective.add_theme_font_size_override("font_size", 18)
	_objective.add_theme_color_override("font_color", Color("#f6e9d3"))
	_objective.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	_objective.add_theme_constant_override("outline_size", 4)
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(_objective)

	_control_hint = Label.new()
	_control_hint.anchor_left = 0.5
	_control_hint.anchor_right = 0.5
	_control_hint.anchor_top = 1.0
	_control_hint.anchor_bottom = 1.0
	_control_hint.offset_left = -350.0
	_control_hint.offset_right = 350.0
	_control_hint.offset_top = -43.0
	_control_hint.offset_bottom = -21.0
	_control_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_control_hint.add_theme_font_override("font", _font)
	_control_hint.add_theme_font_size_override("font_size", 11)
	_control_hint.add_theme_color_override("font_color", Color(0.84, 0.82, 0.76, 0.5))
	_control_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(_control_hint)

	var build_label := Label.new()
	build_label.text = "BUILD 10"
	build_label.anchor_left = 1.0
	build_label.anchor_right = 1.0
	build_label.anchor_top = 1.0
	build_label.anchor_bottom = 1.0
	build_label.offset_left = -92.0
	build_label.offset_right = -24.0
	build_label.offset_top = -29.0
	build_label.offset_bottom = -10.0
	build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	build_label.add_theme_font_override("font", _font)
	build_label.add_theme_font_size_override("font_size", 9)
	build_label.add_theme_color_override("font_color", Color(0.82, 0.79, 0.71, 0.28))
	build_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(build_label)

	_focus = Label.new()
	_focus.anchor_left = 0.5
	_focus.anchor_right = 0.5
	_focus.anchor_top = 0.5
	_focus.anchor_bottom = 0.5
	_focus.offset_left = -300.0
	_focus.offset_right = 300.0
	_focus.offset_top = 164.0
	_focus.offset_bottom = 195.0
	_focus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_focus.add_theme_font_override("font", _font)
	_focus.add_theme_font_size_override("font_size", 15)
	_focus.add_theme_color_override("font_color", Color("#f4c56c"))
	_focus.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.95))
	_focus.add_theme_constant_override("outline_size", 5)
	_focus.modulate.a = 0.0
	_focus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(_focus)

	_toast = Label.new()
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.anchor_top = 0.5
	_toast.anchor_bottom = 0.5
	_toast.offset_left = -360.0
	_toast.offset_right = 360.0
	_toast.offset_top = -176.0
	_toast.offset_bottom = -144.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_override("font", _font)
	_toast.add_theme_font_size_override("font_size", 13)
	_toast.add_theme_color_override("font_color", Color("#f2d59e"))
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(_toast)

	_hint_button = _round_button("?")
	_hint_button.anchor_left = 1.0
	_hint_button.anchor_right = 1.0
	_hint_button.offset_left = -65.0
	_hint_button.offset_top = 24.0
	_hint_button.offset_right = -27.0
	_hint_button.offset_bottom = 62.0
	_hint_button.pressed.connect(func() -> void: hint_pressed.emit())
	_game.add_child(_hint_button)


func _build_complete() -> void:
	_complete = Control.new()
	_complete.name = "Complete"
	_complete.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_complete.visible = false
	_interface.add_child(_complete)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.012, 0.028, 0.04, 0.56)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_complete.add_child(shade)

	var panel := Panel.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -300.0
	panel.offset_right = 300.0
	panel.offset_top = -175.0
	panel.offset_bottom = 175.0
	panel.add_theme_stylebox_override("panel", _panel(Color(0.025, 0.06, 0.075, 0.92), 24, Color(0.93, 0.71, 0.39, 0.32)))
	_complete.add_child(panel)

	var mark := Label.new()
	mark.text = "◇"
	mark.anchor_left = 0.5
	mark.anchor_right = 0.5
	mark.offset_left = -40.0
	mark.offset_right = 40.0
	mark.offset_top = 30.0
	mark.offset_bottom = 72.0
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_theme_font_override("font", _font)
	mark.add_theme_font_size_override("font_size", 32)
	mark.add_theme_color_override("font_color", Color("#f5c56b"))
	panel.add_child(mark)

	var title := Label.new()
	title.text = "门从来没有锁。"
	title.anchor_left = 0.5
	title.anchor_right = 0.5
	title.offset_left = -250.0
	title.offset_right = 250.0
	title.offset_top = 86.0
	title.offset_bottom = 125.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 27)
	title.add_theme_color_override("font_color", Color("#f5e8d2"))
	panel.add_child(title)

	var body := Label.new()
	body.text = "它只是等你把六个方向，\n看成一个方向。"
	body.anchor_left = 0.5
	body.anchor_right = 0.5
	body.offset_left = -230.0
	body.offset_right = 230.0
	body.offset_top = 148.0
	body.offset_bottom = 210.0
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_override("font", _font)
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color(0.9, 0.87, 0.8, 0.84))
	body.add_theme_constant_override("line_spacing", 7)
	panel.add_child(body)

	var replay := _primary_button("再看一次")
	replay.anchor_left = 0.5
	replay.anchor_right = 0.5
	replay.offset_left = -90.0
	replay.offset_right = 90.0
	replay.offset_top = 252.0
	replay.offset_bottom = 298.0
	replay.pressed.connect(func() -> void: replay_pressed.emit())
	panel.add_child(replay)


func _primary_button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color("#142228"))
	button.add_theme_color_override("font_hover_color", Color("#0b171a"))
	button.add_theme_stylebox_override("normal", _panel(Color("#e8b563"), 13, Color("#f7d690")))
	button.add_theme_stylebox_override("hover", _panel(Color("#f7cb84"), 13, Color("#fff0c9")))
	button.add_theme_stylebox_override("pressed", _panel(Color("#c99242"), 13, Color("#e7b96e")))
	button.add_theme_stylebox_override("focus", _panel(Color("#f7cb84"), 13, Color("#fff0c9")))
	return button


func _round_button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color("#ead8b5"))
	button.add_theme_color_override("font_hover_color", Color("#fff5dd"))
	button.add_theme_stylebox_override("normal", _panel(Color(0.025, 0.07, 0.085, 0.65), 18, Color(0.91, 0.69, 0.39, 0.24)))
	button.add_theme_stylebox_override("hover", _panel(Color(0.06, 0.12, 0.14, 0.82), 18, Color(0.95, 0.74, 0.42, 0.46)))
	button.add_theme_stylebox_override("pressed", _panel(Color(0.03, 0.08, 0.10, 0.9), 18, Color(0.95, 0.74, 0.42, 0.58)))
	return button


func _panel(color: Color, radius: int, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style
