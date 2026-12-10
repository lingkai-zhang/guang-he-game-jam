extends Node

signal achievement_unlocked(achievement_id: String)

const HIDDEN_STORY_PATH := "res://data/hidden_story_achievements.json"

const ACHIEVEMENTS := [
	{
		"id": "level_1",
		"name": "别回头",
		"description": "完成第一关。",
	},
	{
		"id": "level_2",
		"name": "假底",
		"description": "完成第二关。",
	},
	{
		"id": "level_3",
		"name": "镜中真相",
		"description": "完成镜面关。",
	},
	{
		"id": "level_4",
		"name": "关闭所有窗口",
		"description": "清除第四关的所有弹窗。",
	},
	{
		"id": "level_5",
		"name": "绕路的意义",
		"description": "通过传送门并拿回金币。",
	},
	{
		"id": "level_6",
		"name": "正视过去",
		"description": "完成第六关并 Turn back。",
	},
]

var _unlocked: Dictionary = {}
var _all_achievements: Array = []
var _hidden_story_by_scene: Dictionary = {}
var _hidden_story_by_id: Dictionary = {}
var _seen_hidden_lines: Dictionary = {}


func _ready() -> void:
	_all_achievements = ACHIEVEMENTS.duplicate(true)
	_load_hidden_story_definitions()
	_load()


func unlock(achievement_id: String) -> void:
	if achievement_id.is_empty() or _unlocked.has(achievement_id):
		return
	_unlocked[achievement_id] = true
	_save()
	achievement_unlocked.emit(achievement_id)


func is_unlocked(achievement_id: String) -> bool:
	return _unlocked.has(achievement_id)


func unlock_for_completed_scene(scene_path: String) -> void:
	var scene_to_achievement := {
		"res://main.tscn": "level_1",
		"res://levels/level_2.tscn": "level_2",
		"res://levels/level_3.tscn": "level_3",
		"res://levels/level_4.tscn": "level_4",
		"res://levels/level_5.tscn": "level_5",
		"res://levels/level_6.tscn": "level_6",
	}
	if scene_to_achievement.has(scene_path):
		unlock(scene_to_achievement[scene_path])


func report_narration_line(scene_path: String, line_id: String) -> void:
	var config: Dictionary = _hidden_story_by_scene.get(scene_path, {})
	if config.is_empty():
		return

	var achievement_id := str(config.get("id", ""))
	if achievement_id.is_empty() or is_unlocked(achievement_id):
		return

	var required_lines := _string_array(config.get("required_lines", []))
	if not required_lines.has(line_id):
		return

	var seen_lines := _string_array(_seen_hidden_lines.get(achievement_id, []))
	if seen_lines.has(line_id):
		return
	seen_lines.append(line_id)
	_seen_hidden_lines[achievement_id] = seen_lines

	if _contains_all(seen_lines, required_lines):
		unlock(achievement_id)
	else:
		_save()


func get_hidden_story_progress(achievement_id: String) -> Dictionary:
	var config: Dictionary = _hidden_story_by_id.get(achievement_id, {})
	if config.is_empty():
		return {}

	var required_lines := _string_array(config.get("required_lines", []))
	var seen_lines := _string_array(_seen_hidden_lines.get(achievement_id, []))
	var completed := 0
	for line_id in required_lines:
		if seen_lines.has(line_id):
			completed += 1
	return {
		"completed": completed,
		"total": required_lines.size(),
	}


func get_achievements() -> Array:
	var result: Array = []
	for definition in _all_achievements:
		var entry: Dictionary = definition.duplicate(true)
		var achievement_id := str(entry["id"])
		entry["unlocked"] = is_unlocked(achievement_id)
		var progress := get_hidden_story_progress(achievement_id)
		if not progress.is_empty():
			entry["progress"] = int(progress["completed"])
			entry["required"] = int(progress["total"])
		result.append(entry)
	return result


func get_achievement(achievement_id: String) -> Dictionary:
	for achievement in get_achievements():
		if str(achievement.get("id", "")) == achievement_id:
			return achievement
	return {}


func get_unlocked_count() -> int:
	var count := 0
	for definition in _all_achievements:
		if is_unlocked(str(definition["id"])):
			count += 1
	return count


func get_total_count() -> int:
	return _all_achievements.size()


func _load_hidden_story_definitions() -> void:
	var file_text := FileAccess.get_file_as_string(HIDDEN_STORY_PATH)
	if file_text.is_empty():
		push_error("Hidden story achievement data could not be read: %s" % HIDDEN_STORY_PATH)
		return

	var json := JSON.new()
	if json.parse(file_text) != OK:
		push_error(
			"Hidden story achievement JSON parse error at line %d: %s"
			% [json.get_error_line(), json.get_error_message()]
		)
		return
	if not json.data is Dictionary:
		push_error("Hidden story achievement data must have an object root.")
		return

	var root := json.data as Dictionary
	var definitions = root.get("achievements", [])
	if not definitions is Array:
		push_error("Hidden story achievements must be an array.")
		return

	for raw_definition in definitions:
		if not raw_definition is Dictionary:
			continue
		var config := (raw_definition as Dictionary).duplicate(true)
		var achievement_id := str(config.get("id", ""))
		var scene_path := str(config.get("scene_path", ""))
		if achievement_id.is_empty() or scene_path.is_empty():
			continue
		_hidden_story_by_scene[scene_path] = config
		_hidden_story_by_id[achievement_id] = config
		_all_achievements.append({
			"id": achievement_id,
			"name": str(config.get("name", achievement_id)),
			"description": str(config.get("description", "")),
		})


func _load() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager == null:
		return
	if save_manager.has_section("unlocked"):
		for achievement_id in save_manager.get_section_keys("unlocked"):
			_unlocked[achievement_id] = true
	if save_manager.has_section("hidden_lines"):
		for achievement_id in save_manager.get_section_keys("hidden_lines"):
			var seen_lines = save_manager.get_value("hidden_lines", achievement_id, [])
			_seen_hidden_lines[achievement_id] = _string_array(seen_lines)


func _save() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager == null:
		return
	var unlocked_values: Dictionary = {}
	for achievement_id in _unlocked:
		unlocked_values[achievement_id] = true
	var hidden_values: Dictionary = {}
	for achievement_id in _seen_hidden_lines:
		hidden_values[achievement_id] = PackedStringArray(
			_string_array(_seen_hidden_lines[achievement_id])
		)
	save_manager.replace_sections({
		"unlocked": unlocked_values,
		"hidden_lines": hidden_values,
	})


func _string_array(value: Variant) -> Array:
	var result: Array = []
	if value is Array or value is PackedStringArray:
		for item in value:
			result.append(str(item))
	return result


func _contains_all(values: Array, required_values: Array) -> bool:
	for required_value in required_values:
		if not values.has(required_value):
			return false
	return true
