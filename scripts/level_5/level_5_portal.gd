extends Node2D

@export var radius: float = 38.0
@export var ring_width: float = 6.0
@export var inactive_color: Color = Color("#334155")
@export var active_color: Color = Color("#22D3EE")

var is_active: bool = false


func set_active(active: bool) -> void:
	is_active = active
	modulate.a = 1.0 if active else 0.45
	queue_redraw()


func _draw() -> void:
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, inactive_color, ring_width, true)
	if is_active:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, active_color, ring_width, true)
		draw_circle(Vector2.ZERO, radius - ring_width * 1.5, Color(0.13, 0.83, 0.93, 0.18))
