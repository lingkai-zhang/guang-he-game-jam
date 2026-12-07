extends Node

signal line_started(line_id: String)
signal line_finished(line_id: String)
signal level_narration_finished

const PRIORITY_IDLE := 10
const PRIORITY_OPENING := 20
const PRIORITY_LEVEL_COMPLETE := 60
const PRIORITY_EVENT := 80
const PRIORITY_DEATH := 100

@export_file("*.json") var narration_file: String = "res://data/level_1_narration.json"
@export var player_path: NodePath
@export var room_manager_path: NodePath
@export var checkpoint_manager_path: NodePath
@export var narrator_ui_path: NodePath

@onready var player: CharacterBody2D = get_node(player_path) as CharacterBody2D
@onready var room_manager: Node = get_node(room_manager_path)
@onready var checkpoint_manager: Node = get_node(checkpoint_manager_path)
@onready var narrator_ui: CanvasLayer = get_node(narrator_ui_path) as CanvasLayer

var _data: Dictionary = {}
var _line_queue: Array[Dictionary] = []
var _active_entry: Dictionary = {}
var _active_priority: int = 0
var _active_elapsed: float = 0.0
var _active_phase: String = ""
var _opening_remaining: int = 0
var _idle_enabled: bool = false
var _idle_elapsed: float = 0.0
var _next_idle_index: int = 0
var _last_player_x: float = 0.0
var _death_count: int = 0
var _pending_death_line: bool = false
var _level_completed: bool = false
var _level_complete_lines_pending: int = 0


func _ready() -> void:
	if not _load_narration_file():
		return

	player.player_died.connect(_on_player_died)
	player.back_action_started.connect(_on_back_action_started)
	room_manager.room_changed.connect(_on_room_changed)
	room_manager.level_completed.connect(_on_level_completed)
	if room_manager.has_signal("narrative_event"):
		room_manager.narrative_event.connect(play_event)
	checkpoint_manager.respawn_completed.connect(_on_respawn_completed)
	_last_player_x = player.position.x
	call_deferred(&"_begin_opening")


func _process(delta: float) -> void:
	_process_narration(delta)
	_process_idle(delta)


func _begin_opening() -> void:
	await get_tree().process_frame
	var opening_entries := _opening_entries()
	_opening_remaining = opening_entries.size()
	_idle_enabled = opening_entries.is_empty()

	for entry in opening_entries:
		_queue_entry(entry, "opening", PRIORITY_OPENING)


func _process_idle(delta: float) -> void:
	if not _idle_enabled or _level_completed:
		return
	if checkpoint_manager.is_respawning or player.is_dead or not player.control_enabled:
		_last_player_x = player.position.x
		return

	var moved := (
		Input.is_action_pressed(&"move_right")
		or Input.is_action_pressed(&"jump")
		or Input.is_action_pressed(&"back_action")
		or absf(player.position.x - _last_player_x) > 0.5
		or not player.is_on_floor()
	)
	_last_player_x = player.position.x

	if moved:
		_reset_idle_wait()
		return

	_idle_elapsed += delta
	var idle_entries := _idle_entries()
	while _next_idle_index < idle_entries.size():
		var entry: Dictionary = idle_entries[_next_idle_index]
		var threshold := float(entry.get("after_seconds", 0.0))
		if _idle_elapsed < threshold:
			break
		_next_idle_index += 1
		_queue_entry(entry, "idle", PRIORITY_IDLE)


func _process_narration(delta: float) -> void:
	if not _active_entry.is_empty() and _queued_priority_is_higher():
		_interrupt_active_entry()

	if _active_entry.is_empty() and not _line_queue.is_empty():
		_take_next_entry()

	if _active_entry.is_empty():
		return

	_active_elapsed += delta
	if _active_phase == "delay":
		if _active_elapsed >= maxf(0.0, float(_active_entry.get("delay_before", 0.0))):
			_show_active_entry()
	elif _active_phase == "hold":
		if _active_elapsed >= maxf(0.1, float(_active_entry.get("hold", 2.5))):
			_finish_active_entry()


func _queue_entry(entry: Dictionary, tag: String, priority: int) -> void:
	var incoming_text := str(entry.get("text", "")).strip_edges()
	if not incoming_text.is_empty():
		if incoming_text == narrator_ui.get_visible_text():
			return
		for queued_entry in _line_queue:
			if str(queued_entry.get("text", "")).strip_edges() == incoming_text:
				return

	var queued_entry := entry.duplicate(true)
	queued_entry["_queue_tag"] = tag
	queued_entry["_priority"] = priority
	_line_queue.append(queued_entry)


func _queued_priority_is_higher() -> bool:
	for entry in _line_queue:
		if int(entry.get("_priority", 0)) > _active_priority:
			return true
	return false


func _take_next_entry() -> void:
	var next_index := -1
	var next_priority := -1
	for index in range(_line_queue.size()):
		var priority := int(_line_queue[index].get("_priority", 0))
		if priority > next_priority:
			next_index = index
			next_priority = priority

	if next_index < 0:
		return

	_active_entry = _line_queue.pop_at(next_index)
	_active_priority = next_priority
	_active_elapsed = 0.0
	_active_phase = "delay"
	if float(_active_entry.get("delay_before", 0.0)) <= 0.0:
		_show_active_entry()


func _show_active_entry() -> void:
	var line_id := str(_active_entry.get("id", "unnamed_line"))
	var text := str(_active_entry.get("text", ""))
	if text.strip_edges().is_empty():
		_finish_active_entry()
		return

	narrator_ui.show_line(
		text,
		str(_active_entry.get("style", "normal")),
		str(_data.get("speaker", "叙述者"))
	)
	line_started.emit(line_id)
	_active_elapsed = 0.0
	_active_phase = "hold"


func _finish_active_entry() -> void:
	line_finished.emit(str(_active_entry.get("id", "unnamed_line")))
	narrator_ui.hide_line()

	var queue_tag := str(_active_entry.get("_queue_tag", ""))
	if queue_tag == "opening":
		_opening_remaining -= 1
		if _opening_remaining <= 0:
			_idle_enabled = true
			_reset_idle_wait()
	elif queue_tag == "level_complete":
		_level_complete_lines_pending = maxi(0, _level_complete_lines_pending - 1)
		if _level_complete_lines_pending == 0:
			level_narration_finished.emit()

	_active_entry = {}
	_active_priority = 0
	_active_elapsed = 0.0
	_active_phase = ""


func _interrupt_active_entry() -> void:
	narrator_ui.hide_line()
	_active_entry = {}
	_active_priority = 0
	_active_elapsed = 0.0
	_active_phase = ""


func _on_back_action_started() -> void:
	play_event("back_action")


func play_event(event_id: String) -> void:
	var events = _data.get("events", {})
	if not events is Dictionary:
		return
	var raw_entry = (events as Dictionary).get(event_id, {})
	if not raw_entry is Dictionary:
		return
	var entry := raw_entry as Dictionary
	if not entry.is_empty():
		_queue_entry(entry, "event", PRIORITY_EVENT)


func _on_player_died() -> void:
	_death_count += 1
	_pending_death_line = true
	_reset_idle_wait()


func _on_respawn_completed() -> void:
	if not _pending_death_line:
		return
	_pending_death_line = false

	var entry := _death_entry_for_count(_death_count)
	if not entry.is_empty():
		_queue_entry(entry, "death", PRIORITY_DEATH)


func _on_room_changed(room_index: int, _entry_side: int, _spawn_position: Vector2) -> void:
	for entry in _room_enter_entries():
		if int(entry.get("room_index", -1)) == room_index:
			_queue_entry(entry, "room_enter", PRIORITY_OPENING)


func is_level_narration_pending() -> bool:
	return _level_complete_lines_pending > 0


func _emit_level_narration_finished() -> void:
	level_narration_finished.emit()


func _on_level_completed() -> void:
	if _level_completed:
		return
	_level_completed = true
	_idle_enabled = false
	_line_queue = _line_queue.filter(
		func(entry: Dictionary) -> bool:
			return int(entry.get("_priority", 0)) >= PRIORITY_LEVEL_COMPLETE
	)
	var entries := _level_complete_entries()
	_level_complete_lines_pending = entries.size()
	if _level_complete_lines_pending == 0:
		call_deferred(&"_emit_level_narration_finished")
		return
	for entry in entries:
		_queue_entry(entry, "level_complete", PRIORITY_LEVEL_COMPLETE)


func _reset_idle_wait() -> void:
	_idle_elapsed = 0.0
	_last_player_x = player.position.x


func _load_narration_file() -> bool:
	var file_text := FileAccess.get_file_as_string(narration_file)
	if file_text.is_empty():
		push_error("Narrator data could not be read: %s" % narration_file)
		return false

	var json := JSON.new()
	var parse_error := json.parse(file_text)
	if parse_error != OK:
		push_error(
			"Narrator JSON parse error at line %d: %s"
			% [json.get_error_line(), json.get_error_message()]
		)
		return false
	if not json.data is Dictionary:
		push_error("Narrator JSON root must be an object.")
		return false

	_data = json.data as Dictionary
	return true


func _opening_entries() -> Array:
	return _dictionary_array(_data.get("opening", []))


func _idle_entries() -> Array:
	return _dictionary_array(_data.get("idle", []))


func _level_complete_entries() -> Array:
	return _dictionary_array(_data.get("level_complete", []))


func _room_enter_entries() -> Array:
	return _dictionary_array(_data.get("room_enter", []))


func _death_entry_for_count(count: int) -> Dictionary:
	var best_match: Dictionary = {}
	var best_min_count := -1

	for raw_entry in _dictionary_array(_data.get("death", [])):
		var entry := raw_entry as Dictionary
		if int(entry.get("count", -1)) == count:
			return entry

		var min_count := int(entry.get("min_count", -1))
		if min_count >= 0 and count >= min_count and min_count > best_min_count:
			best_match = entry
			best_min_count = min_count

	return best_match


func _dictionary_array(value: Variant) -> Array:
	var result: Array = []
	if value is Array:
		for item in value:
			if item is Dictionary:
				result.append(item)
	return result
