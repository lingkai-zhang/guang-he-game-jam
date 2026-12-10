extends Node

signal count_changed(total_deaths: int)

var death_count: int = 0
var _tracked_player: Node = null


func track_player(player: Node) -> void:
	if _tracked_player == player:
		count_changed.emit(death_count)
		return

	if (
		is_instance_valid(_tracked_player)
		and _tracked_player.has_signal("player_died")
		and _tracked_player.player_died.is_connected(_on_player_died)
	):
		_tracked_player.player_died.disconnect(_on_player_died)

	_tracked_player = player
	if (
		player != null
		and player.has_signal("player_died")
		and not player.player_died.is_connected(_on_player_died)
	):
		player.player_died.connect(_on_player_died)
	count_changed.emit(death_count)


func reset() -> void:
	death_count = 0
	count_changed.emit(death_count)


func get_death_count() -> int:
	return death_count


func _on_player_died() -> void:
	death_count += 1
	count_changed.emit(death_count)
