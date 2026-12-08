extends Node2D

var is_active: bool = false


func set_active(active: bool) -> void:
	is_active = active
	modulate.a = 1.0 if active else 0.45
