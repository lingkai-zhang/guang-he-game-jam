extends Node

const STORAGE_PATH := "user://achievements.cfg"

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


func _ready() -> void:
	_load()


func unlock(achievement_id: String) -> void:
	if achievement_id.is_empty() or _unlocked.has(achievement_id):
		return
	_unlocked[achievement_id] = true
	_save()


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


func get_achievements() -> Array:
	var result: Array = []
	for definition in ACHIEVEMENTS:
		var entry: Dictionary = definition.duplicate(true)
		entry["unlocked"] = is_unlocked(str(entry["id"]))
		result.append(entry)
	return result


func get_unlocked_count() -> int:
	var count := 0
	for definition in ACHIEVEMENTS:
		if is_unlocked(str(definition["id"])):
			count += 1
	return count


func get_total_count() -> int:
	return ACHIEVEMENTS.size()


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(STORAGE_PATH) != OK:
		return
	for achievement_id in config.get_section_keys("unlocked"):
		_unlocked[achievement_id] = true


func _save() -> void:
	var config := ConfigFile.new()
	for achievement_id in _unlocked:
		config.set_value("unlocked", achievement_id, true)
	config.save(STORAGE_PATH)
