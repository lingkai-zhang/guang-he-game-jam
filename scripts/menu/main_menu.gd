extends Control

@onready var main_panel: VBoxContainer = $Center/Content/MainPanel
@onready var achievements_panel: VBoxContainer = $Center/Content/AchievementsPanel
@onready var settings_panel: VBoxContainer = $Center/Content/SettingsPanel
@onready var developers_panel: VBoxContainer = $Center/Content/DevelopersPanel
@onready var achievement_list: VBoxContainer = $Center/Content/AchievementsPanel/AchievementScroll/AchievementList
@onready var achievement_summary: Label = $Center/Content/AchievementsPanel/AchievementsSummary
@onready var fade_overlay: ColorRect = $FadeOverlay
@onready var volume_slider: HSlider = $Center/Content/SettingsPanel/VolumeSlider
@onready var volume_value: Label = $Center/Content/SettingsPanel/VolumeValue
@onready var fullscreen_toggle: CheckButton = $Center/Content/SettingsPanel/FullscreenToggle
@onready var start_button: Button = $Center/Content/MainPanel/StartButton

var _transitioning: bool = false

@onready var settings_manager: Node = get_node("/root/SettingsManager")
@onready var achievement_manager: Node = get_node("/root/AchievementManager")


func _ready() -> void:
	$Center/Content/MainPanel/StartButton.pressed.connect(_on_start_pressed)
	$Center/Content/MainPanel/AchievementsButton.pressed.connect(_show_achievements)
	$Center/Content/MainPanel/SettingsButton.pressed.connect(_show_settings)
	$Center/Content/MainPanel/DevelopersButton.pressed.connect(_show_developers)
	$Center/Content/MainPanel/QuitButton.pressed.connect(_on_quit_pressed)
	$Center/Content/AchievementsPanel/AchievementsBack.pressed.connect(_show_main)
	$Center/Content/SettingsPanel/SettingsBack.pressed.connect(_show_main)
	$Center/Content/DevelopersPanel/DevelopersBack.pressed.connect(_show_main)
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	for button in find_children("*", "Button", true, false):
		button.pressed.connect(_play_ui_click)

	volume_slider.value = settings_manager.master_volume_percent
	fullscreen_toggle.button_pressed = settings_manager.fullscreen_enabled
	_update_volume_label(int(volume_slider.value))
	_show_main()

	fade_overlay.visible = true
	fade_overlay.color = Color(0.0, 0.0, 0.0, 1.0)
	var tween := create_tween()
	tween.tween_property(fade_overlay, "color:a", 0.0, 0.35)
	await tween.finished
	fade_overlay.visible = false
	start_button.grab_focus()


func _show_main() -> void:
	if _transitioning:
		return
	main_panel.visible = true
	achievements_panel.visible = false
	settings_panel.visible = false
	developers_panel.visible = false
	start_button.grab_focus()


func _show_achievements() -> void:
	main_panel.visible = false
	settings_panel.visible = false
	developers_panel.visible = false
	achievements_panel.visible = true
	_refresh_achievements()
	$Center/Content/AchievementsPanel/AchievementsBack.grab_focus()


func _show_settings() -> void:
	main_panel.visible = false
	achievements_panel.visible = false
	developers_panel.visible = false
	settings_panel.visible = true
	volume_slider.grab_focus()


func _show_developers() -> void:
	main_panel.visible = false
	achievements_panel.visible = false
	settings_panel.visible = false
	developers_panel.visible = true
	$Center/Content/DevelopersPanel/DevelopersBack.grab_focus()


func _refresh_achievements() -> void:
	for child in achievement_list.get_children():
		child.queue_free()

	achievement_summary.text = "已解锁 %d / %d" % [
		achievement_manager.get_unlocked_count(),
		achievement_manager.get_total_count(),
	]
	for definition in achievement_manager.get_achievements():
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(500.0, 0.0)
		var unlocked := bool(definition["unlocked"])
		var progress_text := ""
		if definition.has("progress"):
			progress_text = "  隐藏剧情 %d/%d" % [
				int(definition["progress"]),
				int(definition["required"]),
			]
		label.text = "%s  %s — %s" % [
			"◆" if unlocked else "◇",
			str(definition["name"]),
			str(definition["description"]),
		] + progress_text
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override(
			"font_color",
			Color("#FDE68A") if unlocked else Color("#94A3B8")
		)
		achievement_list.add_child(label)


func _on_start_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	var death_counter := get_node_or_null("/root/DeathCounter")
	if death_counter != null:
		death_counter.reset()
	fade_overlay.visible = true
	var tween := create_tween()
	tween.tween_property(fade_overlay, "color:a", 1.0, 0.35)
	await tween.finished
	get_tree().change_scene_to_file("res://main.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()


func _play_ui_click() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"ui_click")


func _on_volume_changed(value: float) -> void:
	settings_manager.set_master_volume_percent(int(value))
	_update_volume_label(int(value))


func _update_volume_label(value: int) -> void:
	volume_value.text = "%d%%" % value


func _on_fullscreen_toggled(enabled: bool) -> void:
	settings_manager.set_fullscreen(enabled)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not main_panel.visible:
		get_viewport().set_input_as_handled()
		_show_main()
