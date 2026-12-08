extends Sprite2D

const PERIOD := 20.0
const SPEED := 80.0

var _offset := 0.0


func _process(delta: float) -> void:
	# The belt carries the player to the right, so the rollers travel right.
	_offset = fposmod(_offset - SPEED * delta, PERIOD)
	var rect := region_rect
	rect.position.x = _offset
	region_rect = rect
