extends Node

const STORAGE_PATH := "user://settings.cfg"

var master_volume_percent: int = 80
var fullscreen_enabled: bool = false


func _ready() -> void:
	_load()
	call_deferred(&"_apply_all")


func set_master_volume_percent(value: int) -> void:
	master_volume_percent = clampi(value, 0, 100)
	_apply_volume()
	_save()


func set_fullscreen(enabled: bool) -> void:
	fullscreen_enabled = enabled
	_apply_fullscreen()
	_save()


func _apply_all() -> void:
	_apply_volume()
	_apply_fullscreen()


func _apply_volume() -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus < 0:
		return
	if master_volume_percent <= 0:
		AudioServer.set_bus_mute(master_bus, true)
		return
	AudioServer.set_bus_mute(master_bus, false)
	AudioServer.set_bus_volume_db(master_bus, linear_to_db(float(master_volume_percent) / 100.0))


func _apply_fullscreen() -> void:
	var mode := (
		DisplayServer.WINDOW_MODE_FULLSCREEN
		if fullscreen_enabled
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	DisplayServer.window_set_mode(mode)


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(STORAGE_PATH) != OK:
		return
	master_volume_percent = clampi(int(config.get_value("audio", "master_volume", 80)), 0, 100)
	fullscreen_enabled = bool(config.get_value("display", "fullscreen", false))


func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume_percent)
	config.set_value("display", "fullscreen", fullscreen_enabled)
	config.save(STORAGE_PATH)
