extends Node

@export var level_sequence: Array[String] = [
	"res://main.tscn",
	"res://levels/level_2.tscn",
	"res://levels/level_3.tscn",
	"res://levels/level_4.tscn",
	"res://levels/level_5.tscn",
	"res://levels/level_6.tscn",
]
@export var post_dialogue_hold: float = 0.25
@export var fade_duration: float = 0.55

var _transitioning: bool = false


func advance_after_level(current_scene_path: String, narrator: Node, hud: CanvasLayer) -> bool:
	if _transitioning:
		return false

	var current_index := level_sequence.find(current_scene_path)
	if current_index < 0 or current_index >= level_sequence.size() - 1:
		return false

	var next_scene := level_sequence[current_index + 1]
	if next_scene.is_empty():
		return false

	_transitioning = true
	# Let the narrator receive the same level-completed signal and enqueue its lines.
	await get_tree().process_frame
	if (
		narrator != null
		and narrator.has_signal("level_narration_finished")
		and narrator.has_method("is_level_narration_pending")
		and narrator.is_level_narration_pending()
	):
		await narrator.level_narration_finished

	await get_tree().create_timer(maxf(0.0, post_dialogue_hold)).timeout
	await hud.fade_to_black(maxf(0.01, fade_duration))
	get_tree().change_scene_to_file(next_scene)
	return true
