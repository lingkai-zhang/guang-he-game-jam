extends Sprite2D

const FRAME_COUNT := 6
const FRAME_WIDTH := 26
const FPS := 8.0

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	var index := int(_time * FPS) % FRAME_COUNT
	var rect := region_rect
	rect.position.x = float(index * FRAME_WIDTH)
	region_rect = rect
