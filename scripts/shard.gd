class_name Shard
extends Node3D

# 光屑 (shard.tscn): 金色晶体, 上下浮动 + 自转; collect() 收缩消失。
var _t := randf() * TAU
var collected := false
@onready var gem: MeshInstance3D = $Gem

func _process(delta: float) -> void:
	if collected:
		return
	_t += delta
	if gem:
		gem.position.y = 0.55 + sin(_t * 2.0) * 0.12
		gem.rotate_y(delta * 1.6)

func collect() -> void:
	if collected:
		return
	collected = true
	var tw := create_tween()
	tw.tween_property(gem, "scale", Vector3(0.01, 0.01, 0.01), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
