extends Node2D

@export_range(1, 24, 1) var spike_count: int = 5
@export var spike_width: float = 36.0
@export var spike_height: float = 70.0
@export var spike_color: Color = Color("#EF4444")


func _draw() -> void:
	for index in range(spike_count):
		var left_x := float(index) * spike_width
		var points := PackedVector2Array([
			Vector2(left_x, spike_height),
			Vector2(left_x + spike_width * 0.5, 0.0),
			Vector2(left_x + spike_width, spike_height),
		])
		draw_colored_polygon(points, spike_color)
