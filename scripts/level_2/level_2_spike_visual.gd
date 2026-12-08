extends Node2D

@export_range(1, 24, 1) var spike_count: int = 5
@export var spike_width: float = 36.0

const SPIKE_TEXTURE := preload("res://pixels/env/spikes.png")


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	queue_redraw()


func _draw() -> void:
	var tex_size := SPIKE_TEXTURE.get_size()
	var span := spike_count * spike_width
	var x := 0.0
	while x < span:
		var draw_w := minf(tex_size.x, span - x)
		draw_texture_rect_region(
			SPIKE_TEXTURE,
			Rect2(x, 0.0, draw_w, tex_size.y),
			Rect2(0.0, 0.0, draw_w, tex_size.y)
		)
		x += draw_w
