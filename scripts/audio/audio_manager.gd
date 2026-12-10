extends Node

const PLAYER_POOL_SIZE := 12

const CUES := {
	"ui_click": {
		"path": "res://sounds/click.mp3",
		"volume_db": -4.0,
	},
	"jump": {
		"path": "res://sounds/jump-from-the-ground.mp3",
		"volume_db": -5.0,
	},
	"double_jump": {
		"path": "res://sounds/jump-2.mp3",
		"volume_db": -7.0,
	},
	"death": {
		"path": "res://sounds/the-sound-of-death-like-in-the-game.mp3",
		"volume_db": -8.0,
	},
	"respawn": {
		"path": "res://sounds/reborn.mp3",
		"volume_db": -7.0,
	},
	"page_turn": {
		"path": "res://sounds/turned-the-page-of-the-book.mp3",
		"volume_db": -4.0,
	},
	"level_complete": {
		"path": "res://sounds/successful-ending.mp3",
		"volume_db": -4.0,
	},
	"ending": {
		"path": "res://sounds/successful-ending.mp3",
		"volume_db": -3.0,
	},
	"key_pickup": {
		"path": "res://sounds/got-a-bunch-of-keys.mp3",
		"volume_db": -5.0,
	},
	"popup_spawn": {
		"path": "res://sounds/popup-alert-plink-96642.mp3",
		"volume_db": -4.0,
	},
	"door_open": {
		"path": "res://sounds/sound-kicked-open-door.mp3",
		"volume_db": -6.0,
	},
	"break": {
		"path": "res://sounds/destructive-rock-throw-3.mp3",
		"volume_db": -4.0,
	},
	"portal_ready": {
		"path": "res://sounds/teleport-opening-sound.mp3",
		"volume_db": -5.0,
	},
	"portal_enter": {
		"path": "res://sounds/teleport.mp3",
		"volume_db": -4.0,
	},
	"achievement": {
		"path": "res://sounds/rewards.mp3",
		"volume_db": -4.0,
	},
}

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _tracked_player: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for cue_name in CUES:
		var path := str(CUES[cue_name].get("path", ""))
		if not path.is_empty() and ResourceLoader.exists(path):
			_streams[cue_name] = load(path)

	for index in range(PLAYER_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % index
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_players.append(player)


func play_sfx(cue_name: StringName, volume_offset_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not _streams.has(cue_name) or _players.is_empty():
		return

	var player := _take_player()
	var cue: Dictionary = CUES[cue_name]
	player.stop()
	player.stream = _streams[cue_name]
	player.volume_db = float(cue.get("volume_db", 0.0)) + volume_offset_db
	player.pitch_scale = maxf(0.05, pitch_scale)
	player.play()


func track_player(player: Node) -> void:
	if _tracked_player == player:
		return

	if is_instance_valid(_tracked_player):
		if (
			_tracked_player.has_signal("player_died")
			and _tracked_player.player_died.is_connected(_on_player_died)
		):
			_tracked_player.player_died.disconnect(_on_player_died)
		if (
			_tracked_player.has_signal("respawned")
			and _tracked_player.respawned.is_connected(_on_player_respawned)
		):
			_tracked_player.respawned.disconnect(_on_player_respawned)

	_tracked_player = player
	if player != null and player.has_signal("player_died"):
		player.player_died.connect(_on_player_died)
	if player != null and player.has_signal("respawned"):
		player.respawned.connect(_on_player_respawned)


func _take_player() -> AudioStreamPlayer:
	for offset in range(_players.size()):
		var index := (_next_player + offset) % _players.size()
		if not _players[index].playing:
			_next_player = (index + 1) % _players.size()
			return _players[index]

	var fallback := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	return fallback


func _on_player_died() -> void:
	play_sfx(&"death")


func _on_player_respawned() -> void:
	var death_stream: AudioStream = _streams.get("death")
	if death_stream != null:
		for player in _players:
			if player.playing and player.stream == death_stream:
				player.stop()
	play_sfx(&"respawn")
