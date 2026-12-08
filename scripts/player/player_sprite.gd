extends AnimatedSprite2D

## Shared design grid. One cell is 32 pixels, and one pixel is one world unit.
const PIXEL_GRID := 32
const FRAME_SIZE := PIXEL_GRID

const CLIPS := {
	&"idle": {
		"path": "res://pixels/player_breath.png",
		"frames": 4,
		"fps": 4.0,
		"loop": true,
	},
	&"walk": {
		"path": "res://pixels/player_walk.png",
		"frames": 6,
		"fps": 10.0,
		"loop": true,
	},
	&"jump": {
		"path": "res://pixels/player_jump.png",
		"frames": 6,
		"fps": 10.0,
		"loop": false,
	},
	&"down": {
		"path": "res://pixels/player_down.png",
		"frames": 8,
		"fps": 8.0,
		"loop": false,
	},
}

var _down_locked: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_frames = _build_frames()
	play(&"idle")


func _physics_process(_delta: float) -> void:
	if _down_locked:
		return

	var body := get_parent() as CharacterBody2D
	if body == null:
		return
	if body.is_dead:
		play_down()
		return
	if not body.is_on_floor():
		_play_once(&"jump")
		return
	if absf(body.velocity.x) > 8.0:
		_play_loop(&"walk")
	else:
		_play_loop(&"idle")


func play_down() -> void:
	_down_locked = true
	if animation != &"down" or not is_playing():
		play(&"down")


func reset_to_idle() -> void:
	_down_locked = false
	play(&"idle")


func _play_loop(clip: StringName) -> void:
	if animation != clip or not is_playing():
		play(clip)


func _play_once(clip: StringName) -> void:
	if animation != clip:
		play(clip)


func _build_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")

	for clip: StringName in CLIPS:
		var info: Dictionary = CLIPS[clip]
		var texture := load(String(info["path"])) as Texture2D
		frames.add_animation(clip)
		frames.set_animation_loop(clip, bool(info["loop"]))
		frames.set_animation_speed(clip, float(info["fps"]))
		if texture == null:
			push_error("Missing player sheet: %s" % info["path"])
			continue
		var count: int = int(info["frames"])
		for index in count:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(index * FRAME_SIZE, 0, FRAME_SIZE, PIXEL_GRID * 2)
			frames.add_frame(clip, atlas)
	return frames
