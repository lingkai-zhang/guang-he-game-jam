class_name Spin
extends MeshInstance3D

# 匀速自转的装饰环 (ring.tscn): 轴心光晕 / 出口传送门 / 翻面标记。
@export var speed := 1.0
@export var spin_axis := Vector3.UP

func _process(delta: float) -> void:
	if spin_axis.length_squared() > 0.0001:
		rotate_object_local(spin_axis.normalized(), speed * delta)
