extends Node

const SAVE_PATH := "user://save_data.cfg"
const LEGACY_SETTINGS_PATH := "user://settings.cfg"
const LEGACY_ACHIEVEMENTS_PATH := "user://achievements.cfg"

var _config := ConfigFile.new()


func _ready() -> void:
	_load_or_migrate()


func get_value(section: String, key: String, default_value: Variant = null) -> Variant:
	return _config.get_value(section, key, default_value)


func has_section(section: String) -> bool:
	return _config.has_section(section)


func get_section_keys(section: String) -> PackedStringArray:
	if not _config.has_section(section):
		return PackedStringArray()
	return _config.get_section_keys(section)


func replace_sections(sections: Dictionary) -> void:
	for raw_section in sections:
		var section := str(raw_section)
		if _config.has_section(section):
			_config.erase_section(section)
		var values = sections[raw_section]
		if not values is Dictionary:
			continue
		for raw_key in values:
			_config.set_value(section, str(raw_key), values[raw_key])
	_save()


func get_save_path() -> String:
	return ProjectSettings.globalize_path(SAVE_PATH)


func _load_or_migrate() -> void:
	if _config.load(SAVE_PATH) == OK:
		return
	if FileAccess.file_exists(SAVE_PATH):
		push_warning("Save data exists but could not be loaded. Attempting legacy migration.")

	var migrated := false
	for legacy_path in [LEGACY_SETTINGS_PATH, LEGACY_ACHIEVEMENTS_PATH]:
		var legacy_config := ConfigFile.new()
		if legacy_config.load(legacy_path) != OK:
			continue
		for section in legacy_config.get_sections():
			for key in legacy_config.get_section_keys(section):
				_config.set_value(
					section,
					key,
					legacy_config.get_value(section, key)
				)
		migrated = true

	_config.set_value("meta", "format_version", 1)
	if migrated or not FileAccess.file_exists(SAVE_PATH):
		_save()


func _save() -> void:
	var error := _config.save(SAVE_PATH)
	if error != OK:
		push_error("Could not save user data to %s (error %d)." % [SAVE_PATH, error])
